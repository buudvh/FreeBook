#!/usr/bin/env python3
"""Sinh file phím tắt "Tàng Công Các Siri" (CHƯA KÝ) cho trình đọc "Siri giọng hay (Phím tắt)" (1.3.1299).

Phím tắt lặp: hỏi app đoạn cần đọc (`GET /siri/next`) → "Tạo âm thanh nói từ văn bản" (giọng Siri) → gửi file tiếng
về app (`POST /siri/audio?token=…&id=…`) — giao thức ở `Sources/Services/TTS/SiriShortcut/SiriShortcutHTTPConnection.swift`.

- URL hỏi việc chứa mã bí mật sinh trên máy người dùng ⇒ là **câu hỏi khi thêm** (`WFWorkflowImportQuestions`): lúc thêm
  phím tắt, iOS hỏi dán URL đó (thẻ Phím tắt ở Cài đặt TTS có nút chép).
- URL gửi tiếng dựng từ URL hỏi việc: "Thay thế văn bản" `/siri/next` → `/siri/audio`, rồi nối `&id=<id>` — khỏi hỏi
  hai URL.
- Hết 9999 vòng thì tự chạy lại chính nó.
- Tự động hoá "Khi mở LiveContainer" không nằm trong file được (iOS không cho chia sẻ tự động hoá) — người dùng tự tạo.

iOS 15+ chỉ nhập file đã ký: ký bằng `shortcuts sign --mode anyone -i <file> -o <file>` trên Mac **đã đăng nhập
iCloud** — runner GitHub không ký được (1.3.1302, `.claude/rules/ci-release.md`).
Định dạng theo trình biên dịch Cherri (electrikmilk/cherri) + tài liệu định dạng file phím tắt; **chưa** đối chiếu với
file xuất từ máy thật — sai khoá thì iOS báo lỗi lúc mở file, hoặc hành động hiện ô trống.

Dùng: `python Tools/siri-shortcut/build_shortcut.py --out build/unsigned.shortcut [--xml build/unsigned.xml]`.
"""

from __future__ import annotations

import argparse
import plistlib
import sys
import uuid
from pathlib import Path

SHORTCUT_NAME = "Tàng Công Các Siri"  # trùng `SiriShortcutTTSSettings.defaultShortcutName` (nút "Chạy phím tắt" gọi theo tên)
DEFAULT_NEXT_URL = "http://127.0.0.1:41873/siri/next?token="  # cổng mặc định `SiriShortcutTTSSettings`
REPEAT_COUNT = 9999
OBJECT_REPLACEMENT = "￼"

# Điều kiện "có giá trị bất kỳ" của hành động Nếu (Cherri: Any = 100, Empty = 101).
CONDITION_HAS_ANY_VALUE = 100

INPUT_CLASSES = [
    "WFAppContentItem", "WFAppStoreAppContentItem", "WFArticleContentItem", "WFContactContentItem",
    "WFDateContentItem", "WFEmailAddressContentItem", "WFFolderContentItem", "WFGenericFileContentItem",
    "WFImageContentItem", "WFiTunesProductContentItem", "WFLocationContentItem", "WFDCMapsLinkContentItem",
    "WFAVAssetContentItem", "WFPDFContentItem", "WFPhoneNumberContentItem", "WFRichTextContentItem",
    "WFSafariWebPageContentItem", "WFStringContentItem", "WFURLContentItem",
]


def new_uuid() -> str:
    return str(uuid.uuid4()).upper()


def utf16_length(text: str) -> int:
    return len(text.encode("utf-16-le")) // 2


def action(identifier: str, **parameters) -> dict:
    return {
        "WFWorkflowActionIdentifier": f"is.workflow.actions.{identifier}",
        "WFWorkflowActionParameters": parameters,
    }


def output(output_uuid: str, name: str) -> dict:
    """Biến "kết quả của hành động trước" (magic variable)."""
    return {"Type": "ActionOutput", "OutputUUID": output_uuid, "OutputName": name}


def attachment(ref: dict) -> dict:
    return {"Value": ref, "WFSerializationType": "WFTextTokenAttachment"}


def token_string(*parts) -> dict:
    """Chữ có chèn biến: mỗi biến là một U+FFFC, vị trí tính theo UTF-16."""
    text = ""
    ranges: dict[str, dict] = {}
    for part in parts:
        if isinstance(part, str):
            text += part
        else:
            ranges[f"{{{utf16_length(text)}, 1}}"] = part
            text += OBJECT_REPLACEMENT
    return {"Value": {"string": text, "attachmentsByRange": ranges}, "WFSerializationType": "WFTextTokenString"}


def build_workflow(name: str = SHORTCUT_NAME) -> dict:
    url_id, contents_id, text_id, audio_id, job_id, audio_url_id = (new_uuid() for _ in range(6))
    repeat_group, if_group = new_uuid(), new_uuid()

    url = output(url_id, "Text")
    contents = output(contents_id, "Contents of URL")
    text = output(text_id, "Dictionary Value")
    audio = output(audio_id, "Spoken Audio")
    job = output(job_id, "Dictionary Value")
    audio_url = output(audio_url_id, "Updated Text")

    note = (
        "Tàng Công Các — Siri giọng hay (Phím tắt).\n"
        "1. Chạm vào hành động \"Tạo âm thanh nói\" bên dưới, chọn giọng Siri tiếng Việt.\n"
        "2. Tạo tự động hoá: Tự động hoá › + › Ứng dụng › LiveContainer › Được mở › Chạy ngay › chọn phím tắt này.\n"
        "3. Đổi tên phím tắt thì sửa cả ô tên ở thẻ Phím tắt (Cài đặt TTS)."
    )

    actions = [
        action("comment", WFCommentActionText=note),
        # [1] URL hỏi việc — câu hỏi khi thêm (ActionIndex 1).
        action("gettext", UUID=url_id, WFTextActionText=DEFAULT_NEXT_URL),
        # Chờ app bật máy chủ khi tự động hoá chạy phím tắt lúc vừa mở app.
        action("delay", WFDelayTime=2),
        action("repeat.count", GroupingIdentifier=repeat_group, WFControlFlowMode=0, WFRepeatCount=REPEAT_COUNT),
        action("downloadurl", UUID=contents_id, WFURL=token_string(url), WFHTTPMethod="GET", ShowHeaders=False),
        action("getvalueforkey", UUID=text_id, WFGetDictionaryValueType="Value", WFDictionaryKey="text",
               WFInput=attachment(contents)),
        action("conditional", GroupingIdentifier=if_group, WFControlFlowMode=0,
               WFCondition=CONDITION_HAS_ANY_VALUE, WFInput={"Type": "Variable", "Variable": attachment(text)}),
        action("makespokenaudiofromtext", UUID=audio_id, WFInput=token_string(text)),
        action("getvalueforkey", UUID=job_id, WFGetDictionaryValueType="Value", WFDictionaryKey="id",
               WFInput=attachment(contents)),
        action("text.replace", UUID=audio_url_id, WFInput=token_string(url),
               WFReplaceTextFind="/siri/next", WFReplaceTextReplace="/siri/audio"),
        action("downloadurl", WFURL=token_string(audio_url, "&id=", job), WFHTTPMethod="POST",
               WFHTTPBodyType="File", WFRequestVariable=attachment(audio), ShowHeaders=False),
        action("conditional", GroupingIdentifier=if_group, WFControlFlowMode=2),
        action("repeat.count", GroupingIdentifier=repeat_group, WFControlFlowMode=2),
        action("runworkflow", WFWorkflowName=name, WFWorkflow={"isSelf": True, "workflowName": name}),
    ]

    questions = [{
        "ActionIndex": 1,
        "Category": "Parameter",
        "DefaultValue": DEFAULT_NEXT_URL,
        "ParameterKey": "WFTextActionText",
        "Text": "Dán \"URL hỏi việc\" — Tàng Công Các › Cài đặt TTS › Siri giọng hay (Phím tắt) › thẻ Phím tắt › nút chép.",
    }]

    return {
        "WFWorkflowActions": actions,
        "WFWorkflowClientVersion": "2605.0.5",
        "WFWorkflowHasOutputFallback": False,
        "WFWorkflowHasShortcutInputVariables": False,
        "WFWorkflowIcon": {"WFWorkflowIconGlyphNumber": 59511, "WFWorkflowIconStartColor": 4282601983},
        "WFWorkflowImportQuestions": questions,
        "WFWorkflowInputContentItemClasses": INPUT_CLASSES,
        "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowOutputContentItemClasses": [],
        "WFQuickActionSurfaces": [],
        "WFWorkflowTypes": [],
    }


def check(workflow: dict) -> list[str]:
    """Tự kiểm: mọi biến trỏ tới UUID có thật và nằm **trước** chỗ dùng; khối Lặp / Nếu mở – đóng khớp nhau."""
    problems: list[str] = []
    actions = workflow["WFWorkflowActions"]
    declared: set[str] = set()
    open_groups: list[str] = []

    def refs(value):
        if isinstance(value, dict):
            if value.get("Type") == "ActionOutput":
                yield value["OutputUUID"]
            for child in value.values():
                yield from refs(child)
        elif isinstance(value, list):
            for child in value:
                yield from refs(child)

    for index, item in enumerate(actions):
        params = item["WFWorkflowActionParameters"]
        for ref in refs(params):
            if ref not in declared:
                problems.append(f"hành động {index}: biến {ref} chưa có hành động nào sinh ra trước đó")
        if "UUID" in params:
            declared.add(params["UUID"])
        group = params.get("GroupingIdentifier")
        mode = params.get("WFControlFlowMode")
        if group is not None and mode == 0:
            open_groups.append(group)
        elif group is not None and mode == 2:
            if not open_groups or open_groups[-1] != group:
                problems.append(f"hành động {index}: đóng khối {group} không khớp khối đang mở")
            else:
                open_groups.pop()
    if open_groups:
        problems.append(f"còn khối chưa đóng: {open_groups}")
    for question in workflow["WFWorkflowImportQuestions"]:
        target = actions[question["ActionIndex"]]["WFWorkflowActionParameters"]
        if question["ParameterKey"] not in target:
            problems.append(f"câu hỏi khi thêm trỏ tới khoá {question['ParameterKey']} không có ở hành động {question['ActionIndex']}")
    return problems


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", required=True, type=Path, help="file .shortcut (plist nhị phân, chưa ký)")
    parser.add_argument("--xml", type=Path, help="bản plist XML để đọc soát (tuỳ chọn)")
    args = parser.parse_args()

    workflow = build_workflow()
    problems = check(workflow)
    if problems:
        for problem in problems:
            print(f"LỖI: {problem}", file=sys.stderr)
        return 1

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes(plistlib.dumps(workflow, fmt=plistlib.FMT_BINARY))
    if args.xml:
        args.xml.parent.mkdir(parents=True, exist_ok=True)
        args.xml.write_bytes(plistlib.dumps(workflow, fmt=plistlib.FMT_XML))
    print(f"Đã ghi {args.out} ({args.out.stat().st_size} byte, {len(workflow['WFWorkflowActions'])} hành động)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
