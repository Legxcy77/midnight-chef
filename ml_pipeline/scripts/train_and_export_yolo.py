"""
MidnightChef — YOLO11n Training & TFLite/CoreML Export Script
Run on Google Colab (Free T4 GPU) or local Apple Silicon Mac (MPS).
"""

from pathlib import Path
from ultralytics import YOLO


def train_and_export(
    data_yaml: str = "dataset_config/thai_ingredients_12.yaml",
    epochs: int = 80,
    imgsz: int = 640,
    batch: int = 16,
    device: str = "0",
) -> None:
    model = YOLO("yolo11n.pt")

    model.train(
        data=data_yaml,
        epochs=epochs,
        imgsz=imgsz,
        batch=batch,
        patience=15,
        optimizer="AdamW",
        lr0=0.001,
        cos_lr=True,
        mosaic=1.0,
        mixup=0.1,
        device=device,
        project="runs/midnight_chef",
        name="yolo11n_v1",
    )

    metrics = model.val()
    print(f"[MidnightChef] Validation mAP50: {metrics.box.map50:.4f}")
    print(f"[MidnightChef] Validation mAP50-95: {metrics.box.map:.4f}")

    best_weights = Path("runs/midnight_chef/yolo11n_v1/weights/best.pt")
    if best_weights.exists():
        best_model = YOLO(str(best_weights))
        best_model.export(format="tflite", half=True, imgsz=imgsz, nms=True)
        print("[MidnightChef] Exported FP16 TFLite model successfully.")


if __name__ == "__main__":
    train_and_export()

