#!/usr/bin/env python3
"""Regenerate the dependency-free Xcode project after adding Swift source files."""
from __future__ import annotations

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT_NAME = "SkinPulse"


def oid(key: str) -> str:
    return hashlib.md5(key.encode("utf-8")).hexdigest()[:24].upper()


def q(value: str) -> str:
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'


def setting_value(value) -> str:
    if isinstance(value, list):
        return "(" + ", ".join(q(str(v)) for v in value) + ",)"
    return q(str(value))


project_id = oid("project")
main_group_id = oid("group:main")
products_group_id = oid("group:Products")
config_ref = oid("file:Config.xcconfig")
readme_ref = oid("file:README.md")

app_target = oid("target:SkinPulse")
widget_target = oid("target:SkinPulseWidget")
tests_target = oid("target:SkinPulseTests")
app_product = oid("product:SkinPulse.app")
widget_product = oid("product:SkinPulseWidget.appex")
tests_product = oid("product:SkinPulseTests.xctest")

file_types = {
    ".swift": "sourcecode.swift",
    ".plist": "text.plist.xml",
    ".entitlements": "text.plist.entitlements",
    ".xcassets": "folder.assetcatalog",
    ".xcconfig": "text.xcconfig",
    ".md": "net.daringfireball.markdown",
}
source_roots = ["SkinPulse", "Shared", "SkinPulseWidget", "SkinPulseTests"]
files: dict[str, dict] = {}
groups: dict[str, dict] = {}


def add_file(relative: Path):
    rel = relative.as_posix()
    if rel in files:
        return files[rel]["id"]
    ref = oid("file:" + rel)
    files[rel] = {
        "id": ref,
        "type": file_types.get(relative.suffix, "text"),
        "name": relative.name,
    }
    return ref


for folder in source_roots:
    base = ROOT / folder
    if not base.exists():
        continue
    groups[folder] = {"id": oid("group:" + folder), "name": folder, "path": folder, "children": []}
    for path in sorted(base.rglob("*")):
        # Asset catalogs are single PBXFileReferences; their contents are not
        # separate Xcode groups or build files.
        if any(parent.suffix == ".xcassets" for parent in path.parents):
            continue
        if path.is_dir():
            rel = path.relative_to(ROOT)
            if path.suffix == ".xcassets":
                ref = add_file(rel)
                parent = path.parent.relative_to(ROOT).as_posix()
                groups[parent]["children"].append((path.name, ref))
                continue
            rel_posix = rel.as_posix()
            groups[rel_posix] = {"id": oid("group:" + rel_posix), "name": path.name, "path": path.name, "children": []}
        elif path.suffix in file_types:
            rel = path.relative_to(ROOT)
            ref = add_file(rel)
            parent = path.parent.relative_to(ROOT).as_posix()
            groups[parent]["children"].append((path.name, ref))

# Link directory groups to parents after every directory has been registered.
for rel, group in list(groups.items()):
    parent = Path(rel).parent.as_posix()
    if parent != "." and parent in groups:
        groups[parent]["children"].append((group["name"], group["id"]))
for group in groups.values():
    group["children"] = sorted(set(group["children"]), key=lambda item: item[0])

app_swift = sorted(
    [p for p in files if p.startswith("SkinPulse/") and p.endswith(".swift")]
    + [p for p in files if p.startswith("Shared/") and p.endswith(".swift")]
)
widget_swift = sorted(
    [p for p in files if p.startswith("SkinPulseWidget/") and p.endswith(".swift")]
    + [p for p in files if p.startswith("Shared/") and p.endswith(".swift")]
)
test_swift = sorted(p for p in files if p.startswith("SkinPulseTests/") and p.endswith(".swift"))
app_assets = sorted(p for p in files if p.startswith("SkinPulse/") and p.endswith(".xcassets"))

app_sources_phase = oid("phase:app:sources")
widget_sources_phase = oid("phase:widget:sources")
tests_sources_phase = oid("phase:tests:sources")
app_frameworks_phase = oid("phase:app:frameworks")
widget_frameworks_phase = oid("phase:widget:frameworks")
tests_frameworks_phase = oid("phase:tests:frameworks")
app_resources_phase = oid("phase:app:resources")
app_embed_phase = oid("phase:app:embed")

lines: list[str] = []
lines += [
    "// !$*UTF8*$!",
    "{",
    "\tarchiveVersion = 1;",
    "\tclasses = {\n\t};",
    "\tobjectVersion = 60;",
    "\tobjects = {",
]

# Build files
lines.append("\n/* Begin PBXBuildFile section */")
for target_name, paths in [("app", app_swift), ("widget", widget_swift), ("tests", test_swift)]:
    for rel in paths:
        lines.append(f"\t\t{oid('build:' + target_name + ':' + rel)} = {{isa = PBXBuildFile; fileRef = {files[rel]['id']}; }};")
for rel in app_assets:
    lines.append(f"\t\t{oid('build:app:resource:' + rel)} = {{isa = PBXBuildFile; fileRef = {files[rel]['id']}; }};")
lines.append(f"\t\t{oid('build:app:embed:widget')} = {{isa = PBXBuildFile; fileRef = {widget_product}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};")
lines.append("/* End PBXBuildFile section */")

# Proxies
lines.append("\n/* Begin PBXContainerItemProxy section */")
for name, target in [("app-widget", widget_target), ("tests-app", app_target)]:
    lines.append(f"\t\t{oid('proxy:' + name)} = {{isa = PBXContainerItemProxy; containerPortal = {project_id}; proxyType = 1; remoteGlobalIDString = {target}; remoteInfo = {target}; }};")
lines.append("/* End PBXContainerItemProxy section */")

# Copy files
lines.append("\n/* Begin PBXCopyFilesBuildPhase section */")
lines.append(f"\t\t{app_embed_phase} = {{isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = \"\"; dstSubfolderSpec = 13; files = ({oid('build:app:embed:widget')}, ); name = \"Embed App Extensions\"; runOnlyForDeploymentPostprocessing = 0; }};")
lines.append("/* End PBXCopyFilesBuildPhase section */")

# File references
lines.append("\n/* Begin PBXFileReference section */")
for rel, item in sorted(files.items()):
    lines.append(f"\t\t{item['id']} = {{isa = PBXFileReference; lastKnownFileType = {item['type']}; path = {q(item['name'])}; sourceTree = \"<group>\"; }};")
lines += [
    f"\t\t{config_ref} = {{isa = PBXFileReference; lastKnownFileType = text.xcconfig; path = Config.xcconfig; sourceTree = \"<group>\"; }};",
    f"\t\t{readme_ref} = {{isa = PBXFileReference; lastKnownFileType = net.daringfireball.markdown; path = README.md; sourceTree = \"<group>\"; }};",
    f"\t\t{app_product} = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = SkinPulse.app; sourceTree = BUILT_PRODUCTS_DIR; }};",
    f"\t\t{widget_product} = {{isa = PBXFileReference; explicitFileType = wrapper.app-extension; includeInIndex = 0; path = SkinPulseWidget.appex; sourceTree = BUILT_PRODUCTS_DIR; }};",
    f"\t\t{tests_product} = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = SkinPulseTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};",
]
lines.append("/* End PBXFileReference section */")

# Framework phases
lines.append("\n/* Begin PBXFrameworksBuildPhase section */")
for phase in [app_frameworks_phase, widget_frameworks_phase, tests_frameworks_phase]:
    lines.append(f"\t\t{phase} = {{isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; }};")
lines.append("/* End PBXFrameworksBuildPhase section */")

# Groups
lines.append("\n/* Begin PBXGroup section */")
root_children = [("SkinPulse", groups["SkinPulse"]["id"]), ("Shared", groups["Shared"]["id"]), ("SkinPulseWidget", groups["SkinPulseWidget"]["id"]), ("SkinPulseTests", groups["SkinPulseTests"]["id"]), ("Config.xcconfig", config_ref), ("README.md", readme_ref), ("Products", products_group_id)]
lines.append(f"\t\t{main_group_id} = {{isa = PBXGroup; children = ({''.join(child + ', ' for _, child in root_children)}); sourceTree = \"<group>\"; }};")
lines.append(f"\t\t{products_group_id} = {{isa = PBXGroup; children = ({app_product}, {widget_product}, {tests_product}, ); name = Products; sourceTree = \"<group>\"; }};")
for rel, group in sorted(groups.items()):
    children = "".join(child + ", " for _, child in group["children"])
    lines.append(f"\t\t{group['id']} = {{isa = PBXGroup; children = ({children}); path = {q(group['path'])}; sourceTree = \"<group>\"; }};")
lines.append("/* End PBXGroup section */")

# Native targets
lines.append("\n/* Begin PBXNativeTarget section */")
target_specs = [
    (app_target, "SkinPulse", app_product, "com.apple.product-type.application", [app_sources_phase, app_frameworks_phase, app_resources_phase, app_embed_phase], [oid("dependency:app-widget")], oid("configlist:app")),
    (widget_target, "SkinPulseWidget", widget_product, "com.apple.product-type.app-extension", [widget_sources_phase, widget_frameworks_phase], [], oid("configlist:widget")),
    (tests_target, "SkinPulseTests", tests_product, "com.apple.product-type.bundle.unit-test", [tests_sources_phase, tests_frameworks_phase], [oid("dependency:tests-app")], oid("configlist:tests")),
]
for target, name, product, product_type, phases, dependencies, config_list in target_specs:
    phase_text = "".join(phase + ", " for phase in phases)
    dependency_text = "".join(dep + ", " for dep in dependencies)
    lines.append(f"\t\t{target} = {{isa = PBXNativeTarget; buildConfigurationList = {config_list}; buildPhases = ({phase_text}); buildRules = (); dependencies = ({dependency_text}); name = {name}; productName = {name}; productReference = {product}; productType = \"{product_type}\"; }};")
lines.append("/* End PBXNativeTarget section */")

# Project
lines.append("\n/* Begin PBXProject section */")
lines.append(f"\t\t{project_id} = {{isa = PBXProject; attributes = {{BuildIndependentTargetsInParallel = 1; LastUpgradeCheck = 1600; TargetAttributes = {{{app_target} = {{CreatedOnToolsVersion = 16.0; }}; {widget_target} = {{CreatedOnToolsVersion = 16.0; }}; {tests_target} = {{CreatedOnToolsVersion = 16.0; TestTargetID = {app_target}; }}; }}; }}; buildConfigurationList = {oid('configlist:project')}; compatibilityVersion = \"Xcode 14.0\"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base, ru, ); mainGroup = {main_group_id}; productRefGroup = {products_group_id}; projectDirPath = \"\"; projectRoot = \"\"; targets = ({app_target}, {widget_target}, {tests_target}, ); }};")
lines.append("/* End PBXProject section */")

# Resources
lines.append("\n/* Begin PBXResourcesBuildPhase section */")
resource_files = "".join(oid("build:app:resource:" + rel) + ", " for rel in app_assets)
lines.append(f"\t\t{app_resources_phase} = {{isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ({resource_files}); runOnlyForDeploymentPostprocessing = 0; }};")
lines.append("/* End PBXResourcesBuildPhase section */")

# Sources
lines.append("\n/* Begin PBXSourcesBuildPhase section */")
for phase, target_name, paths in [(app_sources_phase, "app", app_swift), (widget_sources_phase, "widget", widget_swift), (tests_sources_phase, "tests", test_swift)]:
    build_files = "".join(oid("build:" + target_name + ":" + rel) + ", " for rel in paths)
    lines.append(f"\t\t{phase} = {{isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ({build_files}); runOnlyForDeploymentPostprocessing = 0; }};")
lines.append("/* End PBXSourcesBuildPhase section */")

# Dependencies
lines.append("\n/* Begin PBXTargetDependency section */")
lines.append(f"\t\t{oid('dependency:app-widget')} = {{isa = PBXTargetDependency; target = {widget_target}; targetProxy = {oid('proxy:app-widget')}; }};")
lines.append(f"\t\t{oid('dependency:tests-app')} = {{isa = PBXTargetDependency; target = {app_target}; targetProxy = {oid('proxy:tests-app')}; }};")
lines.append("/* End PBXTargetDependency section */")

# Configuration objects
common_project = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "CLANG_ENABLE_MODULES": "YES",
    "COPY_PHASE_STRIP": "NO",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "GCC_NO_COMMON_BLOCKS": "YES",
    "SDKROOT": "iphoneos",
}
app_settings = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_ENTITLEMENTS": "SkinPulse/SkinPulse.entitlements",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "102",
    "ENABLE_PREVIEWS": "YES",
    "GENERATE_INFOPLIST_FILE": "NO",
    "INFOPLIST_FILE": "SkinPulse/Info.plist",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
    "MARKETING_VERSION": "1.01",
    "PRODUCT_BUNDLE_IDENTIFIER": "$(BUNDLE_IDENTIFIER_PREFIX).SkinPulse",
    "PRODUCT_NAME": "SkinPulse",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "TARGETED_DEVICE_FAMILY": "1",
}
widget_settings = {
    "CODE_SIGN_ENTITLEMENTS": "SkinPulseWidget/SkinPulseWidget.entitlements",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "102",
    "GENERATE_INFOPLIST_FILE": "NO",
    "INFOPLIST_FILE": "SkinPulseWidget/Info.plist",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"],
    "MARKETING_VERSION": "1.01",
    "PRODUCT_BUNDLE_IDENTIFIER": "$(BUNDLE_IDENTIFIER_PREFIX).SkinPulse.Widget",
    "PRODUCT_NAME": "SkinPulseWidget",
    "SKIP_INSTALL": "YES",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "TARGETED_DEVICE_FAMILY": "1",
}
tests_settings = {
    "BUNDLE_LOADER": "$(TEST_HOST)",
    "CODE_SIGN_STYLE": "Automatic",
    "GENERATE_INFOPLIST_FILE": "YES",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@loader_path/Frameworks"],
    "PRODUCT_BUNDLE_IDENTIFIER": "$(BUNDLE_IDENTIFIER_PREFIX).SkinPulseTests",
    "PRODUCT_NAME": "SkinPulseTests",
    "SWIFT_EMIT_LOC_STRINGS": "NO",
    "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/SkinPulse.app/SkinPulse",
}

lines.append("\n/* Begin XCBuildConfiguration section */")
config_ids = {}
for owner, settings in [("project", common_project), ("app", app_settings), ("widget", widget_settings), ("tests", tests_settings)]:
    for mode in ["Debug", "Release"]:
        config_id = oid(f"config:{owner}:{mode}")
        config_ids[(owner, mode)] = config_id
        merged = dict(settings)
        if mode == "Debug":
            merged.update({"ENABLE_TESTABILITY": "YES", "GCC_OPTIMIZATION_LEVEL": "0", "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE", "ONLY_ACTIVE_ARCH": "YES", "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG", "SWIFT_OPTIMIZATION_LEVEL": "-Onone", "DEBUG_INFORMATION_FORMAT": "dwarf"})
        else:
            merged.update({"DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "ENABLE_NS_ASSERTIONS": "NO", "SWIFT_COMPILATION_MODE": "wholemodule", "SWIFT_OPTIMIZATION_LEVEL": "-O", "VALIDATE_PRODUCT": "YES"})
        body = "; ".join(f"{key} = {setting_value(merged[key])}" for key in sorted(merged)) + ";"
        base = f"baseConfigurationReference = {config_ref}; " if owner == "project" else ""
        lines.append(f"\t\t{config_id} = {{isa = XCBuildConfiguration; {base}buildSettings = {{{body} }}; name = {mode}; }};")
lines.append("/* End XCBuildConfiguration section */")

lines.append("\n/* Begin XCConfigurationList section */")
for owner in ["project", "app", "widget", "tests"]:
    lines.append(f"\t\t{oid('configlist:' + owner)} = {{isa = XCConfigurationList; buildConfigurations = ({config_ids[(owner, 'Debug')]}, {config_ids[(owner, 'Release')]}, ); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }};")
lines.append("/* End XCConfigurationList section */")

lines += ["\t};", f"\trootObject = {project_id};", "}", ""]

project_dir = ROOT / "SkinPulse.xcodeproj"
project_dir.mkdir(exist_ok=True)
(project_dir / "project.pbxproj").write_text("\n".join(lines), encoding="utf-8")


def buildable(target: str, name: str, artifact: str) -> str:
    return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="{artifact}" BlueprintName="{name}" ReferencedContainer="container:SkinPulse.xcodeproj"></BuildableReference>'


scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
    <BuildActionEntries>
      <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{buildable(app_target, 'SkinPulse', 'SkinPulse.app')}</BuildActionEntry>
    </BuildActionEntries>
  </BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES" codeCoverageEnabled="YES">
    <Testables><TestableReference skipped="NO">{buildable(tests_target, 'SkinPulseTests', 'SkinPulseTests.xctest')}</TestableReference></Testables>
  </TestAction>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
    <BuildableProductRunnable runnableDebuggingMode="0">{buildable(app_target, 'SkinPulse', 'SkinPulse.app')}</BuildableProductRunnable>
  </LaunchAction>
  <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
    <BuildableProductRunnable runnableDebuggingMode="0">{buildable(app_target, 'SkinPulse', 'SkinPulse.app')}</BuildableProductRunnable>
  </ProfileAction>
  <AnalyzeAction buildConfiguration="Debug"></AnalyzeAction>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"></ArchiveAction>
</Scheme>
'''
scheme_dir = project_dir / "xcshareddata" / "xcschemes"
scheme_dir.mkdir(parents=True, exist_ok=True)
(scheme_dir / "SkinPulse.xcscheme").write_text(scheme, encoding="utf-8")
print(f"Generated {project_dir}")
print(f"Sources: app={len(app_swift)}, widget={len(widget_swift)}, tests={len(test_swift)}")
