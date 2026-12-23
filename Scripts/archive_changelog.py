#!/usr/bin/env python3
"""Giữ Docs/CodeGraph/CHANGELOG.md ngắn: dời entry cũ nhất sang CHANGELOG.archive.md.

Chạy sau khi thêm entry mới. Không quá MAX_ENTRIES entry thì không làm gì; vượt thì chỉ giữ KEEP_ENTRIES entry mới nhất,
phần còn lại chuyển nguyên văn lên đầu phần entry của file lưu trữ. Không cần mở file lưu trữ (rất lớn) bằng tay.
"""

import re
import sys
from pathlib import Path

MAX_ENTRIES = 15
KEEP_ENTRIES = 10
FOLDER = Path(__file__).resolve().parent.parent / "Docs" / "CodeGraph"
ENTRY_START = re.compile(r"(?m)^(?=## \[\d+\.\d+\.\d+\])")


def split_entries(text):
    head, *entries = ENTRY_START.split(text)
    return head, entries


def read(path):
    with open(path, encoding="utf-8", newline="") as handle:
        return handle.read()


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="") as handle:
        handle.write(text)


def main():
    changelog, archive = FOLDER / "CHANGELOG.md", FOLDER / "CHANGELOG.archive.md"
    head, entries = split_entries(read(changelog))
    if len(entries) <= MAX_ENTRIES:
        print(f"CHANGELOG.md có {len(entries)} entry (tối đa {MAX_ENTRIES}), không cần dời.")
        return 0

    kept, moved = entries[:KEEP_ENTRIES], entries[KEEP_ENTRIES:]
    archive_head, archived = split_entries(read(archive))
    # Ghi file lưu trữ trước: dừng giữa chừng thì trùng entry chứ không mất entry.
    write(archive, archive_head + "".join(e.rstrip() + "\n\n" for e in moved) + "".join(archived))
    write(changelog, head + "".join(kept).rstrip() + "\n")
    print(f"Đã dời {len(moved)} entry sang CHANGELOG.archive.md, giữ {len(kept)} entry mới nhất.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
