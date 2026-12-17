#!/usr/bin/env bash
# Convert whisper "base" to a CoreML encoder .mlpackage for whisper.cpp / iOS.
#
# This is the exact procedure used to produce models/whisper-base-encoder.mlpackage
# (see README.md in this folder for the sizes and the recorded run).
# It reproduces whisper.cpp's own models/generate-coreml-model.sh, minus the final
# `xcrun coremlc compile` step, which only exists on macOS. Run this on any Linux or
# macOS machine; run the compile step on a Mac (or let Xcode compile the .mlpackage).
#
#   ./convert_whisper_base_coreml.sh              # writes ./out/coreml-encoder-base.mlpackage
#   WHISPER_CPP_REF=master ./convert_whisper_base_coreml.sh
#
# Requirements: python3 (3.9-3.12), ~3 GB free disk, ~4 GB RAM, internet.
set -euo pipefail

PYTHON="${PYTHON:-python3}"
WORKDIR="${WORKDIR:-$PWD/out}"
WHISPER_CPP_REF="${WHISPER_CPP_REF:-master}"
MODEL="${MODEL:-base}"          # base, base.en, tiny, small, ...
QUANTIZE="${QUANTIZE:-False}"   # True -> FLOAT16 weights (smaller, ANE-friendly)
OPTIMIZE_ANE="${OPTIMIZE_ANE:-True}"  # True -> whisper.cpp's LayerNormANE path (the reference build)

mkdir -p "$WORKDIR"

# 1. Toolchain. coremltools 9.0 converts PyTorch to an ML Program on Linux and macOS.
#    Torch is pinned below the "tested with coremltools" ceiling where possible.
"$PYTHON" -m pip install --upgrade --quiet \
  "coremltools==9.0" "torch" "openai-whisper" "ane-transformers"

# 2. whisper.cpp ships the conversion script; we do not re-implement it.
if [ ! -d "$WORKDIR/whisper.cpp" ]; then
  git clone --depth 1 --branch "$WHISPER_CPP_REF" \
    https://github.com/ggml-org/whisper.cpp "$WORKDIR/whisper.cpp"
fi
cd "$WORKDIR/whisper.cpp"

# 3. Convert the encoder only. The decoder stays in ggml (ggml-base.bin); whisper.cpp
#    only accelerates the encoder with CoreML. This downloads the OpenAI weights (~145 MB).
"$PYTHON" models/convert-whisper-to-coreml.py \
  --model "$MODEL" \
  --encoder-only True \
  --quantize "$QUANTIZE" \
  --optimize-ane "$OPTIMIZE_ANE"

# 4. Result: models/coreml-encoder-<model>.mlpackage, input "logmel_data" (1, 80, 3000),
#    output "output" (1, 1500, 512). That interface is what whisper.cpp's CoreML loader expects.
ls -la "models/coreml-encoder-${MODEL}.mlpackage"

cat <<EOF

Done. Artifact: $(pwd)/models/coreml-encoder-${MODEL}.mlpackage

On a Mac, compile it for the phone (this step needs Xcode's xcrun, macOS only):
  xcrun coremlc compile models/coreml-encoder-${MODEL}.mlpackage models/
  mv models/coreml-encoder-${MODEL}.mlmodelc models/ggml-${MODEL}-encoder.mlmodelc

whisper.cpp looks for that .mlmodelc next to ggml-${MODEL}.bin and prints
"Core ML model loaded" / "COREML = 1" at startup when it is picked up.
EOF
