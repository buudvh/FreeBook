#!/usr/bin/env bash
# Chờ lượt build IPA của một commit rồi in kết quả ngắn gọn, để agent không phải tự hỏi GitHub nhiều lần.
#   watch_ci.sh [commit]      mặc định HEAD
# Exit: 0 xanh, 1 đỏ (kèm dòng lỗi), 2 chưa xong sau MAX_WAIT giây (gọi lại), 3 thiếu máy và hết lượt chạy lại,
#       4 commit này không có lượt build.
set -euo pipefail

REPO="${GITHUB_REPOSITORY:-buudvh/freebook}"
WORKFLOW="build-ipa.yml"
MAX_WAIT="${MAX_WAIT:-570}"
INTERVAL="${INTERVAL:-60}"
RERUN="$(dirname "$0")/rerun_if_no_runner.sh"
SHA=$(git rev-parse "${1:-HEAD}")
START=$SECONDS

while true; do
  run=$(gh api "repos/$REPO/actions/workflows/$WORKFLOW/runs?head_sha=$SHA&per_page=1" \
    --jq '.workflow_runs[0] // empty | "\(.id) \(.status) \(.conclusion) \(.run_attempt) \(.html_url)"')
  if [ -z "$run" ]; then
    if [ $((SECONDS - START)) -ge 90 ]; then echo "KHÔNG CÓ BUILD cho ${SHA:0:7}"; exit 4; fi
  else
    read -r id status conclusion attempt url <<< "$run"
    if [ "$status" = "completed" ]; then
      if [ "$conclusion" = "success" ]; then echo "XANH ${SHA:0:7} $url"; exit 0; fi
      if bash "$RERUN" --check "$id" >/dev/null; then
        : # workflow rerun-no-runner sẽ chạy lại, chờ tiếp
      else
        jobs=$(gh api "repos/$REPO/actions/runs/$id/jobs" --jq '.jobs[] | select(.conclusion != "success") | "\(.id) \(.steps | length)"')
        if [ -n "$jobs" ] && ! grep -qv ' 0$' <<< "$jobs" \
          && gh api "repos/$REPO/check-runs/${jobs%% *}/annotations" --jq '.[].message' | grep -q "not acquired by Runner"; then
          echo "THIẾU MÁY, không chạy lại nữa (đã chạy $attempt lần hoặc có bản mới hơn) $url"; exit 3
        fi
        echo "ĐỎ ${SHA:0:7} ($conclusion) $url"
        while read -r job _; do
          [ -n "$job" ] || continue
          gh api "repos/$REPO/actions/jobs/$job/logs" 2>/dev/null \
            | grep -E "error:|##\[error\]" | grep -v "\[36;1m" | sed -E 's/^[0-9T:.-]+Z +//; s#/Users/runner/work/[^/]+/[^/]+/##' \
            | awk '!seen[$0]++' | head -15 || true
        done <<< "$jobs"
        exit 1
      fi
    fi
  fi
  if [ $((SECONDS - START)) -ge "$MAX_WAIT" ]; then echo "CHƯA XONG ${SHA:0:7}: gọi lại lệnh này."; exit 2; fi
  sleep "$INTERVAL"
done
