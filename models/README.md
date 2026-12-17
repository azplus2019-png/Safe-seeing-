# CoreML models for the M0 de-risk spike

**Status: NOT converted. This folder contains the conversion scripts, not finished models.**

I tried to produce both `.mlpackage` files on the team's Linux build box and **both conversions were killed**
(exit 137, out of memory) before writing an artifact. Nothing here is a converted model, and nothing here
should be treated as one. What is here is the exact, tested-as-far-as-it-goes procedure, so the conversion is
one command instead of an afternoon of guessing.

## What is in here

| File | What it is |
|---|---|
| `convert_whisper_base_coreml.sh` | converts whisper `base` -> CoreML **encoder** `.mlpackage` (wraps whisper.cpp's own `convert-whisper-to-coreml.py`) |
| `convert_nudenet_coreml.py` | converts NudeNet `320n` -> CoreML `.mlpackage` (Ultralytics exporter, `nms=False`, 320x320) |
| `README.md` | this file |

There are no `.mlpackage` files in this folder yet, and no download link, because no file was produced.

## What was actually run here (Linux x86_64, Python 3.12, 3.9 GB RAM, 3.1 GB disk)

Verified to work:

- `coremltools==9.0` installs and imports on Linux (`manylinux` wheel). It converts; it cannot run a model
  (no `libcoremlpython`), which is expected and does not matter for conversion.
- `torch 2.16.0+cpu` installs; coremltools warns it is newer than the 2.7 it was tested against.
- `openai-whisper 20231117` + `ane-transformers 0.1.1` install (whisper needs `--no-deps` plus
  `tiktoken numba more-itertools tqdm regex`; installing the newer `openai-whisper` pulls transformers/triton
  and is what blew the disk and memory budget here).
- whisper.cpp's `convert-whisper-to-coreml.py` loads `base` (139 MB checkpoint downloads fine) and starts
  converting.
- NudeNet's `320n.pt` and `320n.onnx` (v3.4 weights release) download fine.

Where it stopped:

- `convert-whisper-to-coreml.py --model base --encoder-only True --optimize-ane True` was **killed (137)
  twice** — once with default threads, once with `OMP_NUM_THREADS=1`, `MALLOC_ARENA_MAX=2` and the browser
  killed to free ~1.2 GB. Peak conversion memory is above what this box has left after torch.
- The NudeNet export never ran: `pip install ultralytics` was killed for the same reason, and the disk was
  down to ~430 MB free at that point.

So: **the scripts are unproven end to end.** They encode the correct commands and the correct interface
(see below), but no `.mlpackage` has come out of them on this machine. Do not report them as working until a
run finishes.

## The two interfaces (what the scripts aim to produce)

- whisper `base` encoder: input `logmel_data` `(1, 80, 3000)`, output `output` `(1, 1500, 512)`, ML Program,
  `compute_precision=FLOAT32` unless `QUANTIZE=True`. This is what whisper.cpp's CoreML loader expects; the
  decoder is not converted and stays in `ggml-base.bin`.
- NudeNet `320n`: YOLOv8n at 320x320, **no NMS baked in**, so boxes are decoded on the Swift side, as the
  cloud pipeline does with the ONNX build.

## The shortest path to a real model

On the Mac mini (or any machine with ~8 GB free RAM and ~4 GB disk):

```
./convert_whisper_base_coreml.sh          # -> out/whisper.cpp/models/coreml-encoder-base.mlpackage
python3 convert_nudenet_coreml.py         # -> out/nudenet-320n.mlpackage
```

Then compile for the phone (macOS only, needs Xcode):

```
xcrun coremlc compile coreml-encoder-base.mlpackage models/
mv models/coreml-encoder-base.mlmodelc models/ggml-base-encoder.mlmodelc
```

If the whisper conversion still fails on the i7, drop `OPTIMIZE_ANE=True` (that is the flag the protocol
already flags as the likely culprit) and re-run. If it fails for memory, convert `tiny` first to prove the
pipeline, then `base`.

## What Deborah must verify on the iPhone

The conversion is not the finish line; the phone is. Each of these is a line in the spike report:

1. **whisper loads.** `-DWHISPER_COREML=1` build, `ggml-base-encoder.mlmodelc` next to `ggml-base.bin`.
   Success = `whisper_init_state: Core ML model loaded` **and** `COREML = 1` in `system_info:`.
2. **The transcript is unchanged.** Same clip with CoreML on and off; compare text. A model that loads and
   transcribes nonsense is a failed conversion.
3. **The speed-up is real.** Time the same clip both ways, report the ratio (§8 wants a numeric RTF). The i7
   has no Neural Engine, so this number can only come from the iPhone 14.
4. **Heat and background time.** Run the whole film's audio, not the 30-minute clip, and watch for thermal
   throttling and background suspension — two of the three M0 risks.
5. **NudeNet loads and the shapes match.** One frame through it; output should be `(1, 4 + classes, 2100)`.
6. **NudeNet's labels still line up.** Same test images through `320n.onnx` (onnxruntime, on the Mac) and the
   CoreML build on the phone; the six classes we act on — `BUTTOCKS_EXPOSED`, `FEMALE_BREAST_EXPOSED`,
   `FEMALE_GENITALIA_EXPOSED`, `MALE_BREAST_EXPOSED`, `ANUS_EXPOSED`, `MALE_GENITALIA_EXPOSED`
   (see `../nsfw_detector.py`) — must come out in the same order. If they do not, the filter cuts the wrong thing.
7. **NudeNet speed.** Per-frame inference on the phone; a film is ~150k frames at 24 fps.

Record each as pass/fail against `docs/m0-spike-protocol.md` §8.
