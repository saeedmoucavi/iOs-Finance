#!/usr/bin/env python3
"""Deterministic, zero-dependency Xcode project generator for FinanceiOS.

Discovers all Swift source files under FinanceiOS/ and FinanceiOSTests/ plus
app resources (Assets.xcassets, Fonts/*.ttf, Info.plist, PrivacyInfo.xcprivacy)
and generates:
  - FinanceiOS.xcodeproj/project.pbxproj
  - FinanceiOS.xcodeproj/project.xcworkspace/contents.xcworkspacedata
  - FinanceiOS.xcodeproj/xcshareddata/xcschemes/FinanceiOS.xcscheme

Usage:
    python scripts/generate_xcodeproj.py
"""

from __future__ import annotations

import hashlib
import os
import re
import sys
from pathlib import Path
from typing import Dict, List, Optional, Set, Tuple
from xml.sax.saxutils import escape as xml_escape


ROOT = Path(__file__).resolve().parent.parent
APP_DIR = ROOT / "FinanceiOS"
TESTS_DIR = ROOT / "FinanceiOSTests"
XCODEPROJ_DIR = ROOT / "FinanceiOS.xcodeproj"

APP_NAME = "FinanceiOS"
TESTS_NAME = "FinanceiOSTests"
BUNDLE_ID = "com.financeweb.ios"
TESTS_BUNDLE_ID = "com.financeweb.ios.tests"
DEPLOYMENT_TARGET = "16.0"
SWIFT_VERSION = "5.9"

IGNORED_NAMES = {".DS_Store", ".gitkeep", "Thumbs.db"}

# File types treated as atomic bundle/folder entries (do not recurse inside)
BUNDLE_EXTENSIONS = {".xcassets", ".lproj", ".bundle", ".framework"}

# Known Xcode lastKnownFileType values
FILE_TYPES = {
    ".swift": "sourcecode.swift",
    ".xcassets": "folder.assetcatalog",
    ".plist": "text.plist.xml",
    ".xcprivacy": "text.xml",
    ".strings": "text.plist.strings",
    ".xcstrings": "text.json.xcstrings",
    ".json": "text.json",
    ".ttf": "file",
    ".otf": "file",
    ".png": "image.png",
    ".jpg": "image.jpeg",
    ".jpeg": "image.jpeg",
    ".pdf": "image.pdf",
    ".html": "text.html",
    ".css": "text.css",
    ".js": "sourcecode.javascript",
    ".md": "net.daringfireball.markdown",
    ".tbd": "sourcecode.text-based-dylib-definition",
}


class IDRegistry:
    """Generates collision-free deterministic 24-hex-char uppercase PBX IDs."""

    def __init__(self) -> None:
        self._by_key: Dict[str, str] = {}
        self._used: Set[str] = set()

    def get(self, key: str) -> str:
        if key in self._by_key:
            return self._by_key[key]
        salt = 0
        while True:
            raw = key if salt == 0 else f"{key}#{salt}"
            candidate = hashlib.sha1(raw.encode("utf-8")).hexdigest()[:24].upper()
            if candidate not in self._used:
                self._by_key[key] = candidate
                self._used.add(candidate)
                return candidate
            salt += 1


def pbx_quote(value: str) -> str:
    """Format a scalar string for OpenStep ASCII pbxproj syntax."""
    if value and re.fullmatch(r"[A-Za-z0-9_./]+", value):
        return value
    escaped = (
        value.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\t", "\\t")
    )
    return f'"{escaped}"'


def pbx_value(val, indent: int = 0) -> str:
    """Serialize a Python value (str, list, dict) to pbxproj syntax."""
    pad = "\t" * indent
    if isinstance(val, str):
        return pbx_quote(val)
    if isinstance(val, bool):
        return "YES" if val else "NO"
    if isinstance(val, int):
        return str(val)
    if isinstance(val, list):
        lines = ["("]
        for item in val:
            lines.append(f"{pad}\t{pbx_value(item, indent + 1)},")
        lines.append(f"{pad})")
        return "\n".join(lines)
    if isinstance(val, dict):
        lines = ["{"]
        for k, v in val.items():
            lines.append(f"{pad}\t{pbx_quote(str(k))} = {pbx_value(v, indent + 1)};")
        lines.append(f"{pad}}}")
        return "\n".join(lines)
    raise TypeError(f"Unsupported pbxproj value type: {type(val)}")


def file_type_for(path: Path) -> str:
    return FILE_TYPES.get(path.suffix.lower(), "file")


class GroupNode:
    """Represents a directory node in the PBXGroup hierarchy."""

    def __init__(self, rel_posix: str, name: str, path: Optional[str] = None) -> None:
        self.rel_posix = rel_posix
        self.name = name
        self.path = path
        self.subdirs: Dict[str, "GroupNode"] = {}
        self.files: List[Tuple[str, Path]] = []  # (rel_posix, full_path)


def scan_tree(base_dir: Path, root_rel: str) -> GroupNode:
    """Recursively scan a source root into a deterministic GroupNode tree."""
    root_node = GroupNode(rel_posix=root_rel, name=base_dir.name, path=base_dir.name)
    if not base_dir.exists():
        return root_node

    def walk(dir_path: Path, node: GroupNode) -> None:
        entries = sorted(
            dir_path.iterdir(),
            key=lambda p: (not (p.is_dir() and p.suffix.lower() not in BUNDLE_EXTENSIONS), p.name.lower()),
        )
        for entry in entries:
            if entry.name in IGNORED_NAMES or entry.name.startswith("."):
                continue
            rel = entry.relative_to(ROOT).as_posix()
            if entry.is_dir() and entry.suffix.lower() not in BUNDLE_EXTENSIONS:
                child = GroupNode(rel_posix=rel, name=entry.name, path=entry.name)
                walk(entry, child)
                # Keep non-empty directories (or direct top-level scaffold folders)
                if child.files or child.subdirs:
                    node.subdirs[entry.name] = child
            else:
                node.files.append((rel, entry))

    walk(base_dir, root_node)
    return root_node


def is_info_plist(rel_posix: str) -> bool:
    return rel_posix == "FinanceiOS/Resources/Info.plist"


def is_app_source(rel_posix: str, path: Path) -> bool:
    return path.suffix.lower() == ".swift"


def is_app_resource(rel_posix: str, path: Path) -> bool:
    if is_info_plist(rel_posix):
        return False
    ext = path.suffix.lower()
    if ext == ".swift":
        return False
    return ext in {
        ".xcassets",
        ".ttf",
        ".otf",
        ".xcprivacy",
        ".strings",
        ".xcstrings",
        ".json",
        ".png",
        ".jpg",
        ".jpeg",
        ".pdf",
        ".html",
    }


def generate_pbxproj() -> Tuple[str, str, str, Dict[str, int]]:
    """Build complete project.pbxproj content and return (content, app_id, tests_id, stats)."""
    ids = IDRegistry()

    app_tree = scan_tree(APP_DIR, APP_NAME)
    tests_tree = scan_tree(TESTS_DIR, TESTS_NAME)

    # Core singleton IDs
    project_id = ids.get("project:FinanceiOS")
    main_group_id = ids.get("group:ROOT")
    products_group_id = ids.get("group:Products")
    frameworks_group_id = ids.get("group:Frameworks")

    app_product_ref_id = ids.get("fileref:product:FinanceiOS.app")
    tests_product_ref_id = ids.get("fileref:product:FinanceiOSTests.xctest")
    sqlite_ref_id = ids.get("fileref:sdk:libsqlite3.tbd")
    sqlite_buildfile_id = ids.get("buildfile:app:frameworks:libsqlite3.tbd")
    tests_sqlite_buildfile_id = ids.get("buildfile:tests:frameworks:libsqlite3.tbd")

    app_target_id = ids.get("target:FinanceiOS")
    tests_target_id = ids.get("target:FinanceiOSTests")

    app_sources_phase_id = ids.get("phase:app:sources")
    app_frameworks_phase_id = ids.get("phase:app:frameworks")
    app_resources_phase_id = ids.get("phase:app:resources")

    tests_sources_phase_id = ids.get("phase:tests:sources")
    tests_frameworks_phase_id = ids.get("phase:tests:frameworks")
    tests_resources_phase_id = ids.get("phase:tests:resources")

    proxy_id = ids.get("proxy:tests->app")
    dep_id = ids.get("dep:tests->app")

    # Build configuration IDs
    proj_cfg_list_id = ids.get("cfglist:project")
    app_cfg_list_id = ids.get("cfglist:app")
    tests_cfg_list_id = ids.get("cfglist:tests")

    proj_cfg_ids = {c: ids.get(f"cfg:project:{c}") for c in ("Debug", "Release", "Unsigned")}
    app_cfg_ids = {c: ids.get(f"cfg:app:{c}") for c in ("Debug", "Release", "Unsigned")}
    tests_cfg_ids = {c: ids.get(f"cfg:tests:{c}") for c in ("Debug", "Release", "Unsigned")}

    # Collected entries
    build_files: List[Tuple[str, str, str, str]] = []  # (bf_id, fileref_id, display_name, phase_comment)
    file_refs: List[Tuple[str, str, str, str, Optional[str]]] = []  # (ref_id, name, path, ftype, sourceTree)
    groups: List[Tuple[str, Optional[str], Optional[str], List[Tuple[str, str]]]] = []

    app_source_bf_ids: List[Tuple[str, str]] = []
    app_resource_bf_ids: List[Tuple[str, str]] = []
    tests_source_bf_ids: List[Tuple[str, str]] = []

    # Framework build files (app + unit tests)
    build_files.append((sqlite_buildfile_id, sqlite_ref_id, "libsqlite3.tbd", "Frameworks"))
    build_files.append((tests_sqlite_buildfile_id, sqlite_ref_id, "libsqlite3.tbd", "Frameworks"))

    def register_tree(node: GroupNode, is_tests: bool) -> str:
        gid = ids.get(f"group:{node.rel_posix}")
        children: List[Tuple[str, str]] = []

        for sub_name in sorted(node.subdirs.keys(), key=str.lower):
            sub_node = node.subdirs[sub_name]
            sub_gid = register_tree(sub_node, is_tests)
            children.append((sub_gid, sub_node.name))

        for rel_posix, full_path in sorted(node.files, key=lambda x: x[1].name.lower()):
            ref_id = ids.get(f"fileref:{rel_posix}")
            ftype = file_type_for(full_path)
            file_refs.append((ref_id, full_path.name, full_path.name, ftype, "<group>"))
            children.append((ref_id, full_path.name))

            if is_tests:
                if full_path.suffix.lower() == ".swift":
                    bf_id = ids.get(f"buildfile:tests:sources:{rel_posix}")
                    build_files.append((bf_id, ref_id, full_path.name, "Sources"))
                    tests_source_bf_ids.append((bf_id, full_path.name))
            else:
                if is_app_source(rel_posix, full_path):
                    bf_id = ids.get(f"buildfile:app:sources:{rel_posix}")
                    build_files.append((bf_id, ref_id, full_path.name, "Sources"))
                    app_source_bf_ids.append((bf_id, full_path.name))
                elif is_app_resource(rel_posix, full_path):
                    bf_id = ids.get(f"buildfile:app:resources:{rel_posix}")
                    build_files.append((bf_id, ref_id, full_path.name, "Resources"))
                    app_resource_bf_ids.append((bf_id, full_path.name))

        groups.append((gid, node.name, node.path, children))
        return gid

    app_group_id = register_tree(app_tree, is_tests=False)
    tests_group_id = register_tree(tests_tree, is_tests=True)

    # Top-level synthetic groups
    groups.append((
        frameworks_group_id,
        "Frameworks",
        None,
        [(sqlite_ref_id, "libsqlite3.tbd")],
    ))
    groups.append((
        products_group_id,
        "Products",
        None,
        [
            (app_product_ref_id, f"{APP_NAME}.app"),
            (tests_product_ref_id, f"{TESTS_NAME}.xctest"),
        ],
    ))
    groups.append((
        main_group_id,
        None,
        None,
        [
            (app_group_id, APP_NAME),
            (tests_group_id, TESTS_NAME),
            (frameworks_group_id, "Frameworks"),
            (products_group_id, "Products"),
        ],
    ))

    # Build settings
    project_common_settings = {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ANALYZER_NONNULL": "YES",
        "CLANG_ANALYZER_NUMBER_OBJECT_CONVERSION": "YES_AGGRESSIVE",
        "CLANG_CXX_LANGUAGE_STANDARD": "gnu++20",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "CLANG_ENABLE_OBJC_WEAK": "YES",
        "CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING": "YES",
        "CLANG_WARN_BOOL_CONVERSION": "YES",
        "CLANG_WARN_COMMA": "YES",
        "CLANG_WARN_CONSTANT_CONVERSION": "YES",
        "CLANG_WARN_DEPRECATED_OBJC_IMPLEMENTATIONS": "YES",
        "CLANG_WARN_DIRECT_OBJC_ISA_USAGE": "YES_ERROR",
        "CLANG_WARN_EMPTY_BODY": "YES",
        "CLANG_WARN_ENUM_CONVERSION": "YES",
        "CLANG_WARN_INFINITE_RECURSION": "YES",
        "CLANG_WARN_INT_CONVERSION": "YES",
        "CLANG_WARN_NON_LITERAL_NULL_CONVERSION": "YES",
        "CLANG_WARN_OBJC_IMPLICIT_RETAIN_SELF": "YES",
        "CLANG_WARN_OBJC_LITERAL_CONVERSION": "YES",
        "CLANG_WARN_OBJC_ROOT_CLASS": "YES_ERROR",
        "CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER": "YES",
        "CLANG_WARN_RANGE_LOOP_ANALYSIS": "YES",
        "CLANG_WARN_STRICT_PROTOTYPES": "YES",
        "CLANG_WARN_SUSPICIOUS_MOVE": "YES",
        "CLANG_WARN_UNGUARDED_AVAILABILITY": "YES_AGGRESSIVE",
        "CLANG_WARN_UNREACHABLE_CODE": "YES",
        "CLANG_WARN__DUPLICATE_METHOD_MATCH": "YES",
        "COPY_PHASE_STRIP": "NO",
        "CURRENT_PROJECT_VERSION": "1",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu17",
        "GCC_NO_COMMON_BLOCKS": "YES",
        "GCC_WARN_64_TO_32_BIT_CONVERSION": "YES",
        "GCC_WARN_ABOUT_RETURN_TYPE": "YES_ERROR",
        "GCC_WARN_UNDECLARED_SELECTOR": "YES",
        "GCC_WARN_UNINITIALIZED_AUTOS": "YES_AGGRESSIVE",
        "GCC_WARN_UNUSED_FUNCTION": "YES",
        "GCC_WARN_UNUSED_VARIABLE": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT_TARGET,
        "MARKETING_VERSION": "1.0.0",
        "MTL_FAST_MATH": "YES",
        "SDKROOT": "iphoneos",
        "SWIFT_EMIT_LOC_STRINGS": "NO",
        "SWIFT_VERSION": SWIFT_VERSION,
        "TARGETED_DEVICE_FAMILY": "1",
    }

    proj_configs = {
        "Debug": {
            **project_common_settings,
            "CODE_SIGN_STYLE": "Automatic",
            "DEBUG_INFORMATION_FORMAT": "dwarf",
            "ENABLE_TESTABILITY": "YES",
            "GCC_DYNAMIC_NO_PIC": "NO",
            "GCC_OPTIMIZATION_LEVEL": "0",
            "GCC_PREPROCESSOR_DEFINITIONS": ["DEBUG=1", "$(inherited)"],
            "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
            "ONLY_ACTIVE_ARCH": "YES",
            "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)",
            "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
        },
        "Release": {
            **project_common_settings,
            "CODE_SIGN_STYLE": "Automatic",
            "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
            "ENABLE_NS_ASSERTIONS": "NO",
            "MTL_ENABLE_DEBUG_INFO": "NO",
            "SWIFT_COMPILATION_MODE": "wholemodule",
            "SWIFT_OPTIMIZATION_LEVEL": "-O",
            "VALIDATE_PRODUCT": "YES",
        },
        "Unsigned": {
            **project_common_settings,
            "CODE_SIGNING_ALLOWED": "NO",
            "CODE_SIGNING_REQUIRED": "NO",
            "CODE_SIGN_IDENTITY": "",
            "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
            "ENABLE_NS_ASSERTIONS": "NO",
            "MTL_ENABLE_DEBUG_INFO": "NO",
            "SWIFT_COMPILATION_MODE": "wholemodule",
            "SWIFT_OPTIMIZATION_LEVEL": "-O",
            "VALIDATE_PRODUCT": "YES",
        },
    }

    app_common_settings = {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "ENABLE_PREVIEWS": "YES",
        "GENERATE_INFOPLIST_FILE": "NO",
        "INFOPLIST_FILE": "FinanceiOS/Resources/Info.plist",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
        "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE_ID,
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SUPPORTS_MACCATALYST": "NO",
        "SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD": "YES",
        "SWIFT_VERSION": SWIFT_VERSION,
        "TARGETED_DEVICE_FAMILY": "1",
    }

    app_configs = {
        "Debug": {**app_common_settings, "CODE_SIGN_STYLE": "Automatic"},
        "Release": {**app_common_settings, "CODE_SIGN_STYLE": "Automatic"},
        "Unsigned": {
            **app_common_settings,
            "CODE_SIGNING_ALLOWED": "NO",
            "CODE_SIGNING_REQUIRED": "NO",
            "CODE_SIGN_IDENTITY": "",
        },
    }

    tests_common_settings = {
        "BUNDLE_LOADER": "$(TEST_HOST)",
        "GENERATE_INFOPLIST_FILE": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT_TARGET,
        "LD_RUNPATH_SEARCH_PATHS": [
            "$(inherited)",
            "@executable_path/Frameworks",
            "@loader_path/Frameworks",
        ],
        "PRODUCT_BUNDLE_IDENTIFIER": TESTS_BUNDLE_ID,
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SWIFT_VERSION": SWIFT_VERSION,
        "TARGETED_DEVICE_FAMILY": "1",
        "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/FinanceiOS.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/FinanceiOS",
    }

    tests_configs = {
        "Debug": {**tests_common_settings, "CODE_SIGN_STYLE": "Automatic"},
        "Release": {**tests_common_settings, "CODE_SIGN_STYLE": "Automatic"},
        "Unsigned": {
            **tests_common_settings,
            "CODE_SIGNING_ALLOWED": "NO",
            "CODE_SIGNING_REQUIRED": "NO",
            "CODE_SIGN_IDENTITY": "",
        },
    }

    # Assemble ASCII pbxproj
    out: List[str] = [
        "// !$*UTF8*$!",
        "{",
        "\tarchiveVersion = 1;",
        "\tclasses = {",
        "\t};",
        "\tobjectVersion = 56;",
        "\tobjects = {",
        "",
        "/* Begin PBXBuildFile section */",
    ]

    for bf_id, ref_id, name, phase in sorted(build_files, key=lambda x: x[0]):
        out.append(
            f"\t\t{bf_id} /* {name} in {phase} */ = "
            f"{{isa = PBXBuildFile; fileRef = {ref_id} /* {name} */; }};"
        )
    out.extend(["/* End PBXBuildFile section */", "", "/* Begin PBXContainerItemProxy section */"])

    out.extend([
        f"\t\t{proxy_id} /* PBXContainerItemProxy */ = {{",
        "\t\t\tisa = PBXContainerItemProxy;",
        f"\t\t\tcontainerPortal = {project_id} /* Project object */;",
        "\t\t\tproxyType = 1;",
        f"\t\t\tremoteGlobalIDString = {app_target_id};",
        f"\t\t\tremoteInfo = {pbx_quote(APP_NAME)};",
        "\t\t};",
        "/* End PBXContainerItemProxy section */",
        "",
        "/* Begin PBXFileReference section */",
    ])

    # Product + SDK references
    out.append(
        f"\t\t{app_product_ref_id} /* {APP_NAME}.app */ = "
        f"{{isa = PBXFileReference; explicitFileType = wrapper.application; "
        f"includeInIndex = 0; path = {pbx_quote(APP_NAME + '.app')}; "
        f"sourceTree = BUILT_PRODUCTS_DIR; }};"
    )
    out.append(
        f"\t\t{tests_product_ref_id} /* {TESTS_NAME}.xctest */ = "
        f"{{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; "
        f"includeInIndex = 0; path = {pbx_quote(TESTS_NAME + '.xctest')}; "
        f"sourceTree = BUILT_PRODUCTS_DIR; }};"
    )
    out.append(
        f"\t\t{sqlite_ref_id} /* libsqlite3.tbd */ = "
        f"{{isa = PBXFileReference; lastKnownFileType = {pbx_quote('sourcecode.text-based-dylib-definition')}; "
        f"name = libsqlite3.tbd; path = usr/lib/libsqlite3.tbd; sourceTree = SDKROOT; }};"
    )

    for ref_id, name, path, ftype, source_tree in sorted(file_refs, key=lambda x: x[0]):
        out.append(
            f"\t\t{ref_id} /* {name} */ = "
            f"{{isa = PBXFileReference; lastKnownFileType = {pbx_quote(ftype)}; "
            f"path = {pbx_quote(path)}; sourceTree = {pbx_quote(source_tree or '<group>')}; }};"
        )

    out.extend(["/* End PBXFileReference section */", "", "/* Begin PBXFrameworksBuildPhase section */"])
    out.extend([
        f"\t\t{app_frameworks_phase_id} /* Frameworks */ = {{",
        "\t\t\tisa = PBXFrameworksBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        "\t\t\tfiles = (",
        f"\t\t\t\t{sqlite_buildfile_id} /* libsqlite3.tbd in Frameworks */,",
        "\t\t\t);",
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
        f"\t\t{tests_frameworks_phase_id} /* Frameworks */ = {{",
        "\t\t\tisa = PBXFrameworksBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        "\t\t\tfiles = (",
        f"\t\t\t\t{tests_sqlite_buildfile_id} /* libsqlite3.tbd in Frameworks */,",
        "\t\t\t);",
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
        "/* End PBXFrameworksBuildPhase section */",
        "",
        "/* Begin PBXGroup section */",
    ])

    for gid, name, path, children in sorted(groups, key=lambda x: x[0]):
        comment = f" /* {name} */" if name else ""
        out.append(f"\t\t{gid}{comment} = {{")
        out.append("\t\t\tisa = PBXGroup;")
        out.append("\t\t\tchildren = (")
        for cid, cname in children:
            out.append(f"\t\t\t\t{cid} /* {cname} */,")
        out.append("\t\t\t);")
        if path:
            out.append(f"\t\t\tpath = {pbx_quote(path)};")
        elif name:
            out.append(f"\t\t\tname = {pbx_quote(name)};")
        out.append('\t\t\tsourceTree = "<group>";')
        out.append("\t\t};")

    out.extend(["/* End PBXGroup section */", "", "/* Begin PBXNativeTarget section */"])

    out.extend([
        f"\t\t{app_target_id} /* {APP_NAME} */ = {{",
        "\t\t\tisa = PBXNativeTarget;",
        f"\t\t\tbuildConfigurationList = {app_cfg_list_id} /* Build configuration list for PBXNativeTarget \"{APP_NAME}\" */;",
        "\t\t\tbuildPhases = (",
        f"\t\t\t\t{app_sources_phase_id} /* Sources */,",
        f"\t\t\t\t{app_frameworks_phase_id} /* Frameworks */,",
        f"\t\t\t\t{app_resources_phase_id} /* Resources */,",
        "\t\t\t);",
        "\t\t\tbuildRules = (",
        "\t\t\t);",
        "\t\t\tdependencies = (",
        "\t\t\t);",
        f"\t\t\tname = {pbx_quote(APP_NAME)};",
        f"\t\t\tproductName = {pbx_quote(APP_NAME)};",
        f"\t\t\tproductReference = {app_product_ref_id} /* {APP_NAME}.app */;",
        '\t\t\tproductType = "com.apple.product-type.application";',
        "\t\t};",
        f"\t\t{tests_target_id} /* {TESTS_NAME} */ = {{",
        "\t\t\tisa = PBXNativeTarget;",
        f"\t\t\tbuildConfigurationList = {tests_cfg_list_id} /* Build configuration list for PBXNativeTarget \"{TESTS_NAME}\" */;",
        "\t\t\tbuildPhases = (",
        f"\t\t\t\t{tests_sources_phase_id} /* Sources */,",
        f"\t\t\t\t{tests_frameworks_phase_id} /* Frameworks */,",
        f"\t\t\t\t{tests_resources_phase_id} /* Resources */,",
        "\t\t\t);",
        "\t\t\tbuildRules = (",
        "\t\t\t);",
        "\t\t\tdependencies = (",
        f"\t\t\t\t{dep_id} /* PBXTargetDependency */,",
        "\t\t\t);",
        f"\t\t\tname = {pbx_quote(TESTS_NAME)};",
        f"\t\t\tproductName = {pbx_quote(TESTS_NAME)};",
        f"\t\t\tproductReference = {tests_product_ref_id} /* {TESTS_NAME}.xctest */;",
        '\t\t\tproductType = "com.apple.product-type.bundle.unit-test";',
        "\t\t};",
        "/* End PBXNativeTarget section */",
        "",
        "/* Begin PBXProject section */",
        f"\t\t{project_id} /* Project object */ = {{",
        "\t\t\tisa = PBXProject;",
        "\t\t\tattributes = {",
        "\t\t\t\tBuildIndependentTargetsInParallel = 1;",
        "\t\t\t\tLastSwiftUpdateCheck = 1500;",
        "\t\t\t\tLastUpgradeCheck = 1500;",
        "\t\t\t\tTargetAttributes = {",
        f"\t\t\t\t\t{app_target_id} = {{",
        "\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;",
        "\t\t\t\t\t};",
        f"\t\t\t\t\t{tests_target_id} = {{",
        "\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;",
        f"\t\t\t\t\t\tTestTargetID = {app_target_id};",
        "\t\t\t\t\t};",
        "\t\t\t\t};",
        "\t\t\t};",
        f"\t\t\tbuildConfigurationList = {proj_cfg_list_id} /* Build configuration list for PBXProject \"{APP_NAME}\" */;",
        '\t\t\tcompatibilityVersion = "Xcode 14.0";',
        "\t\t\tdevelopmentRegion = fa;",
        "\t\t\thasScannedForEncodings = 0;",
        "\t\t\tknownRegions = (",
        "\t\t\t\tfa,",
        "\t\t\t\ten,",
        "\t\t\t\tBase,",
        "\t\t\t);",
        f"\t\t\tmainGroup = {main_group_id};",
        f"\t\t\tproductRefGroup = {products_group_id} /* Products */;",
        '\t\t\tprojectDirPath = "";',
        '\t\t\tprojectRoot = "";',
        "\t\t\ttargets = (",
        f"\t\t\t\t{app_target_id} /* {APP_NAME} */,",
        f"\t\t\t\t{tests_target_id} /* {TESTS_NAME} */,",
        "\t\t\t);",
        "\t\t};",
        "/* End PBXProject section */",
        "",
        "/* Begin PBXResourcesBuildPhase section */",
        f"\t\t{app_resources_phase_id} /* Resources */ = {{",
        "\t\t\tisa = PBXResourcesBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        "\t\t\tfiles = (",
    ])

    for bf_id, name in app_resource_bf_ids:
        out.append(f"\t\t\t\t{bf_id} /* {name} in Resources */,")

    out.extend([
        "\t\t\t);",
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
        f"\t\t{tests_resources_phase_id} /* Resources */ = {{",
        "\t\t\tisa = PBXResourcesBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        "\t\t\tfiles = (",
        "\t\t\t);",
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
        "/* End PBXResourcesBuildPhase section */",
        "",
        "/* Begin PBXSourcesBuildPhase section */",
        f"\t\t{app_sources_phase_id} /* Sources */ = {{",
        "\t\t\tisa = PBXSourcesBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        "\t\t\tfiles = (",
    ])

    for bf_id, name in app_source_bf_ids:
        out.append(f"\t\t\t\t{bf_id} /* {name} in Sources */,")

    out.extend([
        "\t\t\t);",
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
        f"\t\t{tests_sources_phase_id} /* Sources */ = {{",
        "\t\t\tisa = PBXSourcesBuildPhase;",
        "\t\t\tbuildActionMask = 2147483647;",
        "\t\t\tfiles = (",
    ])

    for bf_id, name in tests_source_bf_ids:
        out.append(f"\t\t\t\t{bf_id} /* {name} in Sources */,")

    out.extend([
        "\t\t\t);",
        "\t\t\trunOnlyForDeploymentPostprocessing = 0;",
        "\t\t};",
        "/* End PBXSourcesBuildPhase section */",
        "",
        "/* Begin PBXTargetDependency section */",
        f"\t\t{dep_id} /* PBXTargetDependency */ = {{",
        "\t\t\tisa = PBXTargetDependency;",
        f"\t\t\ttarget = {app_target_id} /* {APP_NAME} */;",
        f"\t\t\ttargetProxy = {proxy_id} /* PBXContainerItemProxy */;",
        "\t\t};",
        "/* End PBXTargetDependency section */",
        "",
        "/* Begin XCBuildConfiguration section */",
    ])

    def emit_configs(cfg_ids: Dict[str, str], cfg_map: Dict[str, Dict]) -> None:
        for cfg_name in ("Debug", "Release", "Unsigned"):
            cid = cfg_ids[cfg_name]
            settings = cfg_map[cfg_name]
            out.append(f"\t\t{cid} /* {cfg_name} */ = {{")
            out.append("\t\t\tisa = XCBuildConfiguration;")
            out.append("\t\t\tbuildSettings = {")
            for k in sorted(settings.keys()):
                out.append(f"\t\t\t\t{pbx_quote(k)} = {pbx_value(settings[k], indent=4)};")
            out.append("\t\t\t};")
            out.append(f"\t\t\tname = {pbx_quote(cfg_name)};")
            out.append("\t\t};")

    emit_configs(proj_cfg_ids, proj_configs)
    emit_configs(app_cfg_ids, app_configs)
    emit_configs(tests_cfg_ids, tests_configs)

    out.extend(["/* End XCBuildConfiguration section */", "", "/* Begin XCConfigurationList section */"])

    def emit_cfg_list(list_id: str, label: str, cfg_ids: Dict[str, str]) -> None:
        out.extend([
            f"\t\t{list_id} /* {label} */ = {{",
            "\t\t\tisa = XCConfigurationList;",
            "\t\t\tbuildConfigurations = (",
            f"\t\t\t\t{cfg_ids['Debug']} /* Debug */,",
            f"\t\t\t\t{cfg_ids['Release']} /* Release */,",
            f"\t\t\t\t{cfg_ids['Unsigned']} /* Unsigned */,",
            "\t\t\t);",
            "\t\t\tdefaultConfigurationIsVisible = 0;",
            "\t\t\tdefaultConfigurationName = Release;",
            "\t\t};",
        ])

    emit_cfg_list(proj_cfg_list_id, f'Build configuration list for PBXProject "{APP_NAME}"', proj_cfg_ids)
    emit_cfg_list(app_cfg_list_id, f'Build configuration list for PBXNativeTarget "{APP_NAME}"', app_cfg_ids)
    emit_cfg_list(tests_cfg_list_id, f'Build configuration list for PBXNativeTarget "{TESTS_NAME}"', tests_cfg_ids)

    out.extend([
        "/* End XCConfigurationList section */",
        "\t};",
        f"\trootObject = {project_id} /* Project object */;",
        "}",
        "",
    ])

    stats = {
        "app_sources": len(app_source_bf_ids),
        "app_resources": len(app_resource_bf_ids),
        "test_sources": len(tests_source_bf_ids),
        "total_file_refs": len(file_refs) + 3,
    }
    return "\n".join(out), app_target_id, tests_target_id, stats


def generate_scheme(app_target_id: str, tests_target_id: str) -> str:
    app_id = xml_escape(app_target_id)
    tests_id = xml_escape(tests_target_id)
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1500"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{app_id}"
               BuildableName = "{APP_NAME}.app"
               BlueprintName = "{APP_NAME}"
               ReferencedContainer = "container:{APP_NAME}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "NO"
            buildForProfiling = "NO"
            buildForArchiving = "NO"
            buildForAnalyzing = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{tests_id}"
               BuildableName = "{TESTS_NAME}.xctest"
               BlueprintName = "{TESTS_NAME}"
               ReferencedContainer = "container:{APP_NAME}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
      <Testables>
         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{tests_id}"
               BuildableName = "{TESTS_NAME}.xctest"
               BlueprintName = "{TESTS_NAME}"
               ReferencedContainer = "container:{APP_NAME}.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_id}"
            BuildableName = "{APP_NAME}.app"
            BlueprintName = "{APP_NAME}"
            ReferencedContainer = "container:{APP_NAME}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_id}"
            BuildableName = "{APP_NAME}.app"
            BlueprintName = "{APP_NAME}"
            ReferencedContainer = "container:{APP_NAME}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def generate_workspace_data() -> str:
    return """<?xml version="1.0" encoding="UTF-8"?>
<Workspace
   version = "1.0">
   <FileRef
      location = "self:">
   </FileRef>
</Workspace>
"""


def main() -> int:
    pbxproj_content, app_id, tests_id, stats = generate_pbxproj()

    XCODEPROJ_DIR.mkdir(parents=True, exist_ok=True)
    schemes_dir = XCODEPROJ_DIR / "xcshareddata" / "xcschemes"
    schemes_dir.mkdir(parents=True, exist_ok=True)
    ws_dir = XCODEPROJ_DIR / "project.xcworkspace"
    ws_dir.mkdir(parents=True, exist_ok=True)

    pbxproj_path = XCODEPROJ_DIR / "project.pbxproj"
    scheme_path = schemes_dir / f"{APP_NAME}.xcscheme"
    ws_path = ws_dir / "contents.xcworkspacedata"

    pbxproj_path.write_text(pbxproj_content, encoding="utf-8", newline="\n")
    scheme_path.write_text(generate_scheme(app_id, tests_id), encoding="utf-8", newline="\n")
    ws_path.write_text(generate_workspace_data(), encoding="utf-8", newline="\n")

    print(
        f"Generated {pbxproj_path.relative_to(ROOT)} "
        f"(app sources: {stats['app_sources']}, "
        f"app resources: {stats['app_resources']}, "
        f"test sources: {stats['test_sources']}, "
        f"file refs: {stats['total_file_refs']})"
    )
    print(f"Generated {scheme_path.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
