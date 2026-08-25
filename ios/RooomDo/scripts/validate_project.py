#!/usr/bin/env python3
from __future__ import annotations

import json
import plistlib
import re
import sys
import uuid
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
ERRORS: list[str] = []


def check(condition: bool, message: str) -> None:
    if not condition:
        ERRORS.append(message)


def load_json(path: Path) -> dict:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:
        ERRORS.append(f"JSON破損: {path.relative_to(ROOT)}: {exc}")
        return {}


def validate_files() -> None:
    files = [path for path in ROOT.rglob("*") if path.is_file()]
    check(bool(files), "ファイルがありません")
    for path in files:
        relative = path.relative_to(ROOT)
        check(path.stat().st_size > 0, f"空ファイル: {relative}")
        for part in relative.parts:
            check(bool(re.fullmatch(r"[A-Za-z0-9._-]+", part)), f"Windows互換外の名称: {relative}")

    forbidden = re.compile(r"\bTODO\b|\bTBD\b|dummy|ダミー|提出不可", re.IGNORECASE)
    for path in files:
        if path.suffix.lower() not in {".swift", ".md", ".json", ".plist", ".storekit", ".yml", ".pbxproj", ".xcscheme"}:
            continue
        text = path.read_text(encoding="utf-8")
        check(forbidden.search(text) is None, f"未完成表記を検出: {path.relative_to(ROOT)}")


def validate_plists() -> None:
    paths = [
        ROOT / "Configuration/Info.plist",
        ROOT / "Configuration/RooomDo.entitlements",
        ROOT / "RooomDo/Resources/PrivacyInfo.xcprivacy",
    ]
    for path in paths:
        try:
            with path.open("rb") as handle:
                plistlib.load(handle)
        except Exception as exc:
            ERRORS.append(f"plist破損: {path.relative_to(ROOT)}: {exc}")


def validate_configuration() -> None:
    app_info = load_json(ROOT / "AppStore/app_information.json")
    subscription = load_json(ROOT / "AppStore/subscription.json")
    storekit = load_json(ROOT / "StoreKit/RooomDo.storekit")

    bundle_id = "com.rooomtech.rooomdo"
    product_id = "com.rooomtech.rooomdo.premium.monthly"

    pbx = (ROOT / "RooomDo.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
    source = (ROOT / "RooomDo/Services/SubscriptionManager.swift").read_text(encoding="utf-8")

    check(app_info.get("bundle_id") == bundle_id, "App StoreのBundle ID不一致")
    check(bundle_id in pbx, "XcodeプロジェクトのBundle ID不一致")
    check(subscription.get("product_id") == product_id, "App Storeの商品ID不一致")
    check(product_id in source, "Swiftの商品ID不一致")
    check(product_id in json.dumps(storekit), "StoreKitの商品ID不一致")
    check(subscription.get("price_jpy") == 500, "月額が500円ではありません")

    for value in re.findall(r'"([0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12})"', json.dumps(storekit)):
        try:
            uuid.UUID(value)
        except ValueError:
            ERRORS.append(f"StoreKit UUID不正: {value}")


def validate_xcode_project() -> None:
    path = ROOT / "RooomDo.xcodeproj/project.pbxproj"
    text = path.read_text(encoding="utf-8")
    check(text.count("{") == text.count("}"), "project.pbxprojの波括弧が不一致")
    check(text.count("(") == text.count(")"), "project.pbxprojの丸括弧が不一致")

    defined = set(re.findall(r"^\s*([A-F0-9]{24})[^\n]*=\s*\{", text, re.MULTILINE))
    referenced = set(re.findall(r"\b([A-F0-9]{24})\b", text))
    missing = sorted(referenced - defined)
    check(not missing, f"project.pbxprojの未定義ID: {', '.join(missing)}")

    expected_sources = {path.name for path in (ROOT / "RooomDo").rglob("*.swift")}
    expected_tests = {path.name for path in (ROOT / "RooomDoTests").rglob("*.swift")}
    for filename in sorted(expected_sources | expected_tests):
        check(text.count(f"/* {filename}") >= 2, f"Xcode参照不足: {filename}")


def validate_assets() -> None:
    icon_path = ROOT / "RooomDo/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
    try:
        with Image.open(icon_path) as image:
            check(image.size == (1024, 1024), "App Iconが1024x1024ではありません")
            check(image.mode == "RGB", "App Iconにアルファチャンネルが残っています")
    except Exception as exc:
        ERRORS.append(f"App Icon破損: {exc}")

    contents = load_json(ROOT / "RooomDo/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json")
    filenames = [item.get("filename") for item in contents.get("images", [])]
    check("AppIcon-1024.png" in filenames, "App Iconカタログの参照不一致")


def validate_metadata() -> None:
    limits = {
        "name.txt": 30,
        "subtitle.txt": 30,
        "promotional_text.txt": 170,
        "keywords.txt": 100,
    }
    for locale in ["ja-JP", "en-US"]:
        folder = ROOT / "AppStore/metadata" / locale
        for filename, limit in limits.items():
            value = (folder / filename).read_text(encoding="utf-8").strip()
            check(len(value) <= limit, f"{locale}/{filename}が{limit}文字超過: {len(value)}")


def main() -> int:
    validate_files()
    validate_plists()
    validate_configuration()
    validate_xcode_project()
    validate_assets()
    validate_metadata()

    if ERRORS:
        print("検証失敗")
        for error in ERRORS:
            print(f"- {error}")
        return 1

    file_count = sum(1 for path in ROOT.rglob("*") if path.is_file())
    swift_count = sum(1 for path in ROOT.rglob("*.swift"))
    print(f"検証成功: {file_count}ファイル、Swift {swift_count}ファイル")
    return 0


if __name__ == "__main__":
    sys.exit(main())
