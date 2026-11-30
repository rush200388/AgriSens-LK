"""Train a small transfer-learning tomato classifier using labelled images.
dataset/Healthy/*.jpg, dataset/Early_blight/*.jpg, dataset/Late_blight/*.jpg.
Do not publish confidence claims without independent testing.
"""
import json
from pathlib import Path
import tensorflow as tf
from tensorflow import keras
root=Path(__file__).parent
data=root/"dataset"
train=keras.utils.image_dataset_from_directory(data,validation_split=.2,subset="training",seed=42,image_size=(224,224),batch_size=32)
val=keras.utils.image_dataset_from_directory(data,validation_split=.2,subset="validation",seed=42,image_size=(224,224),batch_size=32)
labels=train.class_names
if len(labels)<2: raise ValueError("Need at least two labelled classes")
base=keras.applications.MobileNetV2(input_shape=(224,224,3),include_top=False,weights="imagenet")
base.trainable=False
inp=keras.Input((224,224,3))
x=keras.layers.RandomFlip("horizontal")(inp)
x=keras.layers.Rescaling(1/127.5,offset=-1)(x)
x=base(x,training=False)
x=keras.layers.GlobalAveragePooling2D()(x)
out=keras.layers.Dense(len(labels),activation="softmax")(x)
model=keras.Model(inp,out)
model.compile(optimizer="adam",loss="sparse_categorical_crossentropy",metrics=["accuracy"])
model.fit(train,validation_data=val,epochs=5)
model.save(root/"tomato.keras")
(root/"labels.json").write_text(json.dumps(labels),encoding="utf-8")
print("Saved model and labels. Evaluate on independent field photos before use.")
