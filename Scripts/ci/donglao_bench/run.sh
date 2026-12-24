#!/usr/bin/env bash
set -euo pipefail
R=$PWD; B=$R/Scripts/ci/donglao_bench; W=$R/build/dlb; mkdir -p $W; cd $W
H=https://huggingface.co/raikiri1498/TangCongCacData/resolve
if [ "$1" = coreml ]; then
  for f in decoder_f8.onnx golden.bin decoder.weights; do curl -sSfL -O $H/a5294c40f514e56c9615c575d9fbd86ef98577e9/tts/donglao/coreml/$f & done
  python3 -m venv v; v/bin/pip install -q onnxruntime==1.24.2 numpy onnx; wait
  v/bin/python $B/cml.py
else
  curl -sSfL -o allq8.gguf $H/1620c998dc08751fe16b1f02a2b87a34d10feca7/tts/donglao/student-allq8.gguf &
  mkdir s && cd s && git init -q && git fetch -q --depth 1 https://github.com/DongLaoAI/donglao-tts.git $(tr -d '[:space:]' < $R/Scripts/ci/donglao_ref.txt) && git checkout -q FETCH_HEAD
  sed -i '' 's# src/frontend.cpp)#)#' cpp/CMakeLists.txt
  git apply $R/Scripts/ci/donglao_patches/dtts-latent-api.patch; git apply $R/Scripts/ci/donglao_patches/dtts-lm-energy.patch; cd ..; wait
  cmake -S s/cpp -B b -DCMAKE_BUILD_TYPE=Release -DGGML_METAL=OFF -DGGML_BLAS=OFF -DGGML_OPENMP=OFF -DGGML_NATIVE=OFF -DGGML_LLAMAFILE=ON -DGGML_CPU_ARM_ARCH=armv8.2-a+dotprod+fp16 > /dev/null
  cmake --build b --target dtts_c -j3 2>&1 | grep -E 'error|Built target dtts_c'
  clang++ -O2 -std=c++17 -Is/cpp/src $B/stream.cpp -o b/stream b/libdtts_c.dylib -Wl,-rpath,$W/b
  b/stream allq8.gguf $B/v.f32 $B/lines2.txt
fi
