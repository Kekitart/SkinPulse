#!/usr/bin/env python3
"""Create and verify the clean source-project handoff archive."""
from __future__ import annotations

import hashlib
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT.parent / "SkinPulse-1.01-stable.zip"
EXCLUDED_PARTS = {".git", "__pycache__", "DerivedData", "build", "research"}
EXCLUDED_SUFFIXES = {".pyc", ".pyo", ".DS_Store"}

files = []
for path in sorted(ROOT.rglob("*")):
    if not path.is_file():
        continue
    relative = path.relative_to(ROOT)
    if any(part in EXCLUDED_PARTS for part in relative.parts):
        continue
    if path.suffix in EXCLUDED_SUFFIXES or path.name == ".DS_Store":
        continue
    files.append((path, Path(ROOT.name) / relative))

with zipfile.ZipFile(OUTPUT, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
    for path, relative in files:
        archive.write(path, relative.as_posix())

required = {
    "SkinPulse/SkinPulse.xcodeproj/project.pbxproj",
    "SkinPulse/SkinPulse.xcodeproj/xcshareddata/xcschemes/SkinPulse.xcscheme",
    "SkinPulse/README.md",
    "SkinPulse/CHANGELOG.md",
    "SkinPulse/Config.xcconfig",
    "SkinPulse/SkinPulse/SkinPulseApp.swift",
    "SkinPulse/SkinPulse/GitHubUpdateChecker.swift",
    "SkinPulse/SkinPulseWidget/SkinPulseWidget.swift",
    "SkinPulse/Shared/RefreshCoordinator.swift",
    "SkinPulse/Shared/GrowthNotifications.swift",
    "SkinPulse/Shared/PortfolioChartView.swift",
    "SkinPulse/Shared/AppearanceSettings.swift",
    "SkinPulse/SkinPulseTests/GrowthNotificationTests.swift",
    "SkinPulse/SkinPulseTests/ChartPeriodTests.swift",
    "SkinPulse/SkinPulseTests/UpdateCheckerTests.swift",
    "SkinPulse/SkinPulseTests/PerformanceCalculatorTests.swift",
    "SkinPulse/SkinPulse/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
    "SkinPulse/tools/validate_project.py",
    "SkinPulse/.github/workflows/ios.yml",
    "SkinPulse/.github/workflows/unsigned-ipa.yml",
    "SkinPulse/.gitignore",
}
with zipfile.ZipFile(OUTPUT, "r") as archive:
    names = set(archive.namelist())
    assert required <= names, f"Missing archive entries: {required - names}"
    assert archive.testzip() is None, "Archive CRC validation failed"
    assert not any("/research/" in name or "message-queue-assets" in name for name in names)
    assert not any(name.endswith((".p12", ".mobileprovision", ".env")) for name in names)

sha256 = hashlib.sha256(OUTPUT.read_bytes()).hexdigest()
print(f"Archive: {OUTPUT}")
print(f"Files: {len(files)}")
print(f"Size: {OUTPUT.stat().st_size} bytes")
print(f"SHA-256: {sha256}")
print("Required entries and ZIP CRC checks passed.")
