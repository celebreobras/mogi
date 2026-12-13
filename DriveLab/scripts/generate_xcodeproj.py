#!/usr/bin/env python3
"""Gera DriveLab.xcodeproj (formato do Xcode 16+, objectVersion 77).

O projeto usa pastas sincronizadas: arquivos novos em Sources/<Pasta> entram
automaticamente nos alvos listados em FOLDERS, sem editar o projeto.
Rode de novo só ao mudar alvos, pastas ou configurações:

    python3 scripts/generate_xcodeproj.py

Não depende de bibliotecas externas e funciona em Linux, macOS e no CI.
"""
import hashlib
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROJECT = ROOT / "DriveLab.xcodeproj"

# Pasta em Sources/ -> alvos que compilam o conteúdo.
FOLDERS = {
    "App": ["DriveLab"],
    "Widgets": ["DriveWidgets"],
    "Core": ["DriveLab", "DriveWidgets"],
    "SharedUI": ["DriveLab", "DriveWidgets"],
    "Intents": ["DriveLab", "DriveWidgets"],
}
CONFIG_FILES = [
    ("Base.xcconfig", "text.xcconfig"),
    ("App-Info.plist", "text.plist.xml"),
    ("Widgets-Info.plist", "text.plist.xml"),
    ("DriveLab.entitlements", "text.plist.entitlements"),
    ("DriveWidgets.entitlements", "text.plist.entitlements"),
]


def oid(*parts):
    return hashlib.md5("/".join(parts).encode()).hexdigest()[:24].upper()


def q(value):
    """Cita um valor no formato OpenStep quando necessário."""
    s = str(value)
    if s and all(c.isalnum() or c in "._/$" for c in s) and not s.startswith("$("):
        return s
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def fmt(value, indent):
    pad = "\t" * indent
    if isinstance(value, dict):
        inner = "".join(f"{pad}\t{q(k)} = {fmt(v, indent + 1)};\n" for k, v in value.items())
        return "{\n" + inner + pad + "}"
    if isinstance(value, list):
        inner = "".join(f"{pad}\t{fmt(v, indent + 1)},\n" for v in value)
        return "(\n" + inner + pad + ")"
    return q(value)


objects = {}


def add(key, isa, **fields):
    objects[key] = {"isa": isa, **fields}
    return key


# Arquivos de configuração (grupo comum, fora das pastas sincronizadas).
config_refs = {}
for name, kind in CONFIG_FILES:
    config_refs[name] = add(oid("file", name), "PBXFileReference", lastKnownFileType=kind, path=name, sourceTree="<group>")

# Pastas sincronizadas.
synced = {name: add(oid("sync", name), "PBXFileSystemSynchronizedRootGroup", path=name, sourceTree="<group>") for name in FOLDERS}

# Produtos.
app_ref = add(oid("product", "app"), "PBXFileReference", explicitFileType="wrapper.application",
              includeInIndex="0", path="DriveLab.app", sourceTree="BUILT_PRODUCTS_DIR")
appex_ref = add(oid("product", "appex"), "PBXFileReference", explicitFileType='"wrapper.app-extension"'.strip('"'),
                includeInIndex="0", path="DriveWidgets.appex", sourceTree="BUILT_PRODUCTS_DIR")

# Grupos.
sources_group = add(oid("group", "Sources"), "PBXGroup", children=[synced[n] for n in FOLDERS], path="Sources", sourceTree="<group>")
config_group = add(oid("group", "Config"), "PBXGroup", children=list(config_refs.values()), path="Config", sourceTree="<group>")
products_group = add(oid("group", "Products"), "PBXGroup", children=[app_ref, appex_ref], name="Products", sourceTree="<group>")
main_group = add(oid("group", "main"), "PBXGroup", children=[sources_group, config_group, products_group], sourceTree="<group>")

COMMON = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "CLANG_ENABLE_MODULES": "YES",
    "CLANG_ENABLE_OBJC_ARC": "YES",
    "CODE_SIGN_STYLE": "Automatic",
    "COPY_PHASE_STRIP": "NO",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "GCC_NO_COMMON_BLOCKS": "YES",
    "IPHONEOS_DEPLOYMENT_TARGET": "26.0",
    "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
    "SDKROOT": "iphoneos",
    "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
    "SUPPORTS_MACCATALYST": "NO",
    "SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD": "NO",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "SWIFT_VERSION": "5.0",
    "TARGETED_DEVICE_FAMILY": "1",
}
DEBUG = {
    "DEBUG_INFORMATION_FORMAT": "dwarf",
    "ENABLE_TESTABILITY": "YES",
    "GCC_OPTIMIZATION_LEVEL": "0",
    "ONLY_ACTIVE_ARCH": "YES",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)",
    "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
}
RELEASE = {
    "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
    "ENABLE_NS_ASSERTIONS": "NO",
    "SWIFT_COMPILATION_MODE": "wholemodule",
    "SWIFT_OPTIMIZATION_LEVEL": "-O",
    "VALIDATE_PRODUCT": "YES",
}

TARGET_SETTINGS = {
    "DriveLab": {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_ENTITLEMENTS": "Config/DriveLab.entitlements",
        "ENABLE_PREVIEWS": "YES",
        "GENERATE_INFOPLIST_FILE": "NO",
        "INFOPLIST_FILE": "Config/App-Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": "$(LAB_ID)",
        "PRODUCT_NAME": "$(TARGET_NAME)",
    },
    "DriveWidgets": {
        "APPLICATION_EXTENSION_API_ONLY": "YES",
        "CODE_SIGN_ENTITLEMENTS": "Config/DriveWidgets.entitlements",
        "GENERATE_INFOPLIST_FILE": "NO",
        "INFOPLIST_FILE": "Config/Widgets-Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": "$(LAB_ID).widgets",
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SKIP_INSTALL": "YES",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "WIDGET_EXTENSION $(inherited)",
    },
}


def config_list(owner, per_config):
    ids = []
    for name, extra in per_config.items():
        settings = dict(sorted(extra.items()))
        fields = {"buildSettings": settings, "name": name}
        if owner == "project":
            fields = {"baseConfigurationReference": config_refs["Base.xcconfig"], **fields}
        ids.append(add(oid("config", owner, name), "XCBuildConfiguration", **fields))
    return add(oid("configlist", owner), "XCConfigurationList", buildConfigurations=ids,
               defaultConfigurationIsVisible="0", defaultConfigurationName="Release")


def phases(target):
    return [
        add(oid("phase", target, "sources"), "PBXSourcesBuildPhase", buildActionMask="2147483647", files=[], runOnlyForDeploymentPostprocessing="0"),
        add(oid("phase", target, "frameworks"), "PBXFrameworksBuildPhase", buildActionMask="2147483647", files=[], runOnlyForDeploymentPostprocessing="0"),
        add(oid("phase", target, "resources"), "PBXResourcesBuildPhase", buildActionMask="2147483647", files=[], runOnlyForDeploymentPostprocessing="0"),
    ]


def synced_for(target):
    return [synced[n] for n, targets in FOLDERS.items() if target in targets]


project_id = oid("project")

widgets_target = oid("target", "DriveWidgets")
add(widgets_target, "PBXNativeTarget",
    buildConfigurationList=config_list("DriveWidgets", {
        "Debug": {**TARGET_SETTINGS["DriveWidgets"], "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "WIDGET_EXTENSION DEBUG $(inherited)"},
        "Release": TARGET_SETTINGS["DriveWidgets"]}),
    buildPhases=phases("DriveWidgets"), buildRules=[], dependencies=[],
    fileSystemSynchronizedGroups=synced_for("DriveWidgets"), name="DriveWidgets", packageProductDependencies=[],
    productName="DriveWidgets", productReference=appex_ref, productType="com.apple.product-type.app-extension")

proxy = add(oid("proxy", "DriveWidgets"), "PBXContainerItemProxy", containerPortal=project_id, proxyType="1",
            remoteGlobalIDString=widgets_target, remoteInfo="DriveWidgets")
dependency = add(oid("dependency", "DriveWidgets"), "PBXTargetDependency", target=widgets_target, targetProxy=proxy)
embed_file = add(oid("buildfile", "embed", "appex"), "PBXBuildFile", fileRef=appex_ref,
                 settings={"ATTRIBUTES": ["RemoveHeadersOnCopy"]})
embed_phase = add(oid("phase", "DriveLab", "embed"), "PBXCopyFilesBuildPhase", buildActionMask="2147483647",
                  dstPath="", dstSubfolderSpec="13", files=[embed_file], name="Embed Foundation Extensions",
                  runOnlyForDeploymentPostprocessing="0")

app_target = oid("target", "DriveLab")
add(app_target, "PBXNativeTarget",
    buildConfigurationList=config_list("DriveLab", {"Debug": TARGET_SETTINGS["DriveLab"], "Release": TARGET_SETTINGS["DriveLab"]}),
    buildPhases=phases("DriveLab") + [embed_phase], buildRules=[], dependencies=[dependency],
    fileSystemSynchronizedGroups=synced_for("DriveLab"), name="DriveLab", packageProductDependencies=[],
    productName="DriveLab", productReference=app_ref, productType="com.apple.product-type.application")

add(project_id, "PBXProject",
    attributes={"BuildIndependentTargetsInParallel": "1", "LastSwiftUpdateCheck": "2600", "LastUpgradeCheck": "2600",
                "TargetAttributes": {app_target: {"CreatedOnToolsVersion": "26.0"},
                                     widgets_target: {"CreatedOnToolsVersion": "26.0"}}},
    buildConfigurationList=config_list("project", {"Debug": {**COMMON, **DEBUG}, "Release": {**COMMON, **RELEASE}}),
    developmentRegion="pt-BR", hasScannedForEncodings="0", knownRegions=["pt-BR", "Base"], mainGroup=main_group,
    minimizedProjectReferenceProxies="1", preferredProjectObjectVersion="77", productRefGroup=products_group,
    projectDirPath="", projectRoot="", targets=[app_target, widgets_target])

# Escrita, agrupando por tipo como o Xcode faz.
sections = {}
for key, obj in objects.items():
    sections.setdefault(obj["isa"], []).append((key, obj))

out = ["// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {", "\t};", "\tobjectVersion = 77;", "\tobjects = {", ""]
for isa in sorted(sections):
    out.append(f"/* Begin {isa} section */")
    for key, obj in sorted(sections[isa]):
        fields = {"isa": obj["isa"], **{k: v for k, v in sorted(obj.items()) if k != "isa"}}
        out.append(f"\t\t{key} = {fmt(fields, 2)};")
    out.append(f"/* End {isa} section */")
    out.append("")
out += ["\t};", f"\trootObject = {project_id};", "}", ""]

PROJECT.mkdir(exist_ok=True)
(PROJECT / "project.pbxproj").write_text("\n".join(out))

ref = lambda tid, product, name: (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{tid}" '
                                  f'BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:DriveLab.xcodeproj"/>')
app_ref_xml = ref(app_target, "DriveLab.app", "DriveLab")
scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
            {app_ref_xml}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
      <Testables/>
   </TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         {app_ref_xml}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">
         {app_ref_xml}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration="Debug"/>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''
schemes = PROJECT / "xcshareddata" / "xcschemes"
schemes.mkdir(parents=True, exist_ok=True)
(schemes / "DriveLab.xcscheme").write_text(scheme)
print(f"OK: {PROJECT.relative_to(ROOT)} ({len(objects)} objetos)")
