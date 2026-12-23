#!/usr/bin/env bash
# Dựng DongLao-TTS (runtime C++ + ggml vendored, MIT) cho iOS arm64 thành `DongLao.xcframework` — dynamic framework
# có module map, để Swift `import DongLao` gọi thẳng C API (`cpp/src/dtts_c.h`: dtts_create/free,
# dtts_ids_from_phonemes, dtts_stream…). Chỉ CPU.
#
# Vì sao dynamic framework, không phải thư viện tĩnh: target `dtts_c` của upstream là SHARED, ggml + engine link tĩnh
# vào trong nó ⇒ một file duy nhất để embed, không gom `.a`, không đụng symbol ggml của AudioCpp. Upstream đặt
# hidden visibility cho `dtts_c` và ggml, nhưng target tĩnh `dtts` (engine/lm/decoder/weights) thì không ⇒ script
# chốt thêm danh sách symbol xuất ra (`-exported_symbols_list`, chỉ `dtts_*` của `dtts_c.h` tại commit ghim) và kiểm
# lại bằng `nm` ở cuối.
#
# Vì sao chỉ CPU: iOS không cho app chạy nền dùng GPU, mà TTS phải đọc được khi khoá màn hình. Metal/BLAS của ggml
# mặc định BẬT trên Apple ⇒ phải tắt tường minh; giữ llamafile (tinyBLAS) + threadpool riêng của ggml như upstream
# đo (cpp/README.md), tắt OpenMP (Apple clang không có) và native (đang cross-compile).
#
# Frontend/main/tests: `cpp/CMakeLists.txt` của upstream KHÔNG có option tắt — nó khai vô điều kiện `dtts_cli`,
# `test_lm/dec/e2e/fastmath` và nhét `src/frontend.cpp` (dlopen sea_g2p) vào thư viện tĩnh `dtts`. Chỉ build target
# `dtts_c` thì cli/tests không biên dịch; riêng `frontend.cpp` vẫn biên dịch theo `dtts` dù không ai trong
# `dtts_c`/engine gọi tới nó (chỉ `dtts_cli` dùng) ⇒ script gỡ đúng một file đó khỏi bản clone bằng bản vá tối
# thiểu bên dưới (không tìm thấy chuỗi cần vá là dừng, không vá mò).
#
# Latent API (1.3.1384): `Scripts/ci/donglao_patches/dtts-latent-api.patch` thêm `dtts_generate_latents` /
# `dtts_free_latents` / `dtts_latent_dim` vào bản clone để app lấy latent [frames, 64] cho decoder Core ML
# (`DongLaoCoreMLDecoder`); `dtts_stream` ggml giữ nguyên làm đường lui. Áp bằng `git apply` — không áp sạch
# là dừng (upstream đổi chỗ vá thì sửa patch, đừng vá mò). Khoá cache CI chỉ hash `build_audiocpp_ios.sh`
# (+ ref/patch AudioCpp) nên sửa patch này / script này / `donglao_ref.txt` đều phải chạm
# `build_audiocpp_ios.sh` để cache làm mới.
#
# Biến môi trường (đều có mặc định):
#   DONG_LAO_REF   commit đầy đủ (40 hex) / tag / nhánh donglao-tts (mặc định đọc Scripts/ci/donglao_ref.txt)
#   OUT_DIR        nơi đặt DongLao.xcframework (mặc định Vendor/AudioCpp — chung thư mục cache CI với AudioCpp, project.yml trỏ vào đây)
#   WORK_DIR       thư mục tạm (mặc định build/donglao-ios)
#   ARM_ARCH       cờ -march cho kernel ggml (mặc định armv8.2-a+dotprod+fp16 = A13 trở lên)
set -euo pipefail

CI_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DONG_LAO_REF="${DONG_LAO_REF:-$(tr -d '[:space:]' < "$CI_DIR/donglao_ref.txt")}"
OUT_DIR="${OUT_DIR:-Vendor/AudioCpp}"
WORK_DIR="${WORK_DIR:-build/donglao-ios}"
ARM_ARCH="${ARM_ARCH:-armv8.2-a+dotprod+fp16}"
DEPLOYMENT_TARGET="17.0"
JOBS="$(sysctl -n hw.logicalcpu 2>/dev/null || echo 4)"

SRC="$WORK_DIR/src"
BUILD="$WORK_DIR/build"
STAGE="$WORK_DIR/stage"
FW="$STAGE/DongLao.framework"

echo "▶ DongLao-TTS $DONG_LAO_REF → $OUT_DIR (iOS $DEPLOYMENT_TARGET arm64, $ARM_ARCH)"
rm -rf "$WORK_DIR" "$OUT_DIR/DongLao.xcframework"
mkdir -p "$SRC" "$OUT_DIR"

# Chỉ lấy đúng commit ghim (fetch theo SHA, depth 1) thay vì clone cả repo; ggml + sea_g2p đã vendored trong cây,
# không submodule. Ref là SHA đầy đủ thì kiểm HEAD khớp tuyệt đối sau khi checkout.
git -C "$SRC" init -q
git -C "$SRC" remote add origin https://github.com/DongLaoAI/donglao-tts.git
git -C "$SRC" fetch -q --depth 1 origin "$DONG_LAO_REF"
git -C "$SRC" checkout -q --detach FETCH_HEAD
DONG_LAO_SHA="$(git -C "$SRC" rev-parse HEAD)"
if [[ "$DONG_LAO_REF" =~ ^[0-9a-f]{40}$ ]] && [ "$DONG_LAO_SHA" != "$DONG_LAO_REF" ]; then
  echo "::error::HEAD $DONG_LAO_SHA không khớp commit ghim $DONG_LAO_REF"
  exit 1
fi
echo "donglao-tts commit: $DONG_LAO_SHA"

# Bản vá tối thiểu trên bản clone: gỡ `src/frontend.cpp` khỏi thư viện tĩnh `dtts` (xem đầu file). `dtts_cli` vẫn
# được khai báo nhưng không build (chỉ build target `dtts_c`) nên không cần frontend để link.
python3 - "$SRC/cpp/CMakeLists.txt" <<'PY'
import sys
path = sys.argv[1]
src = open(path).read()
old = "add_library(dtts STATIC src/weights.cpp src/lm.cpp src/decoder.cpp src/engine.cpp src/frontend.cpp)"
new = "add_library(dtts STATIC src/weights.cpp src/lm.cpp src/decoder.cpp src/engine.cpp)"
if old not in src:
    sys.exit(f"::error::Không thấy dòng add_library(dtts … frontend.cpp) trong {path} — upstream đã đổi CMakeLists, kiểm lại bản vá frontend")
open(path, "w").write(src.replace(old, new, 1))
print("Đã gỡ src/frontend.cpp khỏi target dtts (bản clone)")
PY

# Latent API cho decoder Core ML (xem đầu file): áp patch của repo lên bản clone, hỏng là dừng ngay.
LATENT_PATCH="$CI_DIR/donglao_patches/dtts-latent-api.patch"
if ! git -C "$SRC" apply --check "$LATENT_PATCH"; then
  echo "::error::Patch latent API không áp sạch lên donglao-tts $DONG_LAO_SHA — upstream đã đổi, sửa $LATENT_PATCH"
  exit 1
fi
git -C "$SRC" apply "$LATENT_PATCH"
echo "Đã áp patch latent API (dtts_generate_latents/dtts_free_latents/dtts_latent_dim)"

# Bớt CPU phần LM (1.3.1418): nhớ mẫu giọng trong KV cache, xếp lại trọng số q8 theo CPU_REPACK, GELU NEON. Áp sau latent API.
ENERGY_PATCH="$CI_DIR/donglao_patches/dtts-lm-energy.patch"
if ! git -C "$SRC" apply --check "$ENERGY_PATCH"; then
  echo "::error::Patch bớt CPU không áp sạch lên donglao-tts $DONG_LAO_SHA — upstream đã đổi, sửa $ENERGY_PATCH"
  exit 1
fi
git -C "$SRC" apply "$ENERGY_PATCH"
echo "Đã áp patch bớt CPU (voice cache + repack + GELU NEON)"

# Chỉ xuất symbol C API `dtts_*` (danh sách đúng `cpp/src/dtts_c.h` tại commit ghim): target tĩnh `dtts` không có
# hidden visibility nên không chốt danh sách này thì symbol C++ của engine lọt ra ngoài framework.
EXPORTS="$(cd "$WORK_DIR" && pwd)/dtts_exports.txt"
cat > "$EXPORTS" <<'EOF'
_dtts_default_options
_dtts_default_params
_dtts_create
_dtts_free
_dtts_last_error
_dtts_sample_rate
_dtts_frame_size
_dtts_voice_dim
_dtts_max_voice_frames
_dtts_ids_from_phonemes
_dtts_stream
_dtts_latent_dim
_dtts_generate_latents
_dtts_free_latents
EOF

# CPU only: tắt mọi backend GPU + BLAS (mặc định bật trên Apple), giữ llamafile như upstream.
# NATIVE: đang cross-compile, không dò được máy đích ⇒ tắt, cấp cờ ARM tường minh qua GGML_CPU_ARM_ARCH.
# BUILD_SHARED_LIBS bị upstream ép OFF (ggml tĩnh); chỉ `dtts_c` là SHARED nên cờ exported_symbols_list chỉ chạm nó.
cmake -S "$SRC/cpp" -B "$BUILD" \
  -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_SYSROOT=iphoneos \
  -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-exported_symbols_list,$EXPORTS" \
  -DGGML_CPU=ON \
  -DGGML_METAL=OFF \
  -DGGML_BLAS=OFF \
  -DGGML_CUDA=OFF \
  -DGGML_HIP=OFF \
  -DGGML_VULKAN=OFF \
  -DGGML_WEBGPU=OFF \
  -DGGML_SYCL=OFF \
  -DGGML_OPENCL=OFF \
  -DGGML_MUSA=OFF \
  -DGGML_RPC=OFF \
  -DGGML_OPENMP=OFF \
  -DGGML_NATIVE=OFF \
  -DGGML_CPU_ALL_VARIANTS=OFF \
  -DGGML_BACKEND_DL=OFF \
  -DGGML_LLAMAFILE=ON \
  -DGGML_CPU_ARM_ARCH="$ARM_ARCH"

cmake --build "$BUILD" --target dtts_c -j "$JOBS"

DYLIB="$(find "$BUILD" -name 'libdtts_c*.dylib' -type f | head -n 1)"
if [ -z "$DYLIB" ]; then
  echo "::error::Không thấy libdtts_c*.dylib sau khi build"
  find "$BUILD" -maxdepth 3 \( -name '*.dylib' -o -name '*.a' \) | head -n 40
  exit 1
fi
echo "dylib: $DYLIB ($(du -h "$DYLIB" | cut -f1))"

# ---- Đóng gói framework ----------------------------------------------------------------------------------------
rm -rf "$STAGE"
mkdir -p "$FW/Headers" "$FW/Modules"
cp "$DYLIB" "$FW/DongLao"
install_name_tool -id "@rpath/DongLao.framework/DongLao" "$FW/DongLao"
# Bỏ symbol gỡ lỗi cục bộ (giữ symbol xuất `dtts_*`).
xcrun strip -x -S "$FW/DongLao"
cp "$SRC/cpp/src/dtts_c.h" "$FW/Headers/dtts_c.h"
cp "$SRC/LICENSE" "$FW/LICENSE-donglao-tts.txt"
cp "$SRC/cpp/third_party/ggml/LICENSE" "$FW/LICENSE-ggml.txt"

cat > "$FW/Modules/module.modulemap" <<'EOF'
framework module DongLao {
  umbrella header "dtts_c.h"
  export *
  module * { export * }
}
EOF

cat > "$FW/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleExecutable</key><string>DongLao</string>
  <key>CFBundleIdentifier</key><string>org.donglaotts.DongLao</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>DongLao</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array>
  <key>MinimumOSVersion</key><string>${DEPLOYMENT_TARGET}</string>
  <key>DongLaoCommit</key><string>${DONG_LAO_SHA}</string>
</dict>
</plist>
EOF

echo "Phụ thuộc của DongLao:"
otool -L "$FW/DongLao"
if otool -L "$FW/DongLao" | tail -n +2 | grep -v -E '/usr/lib/|/System/Library/|@rpath/DongLao.framework' ; then
  echo "::error::DongLao còn phụ thuộc dylib ngoài hệ thống (liệt kê ở trên) — framework sẽ không nạp được trên máy"
  exit 1
fi
echo "Symbol dtts_* xuất ra: $(nm -gU "$FW/DongLao" | grep -c ' _dtts_' || true)"
# Đủ 14 hàm của dtts_c.h sau patch latent API (11 gốc + 3 latent) — thiếu là app link hỏng, chặn ngay ở đây cho rõ lỗi.
while read -r symbol; do
  if ! nm -gU "$FW/DongLao" | grep -q " ${symbol}\$"; then
    echo "::error::DongLao không xuất $symbol (dtts_c.h tại $DONG_LAO_SHA)"
    exit 1
  fi
done < "$EXPORTS"
# Và không lọt symbol nào ngoài dtts_* (ggml/engine phải nằm gọn bên trong, tránh đụng AudioCpp).
EXTRA_SYMBOLS="$(nm -gU "$FW/DongLao" | awk '{print $NF}' | grep -v '^_dtts_' || true)"
if [ -n "$EXTRA_SYMBOLS" ]; then
  echo "::error::DongLao lọt symbol ngoài dtts_*:"
  echo "$EXTRA_SYMBOLS" | head -n 40
  exit 1
fi

# ---- Kiểm nhanh: Swift import + link được cho iOS ---------------------------------------------------------------
SMOKE="$WORK_DIR/smoke"
mkdir -p "$SMOKE"
cat > "$SMOKE/main.swift" <<'EOF'
import DongLao
let options = dtts_default_options()
let params = dtts_default_params()
// Latent API (patch của repo): chỉ tham chiếu để chắc header + symbol link được, không gọi với engine rỗng.
let latentDim: (OpaquePointer?) -> Int32 = dtts_latent_dim
_ = latentDim
_ = dtts_generate_latents
_ = dtts_free_latents
print("DongLao lm_threads=\(options.lm_threads) dec_threads=\(options.dec_threads) poll=\(options.poll) temp=\(params.temp)")
EOF
xcrun -sdk iphoneos swiftc -target "arm64-apple-ios${DEPLOYMENT_TARGET}" \
  -F "$STAGE" -framework DongLao \
  -Xlinker -rpath -Xlinker @executable_path/Frameworks \
  "$SMOKE/main.swift" -o "$SMOKE/smoke"
echo "✓ Swift import DongLao + link iOS OK"

# ---- xcframework -------------------------------------------------------------------------------------------------
xcodebuild -create-xcframework -framework "$FW" -output "$OUT_DIR/DongLao.xcframework"
echo "$DONG_LAO_REF $DONG_LAO_SHA $ARM_ARCH" > "$OUT_DIR/STAMP-DongLao"
du -sh "$OUT_DIR/DongLao.xcframework"
echo "✓ $OUT_DIR/DongLao.xcframework"
