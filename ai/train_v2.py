"""AgriSense LK model upgrade. Run within the existing ai directory."""
from pathlib import Path
import argparse, csv, hashlib, json, random, re, subprocess
from collections import Counter, defaultdict
import numpy as np
import tensorflow as tf
from tensorflow import keras

ROOT=Path(__file__).resolve().parent
REPO=ROOT/"PlantVillage-Dataset"
CLASSES={
 "Bacterial spot":"Tomato___Bacterial_spot",
 "Early blight":"Tomato___Early_blight",
 "Late blight":"Tomato___Late_blight",
 "Leaf mold":"Tomato___Leaf_Mold",
 "Septoria leaf spot":"Tomato___Septoria_leaf_spot",
 "Spider mite damage":"Tomato___Spider_mites Two-spotted_spider_mite",
 "Target spot":"Tomato___Target_Spot",
 "Yellow leaf curl virus":"Tomato___Tomato_Yellow_Leaf_Curl_Virus",
 "Mosaic virus":"Tomato___Tomato_mosaic_virus",
 "Healthy":"Tomato___healthy",
}
OTHER=["Apple___healthy","Potato___healthy","Pepper,_bell___healthy"]
LABELS=list(CLASSES)+["Other or unsupported"]
EXT={".jpg",".jpeg",".png",".bmp"}
SEED=42

def files(p):
    return sorted(x for x in p.rglob("*") if x.is_file() and x.suffix.lower() in EXT)
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def keys(name):
    s=Path(name.strip()).stem.casefold()
    suffix=s.split("___")[-1]
    return {s,suffix,re.sub(r"\s*copy.*$","",suffix).strip()}
def groupmap(source):
    p=REPO/"leaf_grouping"/"filtered_leafmaps"/(source+".csv")
    result={}
    if p.exists():
        with p.open(encoding="utf-8-sig",newline="") as f:
            for row in csv.reader(f):
                if len(row)<2 or row[0].strip().lower()=="file name":continue
                for k in keys(row[0]):
                    result[k]=row[1].strip()
    return result

def prepare_sources():
    if not REPO.exists():
        subprocess.run(["git","clone","--depth","1","--filter=blob:none","--sparse","https://github.com/spMohanty/PlantVillage-Dataset.git",str(REPO)],check=True)
    dirs=["raw/color/"+x for x in list(CLASSES.values())+OTHER]+["leaf_grouping/filtered_leafmaps"]
    subprocess.run(["git","-C",str(REPO),"sparse-checkout","add",*dirs],check=True)

def split_sources(max_train):
    rng=random.Random(SEED)
    grouped=defaultdict(lambda:defaultdict(list))
    seen=set(); mapped=total=0
    for label,source in list(CLASSES.items())+[("Other or unsupported",x) for x in OTHER]:
        candidates=files(REPO/"raw"/"color"/source)
        if not candidates:raise RuntimeError("Missing dataset directory: "+source)
        gm=groupmap(source)
        for file in candidates:
            h=digest(file)
            if h in seen:continue
            seen.add(h);total+=1
            found=next((gm[k] for k in sorted(keys(file.name)) if k in gm and gm[k]),None)
            if found is not None:mapped+=1
            # Group by leaf ID when present; unmatched filenames get a separate group.
            group=source+":"+(found or file.stem.split("___")[-1])
            grouped[label][group].append(str(file))
    print(f"Leaf metadata coverage: {mapped}/{total}. Unmatched images may still have related views; use independent field testing.")
    splits=[[],[],[]]
    for label,groups in grouped.items():
        group_ids=list(groups);rng.shuffle(group_ids)
        n=len(group_ids)
        if n<3:raise RuntimeError("Insufficient independent groups: "+label)
        n_test=max(1,round(n*.15));n_val=max(1,round(n*.15))
        parts=[group_ids[n_test+n_val:],group_ids[n_test:n_test+n_val],group_ids[:n_test]]
        if not parts[0]:raise RuntimeError("No training groups: "+label)
        for i,part in enumerate(parts):
            imgs=[p for g in part for p in groups[g]]
            rng.shuffle(imgs)
            lim=max_train if i==0 else max(100,int(max_train*.25))
            splits[i].extend((p,LABELS.index(label)) for p in imgs[:lim])
    # Optional labelled field training photos (different plants/photos from field_test_v2).
    # Exact duplicates are excluded, but near-duplicate detection still needs manual review.
    field_test_hash={digest(p) for p in files(ROOT/"field_test_v2")}
    used_hash=set(seen)|field_test_hash
    for i,label in enumerate(LABELS):
        folder=ROOT/"field_train_v2"/label
        for p in files(folder):
            h=digest(p)
            if h in used_hash:continue
            used_hash.add(h);splits[0].append((str(p),i))
    print("Train / validation / lab test:",[len(x) for x in splits])
    for split in splits:
        print({LABELS[i]:n for i,n in sorted(Counter(y for _,y in split).items())})
    return splits

def make_ds(rows,training=False):
    if not rows:raise ValueError("No images in split")
    p,y=zip(*rows)
    ds=tf.data.Dataset.from_tensor_slices((list(p),list(y)))
    if training:ds=ds.shuffle(len(rows),seed=SEED,reshuffle_each_iteration=True)
    def decode(path,label):
        image=tf.io.decode_image(tf.io.read_file(path),channels=3,expand_animations=False)
        image.set_shape([None,None,3])
        image=tf.image.resize(image,(224,224))
        return image,label
    return ds.map(decode,num_parallel_calls=tf.data.AUTOTUNE).batch(32).prefetch(tf.data.AUTOTUNE)

def report(model,rows,title):
    ds=make_ds(rows)
    probs=model.predict(ds,verbose=0)
    truth=np.array([y for _,y in rows])
    pred=probs.argmax(axis=1)
    ordered=np.sort(probs,axis=1)
    accepted=(ordered[:,-1]>=.80)&((ordered[:,-1]-ordered[:,-2])>=.20)&(pred!=LABELS.index("Other or unsupported"))
    print(title, "raw accuracy:",float((pred==truth).mean()),"accepted fraction:",float(accepted.mean()))
    for i,label in enumerate(LABELS):
        m=truth==i
        if m.any():print(f"  {label}: {int((pred[m]==i).sum())}/{int(m.sum())} correct")
    cm=tf.math.confusion_matrix(truth,pred,num_classes=len(LABELS)).numpy().tolist()
    return {"samples":len(rows),"raw_accuracy":float((pred==truth).mean()),"coverage":float(accepted.mean()),"accepted_accuracy":float((pred[accepted]==truth[accepted]).mean()) if accepted.any() else None,"labels":LABELS,"confusion_matrix":cm}

def field_rows():
    result=[];seen=set()
    for i,label in enumerate(LABELS):
        for p in files(ROOT/"field_test_v2"/label):
            h=digest(p)
            if h not in seen:seen.add(h);result.append((str(p),i))
    return result

def run():
    parser=argparse.ArgumentParser()
    parser.add_argument("--max-per-class",type=int,default=700)
    parser.add_argument("--head-epochs",type=int,default=5)
    parser.add_argument("--fine-epochs",type=int,default=3)
    parser.add_argument("--evaluate-field",action="store_true")
    args=parser.parse_args()
    tf.keras.utils.set_random_seed(SEED)
    model_path=ROOT/"tomato_v2.keras"; labels_path=ROOT/"labels_v2.json"
    if args.evaluate_field:
        model=keras.models.load_model(model_path)
        if json.loads(labels_path.read_text(encoding="utf-8"))!=LABELS:raise RuntimeError("Model labels do not match")
        rows=field_rows()
        if not rows:raise RuntimeError("Add labelled independent photos to field_test_v2 first.")
        metrics=report(model,rows,"Independent field test (only as independent as the submitted photos)")
        (ROOT/"field_metrics_v2.json").write_text(json.dumps(metrics,indent=2))
        return
    prepare_sources()
    train,val,test=split_sources(args.max_per_class)
    ds_train=make_ds(train,True);ds_val=make_ds(val)
    base=keras.applications.MobileNetV2(input_shape=(224,224,3),include_top=False,weights="imagenet")
    base.trainable=False
    inp=keras.Input((224,224,3))
    x=keras.layers.RandomFlip("horizontal")(inp)
    x=keras.layers.RandomRotation(.08)(x)
    x=keras.layers.RandomZoom(.12)(x)
    x=keras.layers.RandomContrast(.15)(x)
    x=keras.layers.Rescaling(1/127.5,offset=-1)(x)
    x=base(x,training=False)
    x=keras.layers.GlobalAveragePooling2D()(x)
    x=keras.layers.Dropout(.25)(x)
    out=keras.layers.Dense(len(LABELS),activation="softmax")(x)
    model=keras.Model(inp,out)
    def compile_model(lr):
        model.compile(optimizer=keras.optimizers.Adam(lr),loss="sparse_categorical_crossentropy",metrics=["accuracy"])
    compile_model(.001)
    cb=lambda:keras.callbacks.EarlyStopping(monitor="val_loss",patience=2,restore_best_weights=True)
    model.fit(ds_train,validation_data=ds_val,epochs=args.head_epochs,callbacks=[cb()])
    head_weights=model.get_weights();head_loss=model.evaluate(ds_val,verbose=0)[0]
    if args.fine_epochs>0:
        base.trainable=True
        for layer in base.layers[:-30]:layer.trainable=False
        for layer in base.layers:
            if isinstance(layer,keras.layers.BatchNormalization):layer.trainable=False
        compile_model(.00003)
        model.fit(ds_train,validation_data=ds_val,epochs=args.fine_epochs,callbacks=[cb()])
        if model.evaluate(ds_val,verbose=0)[0]>head_loss:
            print("Fine-tuning did not improve validation loss; keeping earlier weights.")
            model.set_weights(head_weights)
    model.save(model_path)
    labels_path.write_text(json.dumps(LABELS,indent=2),encoding="utf-8")
    metrics=report(model,test,"Held-out PlantVillage lab-image test")
    (ROOT/"lab_metrics_v2.json").write_text(json.dumps(metrics,indent=2))
    print("Saved V2 separately. Original tomato.keras and labels.json unchanged.")
    print("Field performance has NOT been established. Test independent labelled field images before relying on predictions.")
if __name__=="__main__":run()
