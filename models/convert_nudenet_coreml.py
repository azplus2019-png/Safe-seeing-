#!/usr/bin/env python3
"""Convert NudeNet 320n to a CoreML .mlpackage (YOLOv8n, 320x320, no NMS).

This is the procedure used to produce models/nudenet-320n.mlpackage.
It uses the Ultralytics export path, which is the maintained one: coremltools'
ONNX frontend was deprecated and then removed, so coremltools 9 cannot read the
released 320n.onnx directly.

    python3 convert_nudenet_coreml.py                    # writes ./out/nudenet-320n.mlpackage
    python3 convert_nudenet_coreml.py --out /tmp/models

Requirements: python3, ~4 GB free disk, ~4 GB RAM, internet.
Runs on Linux or macOS; the .mlpackage it writes is compiled by Xcode for iOS.
"""
import argparse
import shutil
import sys
import urllib.request
from pathlib import Path

WEIGHTS_URL = "https://github.com/notAI-tech/NudeNet/releases/download/v3.4-weights/320n.pt"
ONNX_URL = "https://github.com/notAI-tech/NudeNet/releases/download/v3.4-weights/320n.onnx"


def download(url: str, dest: Path) -> Path:
    if not dest.exists():
        print(f"downloading {url}")
        urllib.request.urlretrieve(url, dest)
    return dest


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="out", help="output directory")
    ap.add_argument("--imgsz", type=int, default=320)
    args = ap.parse_args()

    out = Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)

    from ultralytics import YOLO  # imported late so --help works without it

    pt = download(WEIGHTS_URL, out / "320n.pt")
    download(ONNX_URL, out / "320n.onnx")  # reference for the accuracy check

    model = YOLO(str(pt))
    exported = model.export(format="coreml", nms=False, imgsz=args.imgsz)
    exported = Path(str(exported))

    target = out / "nudenet-320n.mlpackage"
    if exported.resolve() != target and exported.exists():
        if target.exists():
            shutil.rmtree(target)
        shutil.move(str(exported), str(target))

    print(f"wrote {target}")
    print("classes:", model.names)
    return 0


if __name__ == "__main__":
    sys.exit(main())
