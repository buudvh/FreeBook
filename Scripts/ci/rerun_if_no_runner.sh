#!/usr/bin/env bash
# Chạy lại một lượt CI bị huỷ vì GitHub không cấp được máy (tối đa 2 lần chạy lại).
# Không đụng tới lượt lỗi code, lượt người dùng tự huỷ, hay lượt đã có bản push mới hơn.
#   rerun_if_no_runner.sh <run_id>           chạy lại và chờ tới khi xong hoặc hết lượt
#   rerun_if_no_runner.sh --check <run_id>   exit 0 nếu lượt đó đang đủ điều kiện chạy lại
# Biến: GITHUB_REPOSITORY (mặc định buudvh/freebook), DRY_RUN=1 (chỉ in, không chạy lại).
set -euo pipefail

REPO="${GITHUB_REPOSITORY:-buudvh/freebook}"
MAX_ATTEMPT=3
check_only=0
if [ "${1:-}" = "--check" ]; then check_only=1; shift; fi
RUN_ID="${1:?thiếu run_id}"

run_field() { gh api "repos/$REPO/actions/runs/$RUN_ID" --jq ".$1"; }

# Mọi job không thành công đều chưa chạy bước nào và GitHub ghi "not acquired by Runner".
no_runner() {
  local jobs id steps
  jobs=$(gh api "repos/$REPO/actions/runs/$RUN_ID/jobs" \
    --jq '.jobs[] | select(.conclusion != "success" and .conclusion != "skipped") | "\(.id) \(.steps | length)"')
  [ -n "$jobs" ] || return 1
  while read -r id steps; do
    [ "$steps" = "0" ] || return 1
    gh api "repos/$REPO/check-runs/$id/annotations" --jq '.[].message' | grep -q "not acquired by Runner" || return 1
  done <<< "$jobs"
}

# Có lượt mới hơn trên cùng nhánh thì không chạy lại lượt cũ (tránh phát hành đè bản mới bằng bản cũ).
superseded() {
  local workflow branch number latest
  workflow=$(run_field workflow_id)
  branch=$(run_field head_branch)
  number=$(run_field run_number)
  latest=$(gh api "repos/$REPO/actions/workflows/$workflow/runs?branch=$branch&per_page=1" --jq '.workflow_runs[0].run_number')
  [ "$latest" -gt "$number" ]
}

eligible() {
  [ "$(run_field conclusion)" != "success" ] || { echo "Lượt $RUN_ID đã xanh."; return 1; }
  [ "$(run_field run_attempt)" -lt "$MAX_ATTEMPT" ] || { echo "Lượt $RUN_ID đã chạy đủ $MAX_ATTEMPT lần."; return 1; }
  no_runner || { echo "Lượt $RUN_ID không phải do thiếu máy."; return 1; }
  ! superseded || { echo "Lượt $RUN_ID đã có bản mới hơn, bỏ qua."; return 1; }
}

while true; do
  if [ "$(run_field status)" != "completed" ]; then
    [ "$check_only" = 0 ] || exit 1
    sleep 60
    continue
  fi
  eligible || exit "$check_only"
  if [ "$check_only" = 1 ] || [ "${DRY_RUN:-0}" = 1 ]; then
    echo "Lượt $RUN_ID bị huỷ vì thiếu máy, đủ điều kiện chạy lại."
    exit 0
  fi
  echo "Chạy lại lượt $RUN_ID (đã chạy $(run_field run_attempt) lần)."
  gh api -X POST "repos/$REPO/actions/runs/$RUN_ID/rerun" >/dev/null
  sleep 60
done
