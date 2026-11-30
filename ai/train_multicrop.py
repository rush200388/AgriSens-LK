"""Train real crop-specific classifiers; Tomato V2 is never overwritten."""
from pathlib import Path
from collections import Counter, defaultdict
import argparse, csv, hashlib, io, json, random, re, subprocess, tempfile, shutil
import numpy as np
from PIL import Image, ImageOps
import tensorflow as tf
from tensorflow import keras

ROOT=Path(__file__).resolve().parent
REPO=ROOT/"PlantVillage-Dataset"
MODELS=ROOT/"multi_models"
CACHE=ROOT/"multi_dataset_cache"
SEED=42
OTHER="Other or unsupported"
EXT={".jpg",".jpeg",".png",".bmp"}
PV_POTATO={"Potato___Early_blight":"Early blight",
           "Potato___Late_blight":"Late blight","Potato___healthy":"Healthy"}
HF={
 "rice":("Project-AgML/rice_leaf_disease_classification_bd",None,{
   "bacterial_leaf_blight":"Bacterial leaf blight","brown_spot":"Brown spot",
   "healthy":"Healthy","leaf_blast":"Leaf blast","leaf_scald":"Leaf scald",
   "narrow_brown_spot":"Narrow brown spot"}),
 "chilli":("Project-AgML/COLD_chili_leaf_disease_classification","raw",{
   "cercospora":"Cercospora leaf spot","healthy":"Healthy",
   "mites_and_trips":"Mite or thrips damage","nutritional":"Possible nutrient deficiency",
   "powdery_mildew":"Powdery mildew"})
}
SOURCES={
 "potato":"https://github.com/spMohanty/PlantVillage-Dataset",
 "rice":"https://huggingface.co/datasets/Project-AgML/rice_leaf_disease_classification_bd",
 "chilli":"https://huggingface.co/datasets/Project-AgML/COLD_chili_leaf_disease_classification"
}
NEGATIVES={
 "potato":["Apple___healthy","Tomato___healthy","Pepper,_bell___healthy"],
 "rice":["Apple___healthy","Tomato___healthy","Potato___healthy"],
 "chilli":["Apple___healthy","Tomato___healthy","Potato___healthy"]
}

def image_files(p):
    return sorted(x for x in p.rglob("*") if x.is_file() and x.suffix.lower() in EXT)

def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def norm(s):return re.sub(r"[\s_-]+","_",str(s).strip().lower())
def labels_for(crop):return list(PV_POTATO.values() if crop=="potato" else HF[crop][2].values())+[OTHER]

def prepare_plantvillage(crop):
    sources=NEGATIVES[crop]+(list(PV_POTATO) if crop=="potato" else [])
    if not REPO.exists():
        subprocess.run(["git","clone","--depth","1","--filter=blob:none","--sparse",
                        "https://github.com/spMohanty/PlantVillage-Dataset.git",str(REPO)],check=True)
    if not (REPO/".git").exists():raise RuntimeError("PlantVillage-Dataset exists but is not the original Git checkout.")
    needed=["raw/color/"+s for s in sources if not image_files(REPO/"raw"/"color"/s)]
    if not (REPO/"leaf_grouping"/"filtered_leafmaps").exists():needed.append("leaf_grouping/filtered_leafmaps")
    if needed:subprocess.run(["git","-C",str(REPO),"sparse-checkout","add",*needed],check=True)
    for s in sources:
        if not image_files(REPO/"raw"/"color"/s):raise RuntimeError("Dataset folder missing: "+s)

def filename_keys(name):
    raw=Path(name.strip()).stem.casefold();suffix=raw.split("___")[-1]
    return {raw,suffix,re.sub(r"\s*copy.*$","",suffix).strip()}

def group_mapping(source):
    p=REPO/"leaf_grouping"/"filtered_leafmaps"/(source+".csv")
    result={}
    if p.exists():
        with p.open(encoding="utf-8-sig",newline="") as f:
            for row in csv.reader(f):
                if len(row)<2 or row[0].strip().lower()=="file name":continue
                for k in filename_keys(row[0]):result[k]=row[1].strip()
    return result

def pv_rows(source,label,cap=None):
    rng=random.Random(SEED)
    gm=group_mapping(source)
    paths=image_files(REPO/"raw"/"color"/source)
    rng.shuffle(paths)
    if cap is not None:paths=paths[:cap]
    rows=[];mapped=0
    for p in paths:
        leaf=next((gm[k] for k in sorted(filename_keys(p.name)) if k in gm and gm[k]),None)
        mapped+=int(leaf is not None)
        group=source+":"+(leaf or p.stem.split("___")[-1])
        rows.append((p,label,group))
    print(f"{source}: {len(rows)} photos, {mapped} with leaf group metadata")
    return rows

def hf_rows(crop):
    """Materialize only the published original/raw split; never use offline augmentations."""
    repo,config,mapping=HF[crop]
    dest=CACHE/crop
    marker=dest/"source.json"
    if marker.is_file():
        metadata=json.loads(marker.read_text(encoding="utf-8"))
        if metadata.get("dataset")!=repo or metadata.get("config")!=config:
            raise RuntimeError("Cached dataset provenance mismatch. Move the existing cache aside.")
    else:
        if dest.exists():raise RuntimeError(f"Incomplete dataset folder {dest}; move it aside before retrying.")
        from datasets import load_dataset, Image as DatasetImage
        CACHE.mkdir(parents=True,exist_ok=True)
        ds=load_dataset(repo,config,split="train",cache_dir=str(CACHE/"hf")) if config else load_dataset(repo,split="train",cache_dir=str(CACHE/"hf"))
        names=ds.features["label"].names
        print("Published label names:",names)
        normalized=[norm(n) for n in names]
        if set(normalized)!=set(mapping):
            raise RuntimeError("Dataset label names changed; refusing to guess labels: "+str(names))
        ds=ds.cast_column("image",DatasetImage(decode=False))
        temp=Path(tempfile.mkdtemp(prefix=f"{crop}_import_",dir=CACHE))
        counts=Counter(); seen=set(); bad=0
        try:
            for row in ds:
                label=mapping[norm(names[int(row["label"])])]
                item=row["image"]
                raw=item.get("bytes")
                if raw is None:
                    raw=Path(item["path"]).read_bytes()
                h=hashlib.sha256(raw).hexdigest()
                if (label,h) in seen:continue
                seen.add((label,h))
                try:
                    with Image.open(io.BytesIO(raw)) as im:
                        rgb=ImageOps.exif_transpose(im).convert("RGB").resize((224,224),Image.Resampling.BILINEAR)
                        # Pixel fingerprint removes exact decoded duplicates too.
                        pixel_hash=hashlib.sha256(rgb.tobytes()).hexdigest()
                        folder=temp/label;folder.mkdir(exist_ok=True)
                        target=folder/(pixel_hash+".png")
                        if target.exists():continue
                        rgb.save(target)
                        counts[label]+=1
                except (OSError,ValueError):
                    bad+=1
            if set(counts)!=set(mapping.values()) or min(counts.values())<12:
                raise RuntimeError("Insufficient original labelled images: "+str(dict(counts)))
            (temp/"source.json").write_text(json.dumps({"dataset":repo,"config":config,
               "counts":dict(counts),"skipped_corrupt":bad},indent=2),encoding="utf-8")
            temp.rename(dest)
        except BaseException:
            shutil.rmtree(temp,ignore_errors=True)
            raise
    rows=[]
    for label in mapping.values():
        for p in image_files(dest/label):
            # No plant ID metadata is exposed in this reformatted dataset.
            rows.append((p,label,crop+":"+p.stem))
    print("Original image class counts:",dict(Counter(y for _,y,_ in rows)))
    return rows

def split_rows(rows,labels,max_train):
    rng=random.Random(SEED)
    # Remove cross-label exact duplicate files instead of assigning a guessed label.
    by_hash=defaultdict(list)
    for p,y,g in rows:by_hash[digest(p)].append((p,y,g))
    grouped=defaultdict(lambda:defaultdict(list));conflicts=0
    for same in by_hash.values():
        if len({x[1] for x in same})!=1:conflicts+=1;continue
        p,label,group=same[0];grouped[label][group].append(str(p))
    out=[[],[],[]]
    for label in labels:
        groups=grouped[label]
        ids=list(groups);rng.shuffle(ids)
        n=len(ids)
        if n<6:raise RuntimeError(f"Need more distinct image groups for {label}: {n}")
        n_test=max(1,round(n*.15));n_val=max(1,round(n*.15))
        parts=[ids[n_test+n_val:],ids[n_test:n_test+n_val],ids[:n_test]]
        for i,part in enumerate(parts):
            images=[p for group in part for p in groups[group]]
            rng.shuffle(images)
            cap=max_train if i==0 else max(30,round(max_train*.25))
            out[i].extend((p,labels.index(label)) for p in images[:cap])
    print("Skipped conflicting exact duplicate images:",conflicts)
    for name,part in zip(["Train","Validation","Held-out test"],out):
        print(name,len(part),{labels[i]:n for i,n in sorted(Counter(y for _,y in part).items())})
        if len(set(y for _,y in part))!=len(labels):raise RuntimeError("A split is missing a class")
    # Exact files and explicit PlantVillage leaf groups must not leak across splits.
    digests=[{digest(Path(p)) for p,_ in split} for split in out]
    assert not (digests[0]&digests[1] or digests[0]&digests[2] or digests[1]&digests[2])
    return out

def dataset(rows,training=False):
    p,y=zip(*rows)
    ds=tf.data.Dataset.from_tensor_slices((list(p),list(y)))
    if training:ds=ds.shuffle(len(rows),seed=SEED,reshuffle_each_iteration=True)
    def decode(path,label):
        im=tf.io.decode_image(tf.io.read_file(path),channels=3,expand_animations=False)
        im.set_shape([None,None,3])
        return tf.image.resize(im,(224,224)),label
    return ds.map(decode,num_parallel_calls=tf.data.AUTOTUNE).batch(32).prefetch(tf.data.AUTOTUNE)

def evaluate(model,rows,labels,title):
    probs=np.asarray(model.predict(dataset(rows),verbose=0))
    truth=np.array([y for _,y in rows])
    pred=probs.argmax(axis=1);scores=np.sort(probs,axis=1)
    accept=(scores[:,-1]>=.80)&((scores[:,-1]-scores[:,-2])>=.20)&(pred!=labels.index(OTHER))
    data={"evaluation":title,"samples":len(rows),"labels":labels,
          "raw_accuracy":float((pred==truth).mean()),"confidence_coverage":float(accept.mean()),
          "accepted_accuracy":float((pred[accept]==truth[accept]).mean()) if accept.any() else None,
          "confusion_matrix":tf.math.confusion_matrix(truth,pred,num_classes=len(labels)).numpy().tolist(),
          "per_class_test_counts":{labels[i]:int((truth==i).sum()) for i in range(len(labels))},
          "per_class_recall":{labels[i]:float((pred[truth==i]==i).mean()) if (truth==i).any() else None for i in range(len(labels))}}
    print(json.dumps(data,indent=2))
    return data

def train(crop,args):
    output=MODELS/crop
    if output.exists():
        if all((output/f).is_file() for f in ["model.keras","labels.json","metrics.json"]):
            print(f"{crop}: trained artifact already exists. Keeping it unchanged.");return
        raise RuntimeError(f"Incomplete model folder {output}; move it aside before training.")
    tf.keras.backend.clear_session()
    tf.keras.utils.set_random_seed(SEED)
    labels=labels_for(crop)
    prepare_plantvillage(crop)
    rows=[]
    if crop=="potato":
        for source,label in PV_POTATO.items():rows.extend(pv_rows(source,label))
    else:rows.extend(hf_rows(crop))
    for source in NEGATIVES[crop]:rows.extend(pv_rows(source,OTHER,cap=120))
    tr,va,te=split_rows(rows,labels,args.max_per_class)
    train_ds,val_ds=dataset(tr,True),dataset(va)
    base=keras.applications.MobileNetV2(input_shape=(224,224,3),include_top=False,weights="imagenet")
    base.trainable=False
    inputs=keras.Input((224,224,3))
    x=keras.layers.RandomFlip("horizontal")(inputs)
    x=keras.layers.RandomRotation(.06)(x)
    x=keras.layers.RandomZoom(.10)(x)
    x=keras.layers.RandomContrast(.10)(x)
    x=keras.layers.Rescaling(1/127.5,offset=-1)(x)
    x=base(x,training=False)
    x=keras.layers.GlobalAveragePooling2D()(x)
    x=keras.layers.Dropout(.25)(x)
    model=keras.Model(inputs,keras.layers.Dense(len(labels),activation="softmax")(x))
    def compile(lr):model.compile(optimizer=keras.optimizers.Adam(lr),loss="sparse_categorical_crossentropy",metrics=["accuracy"])
    def stopper():return keras.callbacks.EarlyStopping(monitor="val_loss",patience=2,restore_best_weights=True)
    counts=Counter(y for _,y in tr)
    weights={i:len(tr)/(len(labels)*counts[i]) for i in range(len(labels))}
    compile(.001)
    model.fit(train_ds,validation_data=val_ds,epochs=args.head_epochs,class_weight=weights,callbacks=[stopper()])
    best=model.get_weights();loss=model.evaluate(val_ds,verbose=0)[0]
    if args.fine_epochs:
        base.trainable=True
        for layer in base.layers[:-30]:layer.trainable=False
        for layer in base.layers:
            if isinstance(layer,keras.layers.BatchNormalization):layer.trainable=False
        compile(.00003)
        model.fit(train_ds,validation_data=val_ds,epochs=args.fine_epochs,class_weight=weights,callbacks=[stopper()])
        if model.evaluate(val_ds,verbose=0)[0]>loss:model.set_weights(best)
    metrics=evaluate(model,te,labels,"Held-out source-image test; not independent Sri Lankan field validation")
    metrics.update({"crop":crop,"source":SOURCES[crop],"negative_source":SOURCES["potato"],
                    "train_samples":len(tr),"validation_samples":len(va),"split_seed":SEED,
                    "grouping":"PlantVillage leaf IDs where available; HF originals image-level groups (plant IDs unavailable)"})
    MODELS.mkdir(exist_ok=True)
    tmp=Path(tempfile.mkdtemp(prefix=f"{crop}_training_",dir=MODELS))
    try:
        model.save(tmp/"model.keras")
        (tmp/"labels.json").write_text(json.dumps(labels,indent=2),encoding="utf-8")
        (tmp/"metrics.json").write_text(json.dumps(metrics,indent=2),encoding="utf-8")
        (tmp/"split_manifest.csv").write_text("split,path,label\n",encoding="utf-8")
        with (tmp/"split_manifest.csv").open("a",encoding="utf-8",newline="") as f:
            writer=csv.writer(f)
            for name,part in zip(["train","validation","test"],[tr,va,te]):
                writer.writerows((name,p,labels[y]) for p,y in part)
        tmp.rename(output)
    except BaseException:
        shutil.rmtree(tmp,ignore_errors=True);raise
    print(f"Saved {crop} model, labels and measured metrics to {output}. Tomato unchanged.")

def field_test(crop):
    folder=MODELS/crop
    labels=json.loads((folder/"labels.json").read_text(encoding="utf-8"))
    model=keras.models.load_model(folder/"model.keras",compile=False)
    rows=[];seen=set()
    for i,label in enumerate(labels):
        for p in image_files(ROOT/"field_test_multicrop"/crop/label):
            h=digest(p)
            if h not in seen:seen.add(h);rows.append((str(p),i))
    if not rows:raise RuntimeError("Add independent officer-labelled photos in field_test_multicrop/"+crop+"/<label>.")
    result=evaluate(model,rows,labels,"Independent field test submitted by user")
    (folder/"field_metrics.json").write_text(json.dumps(result,indent=2),encoding="utf-8")

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--crop",choices=["potato","rice","chilli","all"],default="all")
    parser.add_argument("--max-per-class",type=int,default=350)
    parser.add_argument("--head-epochs",type=int,default=5)
    parser.add_argument("--fine-epochs",type=int,default=2)
    parser.add_argument("--evaluate-field",action="store_true")
    args=parser.parse_args()
    if args.max_per_class<30 or args.head_epochs<1 or args.fine_epochs<0:parser.error("Use at least 30 images per class, 1 head epoch and nonnegative fine epochs.")
    for crop in (["potato","rice","chilli"] if args.crop=="all" else [args.crop]):
        print("\n=== "+crop.upper()+" ===")
        field_test(crop) if args.evaluate_field else train(crop,args)
    print("Finished. Only completed model folders can be served. Validate with independent field images.")
if __name__=="__main__":main()
