#!/usr/bin/env bash
# Tạo hai tiếng ồn nền của TTS (`brown-noise.m4a`, `pink-noise.m4a`) bằng ffmpeg; workflow `vieneu-nano-static.yml` mục
# `background-music` chạy rồi đăng lên `tts/music/` của kho dữ liệu app.
#   bash Scripts/generate_noise_sounds.sh <thư mục ra>
# Hai kênh độc lập, 50 giây, đuôi trộn vào đầu (đẳng công suất) nên lặp không hở, -24 LUFS như các tiếng môi trường khác.
set -euo pipefail

OUT="$1"
LOOP=50
FADE=5
mkdir -p "$OUT"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

make_noise() {
  local name="$1" color="$2" seed="$3"
  local source="anoisesrc=color=$color:sample_rate=44100:amplitude=0.5:duration=$((LOOP + FADE))"
  ffmpeg -v error -y \
    -f lavfi -i "$source:seed=$seed" -f lavfi -i "$source:seed=$((seed + 1))" \
    -filter_complex "[0][1]amerge=inputs=2,highpass=f=25,asplit=3[a][b][c];
      [a]atrim=$LOOP:$((LOOP + FADE)),asetpts=PTS-STARTPTS,afade=t=out:d=$FADE:curve=qsin[tail];
      [b]atrim=0:$FADE,asetpts=PTS-STARTPTS,afade=t=in:d=$FADE:curve=qsin[head];
      [c]atrim=$FADE:$LOOP,asetpts=PTS-STARTPTS[body];
      [tail][head]amix=inputs=2:normalize=0[joint];
      [joint][body]concat=n=2:v=0:a=1[out]" \
    -map "[out]" -c:a pcm_f32le "$WORK/$name.wav"
  local loudness gain
  loudness="$(ffmpeg -hide_banner -i "$WORK/$name.wav" -af ebur128 -f null - 2>&1 | awk '/^ *I:/ {value=$2} END {print value}')"
  gain="$(awk -v value="$loudness" 'BEGIN {print -24 - value}')"
  ffmpeg -v error -y -i "$WORK/$name.wav" -af "volume=${gain}dB" -c:a aac -b:a 96k -movflags +faststart "$OUT/$name.m4a"
}

make_noise brown-noise brown 1101
make_noise pink-noise pink 2202
