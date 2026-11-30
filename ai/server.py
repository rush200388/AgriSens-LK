import io, json
from pathlib import Path
import numpy as np
from PIL import Image
from fastapi import FastAPI, File, UploadFile, HTTPException
from tensorflow import keras
root=Path(__file__).parent
model=keras.models.load_model(root/"tomato.keras")
labels=json.loads((root/"labels.json").read_text(encoding="utf-8"))
app=FastAPI(title="AgriSense tomato model")
@app.post("/predict")
async def predict(image:UploadFile=File(...)):
    raw=await image.read(10_000_001)
    if not raw or len(raw)>10_000_000: raise HTTPException(400,"Invalid image size")
    try:
        with Image.open(io.BytesIO(raw)) as im:
            arr=np.asarray(im.convert("RGB").resize((224,224)),dtype=np.float32)
    except Exception: raise HTTPException(400,"Invalid image")
    probabilities=model.predict(arr[None,...],verbose=0)[0]
    index=int(np.argmax(probabilities))
    return {"label":labels[index].replace("_"," "),"confidence":float(probabilities[index])}
