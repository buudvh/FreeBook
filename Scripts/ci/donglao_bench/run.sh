#!/usr/bin/env bash
set -euo pipefail
R=$PWD; B=$R/Scripts/ci/donglao_bench; W=$R/build/dlb; mkdir -p $W/out; cd $W
H=https://huggingface.co
curl -sSfL -o allq8.gguf $H/raikiri1498/TangCongCacData/resolve/1620c998dc08751fe16b1f02a2b87a34d10feca7/tts/donglao/student-allq8.gguf &
curl -sSfL -o f16.gguf $H/DongLao/DongLao-TTS-v1-f16-gguf/resolve/main/student-f16.gguf &
curl -sSfL -o q8.gguf $H/DongLao/DongLao-TTS-v1-q8_0-gguf/resolve/main/student-q8_0.gguf &
mkdir base && cd base && git init -q && git fetch -q --depth 1 https://github.com/DongLaoAI/donglao-tts.git $(tr -d '[:space:]' < $R/Scripts/ci/donglao_ref.txt) && git checkout -q FETCH_HEAD
sed -i '' 's# src/frontend.cpp)#)#' cpp/CMakeLists.txt
git apply $R/Scripts/ci/donglao_patches/dtts-latent-api.patch; cd ..
cp -R base new; git -C new apply $R/Scripts/ci/donglao_patches/dtts-lm-energy.patch
wait
for v in base new; do
  cmake -S $v/cpp -B b_$v -DCMAKE_BUILD_TYPE=Release -DGGML_METAL=OFF -DGGML_BLAS=OFF -DGGML_OPENMP=OFF -DGGML_NATIVE=OFF -DGGML_LLAMAFILE=ON -DGGML_CPU_ARM_ARCH=armv8.2-a+dotprod+fp16 > /dev/null
  cmake --build b_$v --target dtts_c -j3 2>&1 | grep -E 'error|Built target dtts_c'
  L=$(find b_$v -name 'libdtts_c*.dylib' -type f | head -1)
  clang++ -O2 -std=c++17 -I$v/cpp/src $B/bench.cpp -o b_$v/bench b_$v/libdtts_c.dylib -Wl,-rpath,$W/b_$v
  clang++ -O2 -std=c++17 -I$v/cpp/src -I$v/cpp/third_party/ggml/include $B/tf.cpp -o b_$v/tf $(find b_$v -name '*.a') -framework Accelerate -framework Foundation
done
for v in v minh-thu duc-anh gia-han; do for m in allq8 q8 f16; do for b in base new; do
  b_$b/bench $m.gguf $B/$v.f32 $B/lines2.txt out/$b-$m-$v.lat 0 > /dev/null
done; done; done
ls -l out
