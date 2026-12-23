#!/usr/bin/env bash
set -euo pipefail
R=$PWD; B=$R/Scripts/ci/donglao_bench; W=$R/build/dlb; mkdir -p $W; cd $W
sysctl -n machdep.cpu.brand_string; sysctl hw.optional.arm.FEAT_DotProd
curl -sSfL -o m.gguf https://huggingface.co/raikiri1498/TangCongCacData/resolve/1620c998dc08751fe16b1f02a2b87a34d10feca7/tts/donglao/student-allq8.gguf &
curl -sSfL -o f16.gguf https://huggingface.co/DongLao/DongLao-TTS-v1-f16-gguf/resolve/main/student-f16.gguf &
mkdir base && cd base && git init -q && git fetch -q --depth 1 https://github.com/DongLaoAI/donglao-tts.git $(tr -d '[:space:]' < $R/Scripts/ci/donglao_ref.txt) && git checkout -q FETCH_HEAD
sed -i '' 's# src/frontend.cpp)#)#' cpp/CMakeLists.txt
git apply $R/Scripts/ci/donglao_patches/dtts-latent-api.patch; cd ..
cp -R base new; git -C new apply $R/Scripts/ci/donglao_patches/dtts-lm-energy.patch
cp -R base basep; cp -R new newp; python3 $B/prof.py basep; python3 $B/prof.py newp
wait
for v in base new basep newp; do
  cmake -S $v/cpp -B b_$v -DCMAKE_BUILD_TYPE=Release -DGGML_METAL=OFF -DGGML_BLAS=OFF -DGGML_OPENMP=OFF -DGGML_NATIVE=OFF -DGGML_LLAMAFILE=ON -DGGML_CPU_ARM_ARCH=armv8.2-a+dotprod+fp16 > /dev/null
  cmake --build b_$v --target dtts_c -j3 2>&1 | grep -E 'error|Built target dtts_c'
  L=$(find b_$v -name 'libdtts_c*.dylib' -type f | head -1)
  clang++ -O2 -std=c++17 -I$v/cpp/src $B/bench.cpp -o b_$v/bench b_$v/libdtts_c.dylib -Wl,-rpath,$W/b_$v
  clang++ -O2 -std=c++17 -I$v/cpp/src -I$v/cpp/third_party/ggml/include $B/tf.cpp -o b_$v/tf $(find b_$v -name '*.a') -framework Accelerate -framework Foundation
done
run(){ local n=$1; shift; echo "== $n"; env "$@" 2>&1 | grep -v frames=; }
for i in 1 2 3; do
  run base b_base/bench m.gguf $B/v.f32 $B/lines.txt o.base 4
  run "chỉ gelu" DTTS_NO_VOICE_CACHE=1 DTTS_NO_REPACK=1 b_new/bench m.gguf $B/v.f32 $B/lines.txt o.g 4
  run "gelu+repack" DTTS_NO_VOICE_CACHE=1 b_new/bench m.gguf $B/v.f32 $B/lines.txt o.gr 4
  run "gelu+cache" DTTS_NO_REPACK=1 b_new/bench m.gguf $B/v.f32 $B/lines.txt o.gc 4
  run "đủ" b_new/bench m.gguf $B/v.f32 $B/lines.txt o.new 4
done
run "op base" b_basep/bench m.gguf $B/v.f32 $B/lines.txt o.x 4
run "op new" b_newp/bench m.gguf $B/v.f32 $B/lines.txt o.x 4
b_base/tf f16.gguf m.gguf $B/v.f32 $B/lines.txt ref 4
echo "độ lệch so f16:"; for v in base new; do echo $v; b_$v/tf - m.gguf $B/v.f32 $B/lines.txt ref 4; done
echo "f16 new:"; b_new/tf - f16.gguf $B/v.f32 $B/lines.txt ref 4
