"""Finish and check an exported iOS Xcode project.

Godot replaces display/window/handheld/orientation with the screen orientation
of the machine it runs on, so on a desktop the project setting reads as 0
(landscape) however the project file is set, and that 0 is what the exported
project and its Info.plist carry. The lesson asks for sensor landscape at run
time, but iOS only turns to directions listed in the Info.plist, which for 0
holds one landscape direction for iPhone and the other for iPad. This script
lists both landscape directions for both device families, then checks what the
Xcode project must contain. Run it after every iOS export, wherever it was made.

    python tools/ios_project_fix.py <exported project folder> [--check]

--check reports without writing and exits non-zero if anything is off.
Needs Python 3.8+ (plistlib); no third-party packages.
"""
import argparse
import pathlib
import plistlib
import re
import sys

LANDSCAPE = ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
ORIENTATION_KEYS = ["UISupportedInterfaceOrientations", "UISupportedInterfaceOrientations~ipad"]


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=pathlib.Path, help="the folder Godot exported the Xcode project into")
    parser.add_argument("--check", action="store_true", help="report only; write nothing")
    args = parser.parse_args()
    root = args.folder.resolve()
    projects = sorted(root.glob("*.xcodeproj"))
    plists = sorted(root.glob("*/*-Info.plist"))
    if len(projects) != 1 or len(plists) != 1:
        sys.exit(f"expected one .xcodeproj and one Info.plist under {root}; found {len(projects)} and {len(plists)}")
    project, plist_path = projects[0], plists[0]
    name = project.name[: -len(".xcodeproj")]
    pbxproj = (project / "project.pbxproj").read_text(encoding="utf-8", errors="replace")
    settings_file = next((p / "project" / "project.godot" for p in [root, *root.parents]
                          if (p / "project" / "project.godot").is_file()), None)

    with plist_path.open("rb") as f:
        plist = plistlib.load(f)
    report = []
    changed = False
    for key in ORIENTATION_KEYS:
        before = plist.get(key)
        if before != LANDSCAPE and not args.check:
            plist[key] = LANDSCAPE
            changed = True
        after = LANDSCAPE if not args.check else before
        report.append((after == LANDSCAPE, f"{key} = {after}" + ("" if before == LANDSCAPE else f"  (was {before})")))
    if changed:
        with plist_path.open("wb") as f:
            plistlib.dump(plist, f, sort_keys=True)
        print(f"wrote {plist_path}")

    def has(pattern: str) -> bool:
        return re.search(pattern, pbxproj) is not None

    report.append((plist.get("UIRequiresFullScreen") is True, "Info.plist UIRequiresFullScreen = True"))
    report.append((has(r'TARGETED_DEVICE_FAMILY = "1,2";'), 'pbxproj TARGETED_DEVICE_FAMILY = "1,2"  (iPhone and iPad)'))
    report.append((has(r"DEVELOPMENT_TEAM = \S+?;"), "pbxproj DEVELOPMENT_TEAM set"))
    report.append((has(r'PRODUCT_NAME = "' + re.escape(name) + '";'), f"pbxproj PRODUCT_NAME = {name}"))
    report.append((has(r'CODE_SIGN_STYLE = "?(Automatic|Manual)"?;'), "pbxproj CODE_SIGN_STYLE set"))
    bundle = re.search(r"PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);", pbxproj)
    bundle_id = bundle.group(1).strip('"') if bundle else ""
    report.append((bool(re.fullmatch(r"[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+", bundle_id)), f"bundle identifier {bundle_id}"))
    if settings_file:
        version = re.search(r'^config/version="([^"]+)"$', settings_file.read_text(encoding="utf-8", errors="replace"), re.M)
        version = version.group(1) if version else ""
        report.append((bool(version) and has(r"MARKETING_VERSION = " + re.escape(version) + ";"),
                       f"pbxproj MARKETING_VERSION = {version}  (project.godot config/version)"))
    pck = root / f"{name}.pck"
    payload = pck.read_bytes() if pck.exists() else b""
    for member in (b"joinery.json", b"OFL-serif.txt", b"joint_study.gdc", b"handdesk.gdc"):
        report.append((member in payload, f"{pck.name} carries {member.decode()}"))
    engine = root / f"{name}.xcframework" / "ios-arm64"
    report.append((engine.is_dir() and any(engine.iterdir()), f"device slice {name}.xcframework/ios-arm64"))
    ok = True
    for passed, line in report:
        ok &= passed
        print(("ok      " if passed else "MISSING ") + line)
    print("IOS_PROJECT", "OK" if ok else "FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
