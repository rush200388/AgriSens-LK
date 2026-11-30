"""Compatible replacement for the existing local AI service."""
import io,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageOps
from fastapi import FastAPI,File,UploadFile,HTTPException
from tensorflow import keras
ROOT=Path(__file__).resolve().parent
model=keras.models.load_model(ROOT/"tomato_v2.keras")
labels=json.loads((ROOT/"labels_v2.json").read_text(encoding="utf-8"))
if model.output_shape[-1]!=len(labels):raise RuntimeError("Model and label count mismatch")
app=FastAPI(title="AgriSense LK AI V2")
@app.get("/health")
def health():return {"status":"ok","version":"v2","classes":labels}
@app.post("/predict")
async def predict(image:UploadFile=File(...)):
    raw=await image.read(10_000_001)
    if not raw or len(raw)>10_000_000:raise HTTPException(400,"Invalid image size")
    try:
        with Image.open(io.BytesIO(raw)) as im:
            arr=np.asarray(ImageOps.exif_transpose(im).convert("RGB").resize((224,224),Image.Resampling.BILINEAR),dtype=np.float32)
    except (OSError,ValueError):raise HTTPException(400,"Invalid image")
    probs=model.predict(arr[None,...],verbose=0)[0]
    rank=np.argsort(probs)[::-1];i=int(rank[0]);score=float(probs[i]);margin=score-float(probs[rank[1]])
    uncertain=score<.80 or margin<.20 or labels[i]=="Other or unsupported"
    return {"label":"Uncertain - officer review" if uncertain else labels[i],"confidence":score,
      "uncertain":uncertain,"top3":[{"label":labels[int(j)],"score":float(probs[j])} for j in rank[:3]],"note":"Model score, not a confirmed diagnosis. The rejection threshold is a heuristic."}
