#!/usr/bin/env python3
"""Static, platform-independent checks; this is not an Xcode build."""
from __future__ import annotations

import hashlib
import json
import plistlib
import re
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "SkinPulse.xcodeproj" / "project.pbxproj"


def oid(key: str) -> str:
    return hashlib.md5(key.encode("utf-8")).hexdigest()[:24].upper()


def read_plist(relative: str) -> dict:
    with (ROOT / relative).open("rb") as handle:
        return plistlib.load(handle)


def phase_build_files(text: str, phase_id: str) -> list[str]:
    match = re.search(
        rf"^\s*{phase_id} = \{{isa = PBX\w+BuildPhase;.*?files = \((.*?)\);",
        text,
        re.MULTILINE | re.DOTALL,
    )
    assert match, f"Missing build phase {phase_id}"
    return re.findall(r"\b[A-F0-9]{24}\b", match.group(1))


def main() -> None:
    assert PROJECT.is_file(), "Missing project.pbxproj"
    text = PROJECT.read_text(encoding="utf-8")

    # Every 24-character object reference must have exactly one definition.
    definitions = re.findall(r"^\s*([A-F0-9]{24}) = \{isa = ", text, re.MULTILINE)
    definition_counts = Counter(definitions)
    assert all(count == 1 for count in definition_counts.values()), "Duplicate PBX object IDs"
    referenced = set(re.findall(r"\b[A-F0-9]{24}\b", text))
    assert referenced == set(definitions), f"Unresolved/unused PBX IDs: {referenced ^ set(definitions)}"

    file_refs = {
        match.group(1): match.group(2)
        for match in re.finditer(
            r'^\s*([A-F0-9]{24}) = \{isa = PBXFileReference;.*?path = "?([^";]+)"?; sourceTree',
            text,
            re.MULTILINE,
        )
    }
    build_refs = {
        match.group(1): match.group(2)
        for match in re.finditer(
            r"^\s*([A-F0-9]{24}) = \{isa = PBXBuildFile; fileRef = ([A-F0-9]{24});",
            text,
            re.MULTILINE,
        )
    }

    def source_names(target: str) -> set[str]:
        ids = phase_build_files(text, oid(f"phase:{target}:sources"))
        return {file_refs[build_refs[item]] for item in ids}

    app_disk = {p.name for p in (ROOT / "SkinPulse").rglob("*.swift")}
    widget_disk = {p.name for p in (ROOT / "SkinPulseWidget").rglob("*.swift")}
    shared_disk = {p.name for p in (ROOT / "Shared").rglob("*.swift")}
    tests_disk = {p.name for p in (ROOT / "SkinPulseTests").rglob("*.swift")}
    assert source_names("app") == app_disk | shared_disk, "App source membership mismatch"
    assert source_names("widget") == widget_disk | shared_disk, "Widget source membership mismatch"
    assert source_names("tests") == tests_disk, "Test source membership mismatch"

    # The asset catalog must be both visible in the project and compiled by the app.
    asset_ref = oid("file:SkinPulse/Assets.xcassets")
    asset_build = oid("build:app:resource:SkinPulse/Assets.xcassets")
    assert asset_ref in file_refs and file_refs[asset_ref] == "Assets.xcassets"
    assert "lastKnownFileType = folder.assetcatalog" in text
    assert asset_build in phase_build_files(text, oid("phase:app:resources"))
    assert oid("build:app:embed:widget") in phase_build_files(text, oid("phase:app:embed"))

    app_info = read_plist("SkinPulse/Info.plist")
    widget_info = read_plist("SkinPulseWidget/Info.plist")
    for info in (app_info, widget_info):
        assert info["SkinPulseAppGroup"] == "$(APP_GROUP_ID)"
        assert info["SkinPulseKeychainAccessGroup"] == "$(AppIdentifierPrefix)$(KEYCHAIN_ACCESS_GROUP)"
    assert app_info["CFBundleURLTypes"][0]["CFBundleURLSchemes"] == ["skinpulse"]
    assert widget_info["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.widgetkit-extension"

    entitlement_sets = []
    for relative in ("SkinPulse/SkinPulse.entitlements", "SkinPulseWidget/SkinPulseWidget.entitlements"):
        entitlements = read_plist(relative)
        assert entitlements["com.apple.security.application-groups"] == ["$(APP_GROUP_ID)"]
        assert entitlements["keychain-access-groups"] == ["$(AppIdentifierPrefix)$(KEYCHAIN_ACCESS_GROUP)"]
        entitlement_sets.append(entitlements)
    assert entitlement_sets[0] == entitlement_sets[1], "App and widget entitlements differ"

    config = (ROOT / "Config.xcconfig").read_text(encoding="utf-8")
    for key in ("BUNDLE_IDENTIFIER_PREFIX", "APP_GROUP_ID", "KEYCHAIN_ACCESS_GROUP"):
        assert re.search(rf"^{key} = \S+$", config, re.MULTILINE), f"Missing {key}"
    assert "IPHONEOS_DEPLOYMENT_TARGET = 17.0" in config

    for json_path in (ROOT / "SkinPulse" / "Assets.xcassets").rglob("*.json"):
        json.loads(json_path.read_text(encoding="utf-8"))
    icon_json = json.loads((ROOT / "SkinPulse/Assets.xcassets/AppIcon.appiconset/Contents.json").read_text(encoding="utf-8"))
    assert icon_json["images"][0]["filename"] == "AppIcon.png"
    icon_path = ROOT / "SkinPulse/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
    with Image.open(icon_path) as icon:
        assert icon.size == (1024, 1024), icon.size
        assert icon.format == "PNG"
        icon.verify()

    scheme_path = ROOT / "SkinPulse.xcodeproj/xcshareddata/xcschemes/SkinPulse.xcscheme"
    scheme = ET.parse(scheme_path).getroot()
    blueprint_ids = {node.attrib["BlueprintIdentifier"] for node in scheme.iter("BuildableReference")}
    assert {oid("target:SkinPulse"), oid("target:SkinPulseWidget"), oid("target:SkinPulseTests")} >= blueprint_ids
    assert any(node.attrib.get("BlueprintName") == "SkinPulseTests" for node in scheme.iter("BuildableReference"))

    source_paths = list(ROOT.glob("Shared/**/*.swift")) + list(ROOT.glob("SkinPulse/**/*.swift")) + list(ROOT.glob("SkinPulseWidget/**/*.swift"))
    all_source = "\n".join(path.read_text(encoding="utf-8") for path in source_paths)
    assert "kSecAttrAccessGroup as String" in all_source
    assert "import Combine" in (ROOT / "SkinPulse/AppModel.swift").read_text(encoding="utf-8")
    assert "Проверенная целевая конфигурация" not in all_source
    assert not re.search(r"Double\.random|Int\.random|arc4random", all_source), "Unexpected random values in production source"
    assert not list(ROOT.rglob(".env")), "Unexpected environment secret file"
    assert not list(ROOT.rglob("*.p12")) and not list(ROOT.rglob("*.mobileprovision")), "Signing material must not be bundled"
    assert "research" not in text and "message-queue-assets" not in text

    workflow_path = ROOT / ".github/workflows/ios.yml"
    workflow = workflow_path.read_text(encoding="utf-8")
    for required in (
        "runs-on: xcode-27",
        "/Applications/Xcode_27.2.app/Contents/Developer",
        "actions/checkout@v6",
        "actions/upload-artifact@v7",
        "clean build test",
        "platform=iOS Simulator,name=iPhone 17,OS=27.2",
        "CODE_SIGNING_ALLOWED=NO",
    ):
        assert required in workflow, f"Missing CI setting: {required}"
    assert (ROOT / ".gitignore").is_file()

    print("Static project validation passed.")
    print(f"Sources: app={len(app_disk | shared_disk)}, widget={len(widget_disk | shared_disk)}, tests={len(tests_disk)}")
    print("Plists, entitlements, asset JSON, icon, scheme, PBX references and target membership are consistent.")
    print("No Swift compilation, Xcode build, unit-test execution or device validation was performed.")


if __name__ == "__main__":
    main()
