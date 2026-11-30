"""Crop-aware AI service. Existing tomato_v2.keras is reused unchanged."""
import io,json,threading
from pathlib import Path
import numpy as np
from PIL import Image,ImageOps
from fastapi import FastAPI,File,Form,UploadFile,HTTPException
from tensorflow import keras

ROOT=Path(__file__).resolve().parent
CROPS=("Tomato","Potato","Rice","Chilli")
MODELS={}
LOCK=threading.Lock()
OTHER="Other or unsupported"

def load(crop,model_path,labels_path):
    labels=json.loads(labels_path.read_text(encoding="utf-8"))
    if not isinstance(labels,list) or len(labels)<2 or any(not isinstance(x,str) for x in labels) or len(set(labels))!=len(labels):
        raise RuntimeError("Invalid model labels")
    if OTHER not in labels:raise RuntimeError("Missing rejection class")
    model=keras.models.load_model(model_path,compile=False)
    if tuple(model.input_shape[-3:])!=(224,224,3) or model.output_shape[-1]!=len(labels):
        raise RuntimeError("Model and label shapes disagree")
    MODELS[crop]=(model,labels)

# Never silently substitute a new model for Tomato.
load("Tomato",ROOT/"tomato_v2.keras",ROOT/"labels_v2.json")
for crop in CROPS[1:]:
    folder=ROOT/"multi_models"/crop.lower()
    if all((folder/f).is_file() for f in ("model.keras","labels.json","metrics.json")):
        try:load(crop,folder/"model.keras",folder/"labels.json")
        except Exception as e:print("Model unavailable:",crop,type(e).__name__)
    else:print("Not trained yet:",crop)

app=FastAPI(title="AgriSense LK - Multi-crop AI")
@app.get("/health")
def health():
    return {"status":"ok","version":"multicrop-v1","classes":MODELS["Tomato"][1],
            "available_crops":[c for c in CROPS if c in MODELS],
            "unavailable_crops":[c for c in CROPS if c not in MODELS],
            "crop_classes":{c:labels for c,(_,labels) in MODELS.items()}}

@app.post("/predict")
def predict(image:UploadFile=File(...),crop:str=Form("Tomato")):
    selected=next((c for c in CROPS if c.casefold()==crop.strip().casefold()),None)
    if selected is None:raise HTTPException(400,"Unsupported crop")
    if selected not in MODELS:raise HTTPException(503,f"{selected} model is not trained or could not load")
    raw=image.file.read(10_000_001)
    if not raw or len(raw)>10_000_000:raise HTTPException(400,"Invalid image size")
    try:
        with Image.open(io.BytesIO(raw)) as im:
            if im.width*im.height>25_000_000:raise ValueError("Image dimensions too large")
            arr=np.asarray(ImageOps.exif_transpose(im).convert("RGB").resize((224,224),Image.Resampling.BILINEAR),dtype=np.float32)
    except (OSError,ValueError,Image.DecompressionBombError):
        raise HTTPException(400,"Invalid image")
    model,labels=MODELS[selected]
    with LOCK:probs=np.asarray(model.predict(arr[None,...],verbose=0)[0])
    if len(probs)!=len(labels) or not np.isfinite(probs).all() or (probs<0).any() or (probs>1).any():
        raise HTTPException(503,"Invalid model output")
    rank=np.argsort(probs)[::-1];i=int(rank[0]);score=float(probs[i]);margin=score-float(probs[rank[1]])
    uncertain=score<.80 or margin<.20 or labels[i]==OTHER
    return {"crop":selected,"label":"Uncertain - officer review" if uncertain else labels[i],
      "confidence":score,"uncertain":uncertain,
      "top3":[{"label":labels[int(j)],"score":float(probs[j])} for j in rank[:3]],
      "note":"The score and rejection rule are heuristic and do not confirm a diagnosis."}
