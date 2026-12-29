"""Finish and check an exported iOS Xcode project, or audit a packaged .ipa.

Godot replaces display/window/handheld/orientation with the screen orientation
of the machine it runs on, so on a desktop the project setting reads as 0
(landscape) however the project file is set, and that 0 is what the exported
project and its Info.plist carry. The lesson asks for sensor landscape at run
time, but iOS only turns to directions listed in the Info.plist, which for 0
holds one landscape direction for iPhone and the other for iPad. This script
lists both landscape directions for both device families, then checks what the
Xcode project must contain. Run it after every iOS export, wherever it was made.

    python3 tools/ios_project_fix.py <exported project folder> [--check]
    python3 tools/ios_project_fix.py --verify-ipa <path-to-ipa>

--check reports without writing and exits non-zero if anything is off.
--verify-ipa inspects a built .ipa archive (structure, Mach-O, plist, PCK, icon).
Needs Python 3.8+ (plistlib, zipfile); no third-party packages.
"""
import argparse
import pathlib
import plistlib
import re
import struct
import subprocess
import sys
import tempfile
import zipfile

LANDSCAPE = ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
ORIENTATION_KEYS = ["UISupportedInterfaceOrientations", "UISupportedInterfaceOrientations~ipad"]
MIN_IOS_VERSION = "15.0"
PCK_MEMBERS = (b"joinery.json", b"OFL-serif.txt", b"joint_study.gdc", b"handdesk.gdc")


def _png_info(data: bytes):
    """Return (width, height, bit_depth, color_type) from PNG IHDR, or None."""
    if len(data) < 26 or data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">IIBB", data[16:26])


def _find_project_version(start: pathlib.Path) -> str:
    settings_file = next(
        (p / "project" / "project.godot" for p in [start, *start.parents]
         if (p / "project" / "project.godot").is_file()),
        None,
    )
    if not settings_file:
        return ""
    text = settings_file.read_text(encoding="utf-8", errors="replace")
    m = re.search(r'^config/version="([^"]+)"$', text, re.M)
    return m.group(1) if m else ""


def _print_report(report, banner: str) -> int:
    ok = True
    for passed, line in report:
        ok &= bool(passed)
        print(("ok      " if passed else "MISSING ") + line)
    print(banner, "OK" if ok else "FAILED")
    return 0 if ok else 1


def check_xcode_project(folder: pathlib.Path, check_only: bool) -> int:
    root = folder.resolve()
    projects = sorted(root.glob("*.xcodeproj"))
    plists = sorted(root.glob("*/*-Info.plist"))
    if len(projects) != 1 or len(plists) != 1:
        sys.exit(f"expected one .xcodeproj and one Info.plist under {root}; found {len(projects)} and {len(plists)}")
    project, plist_path = projects[0], plists[0]
    name = project.name[: -len(".xcodeproj")]
    pbxproj = (project / "project.pbxproj").read_text(encoding="utf-8", errors="replace")
    version = _find_project_version(root)

    with plist_path.open("rb") as f:
        plist = plistlib.load(f)
    report = []
    changed = False
    for key in ORIENTATION_KEYS:
        before = plist.get(key)
        if before != LANDSCAPE and not check_only:
            plist[key] = LANDSCAPE
            changed = True
        after = LANDSCAPE if not check_only else before
        report.append((after == LANDSCAPE, f"{key} = {after}" + ("" if before == LANDSCAPE else f"  (was {before})")))
    empty_usage_keys = sorted(
        k for k, v in plist.items()
        if k.startswith("NS") and k.endswith("UsageDescription") and isinstance(v, str) and v.strip() == ""
    )
    if empty_usage_keys and not check_only:
        for k in empty_usage_keys:
            plist.pop(k, None)
        changed = True
        print(f"removed empty usage descriptions: {empty_usage_keys}")
    if changed:
        with plist_path.open("wb") as f:
            plistlib.dump(plist, f, sort_keys=True)
        print(f"wrote {plist_path}")
    remaining_empty = sorted(
        k for k, v in plist.items()
        if k.startswith("NS") and k.endswith("UsageDescription") and isinstance(v, str) and v.strip() == ""
    )
    report.append((not remaining_empty,
                   f"Info.plist zero empty NS*UsageDescription keys"
                   + ("" if not remaining_empty else f"  (found {remaining_empty})")))

    def has(pattern: str) -> bool:
        return re.search(pattern, pbxproj) is not None

    report.append((plist.get("UIRequiresFullScreen") is True, "Info.plist UIRequiresFullScreen = True"))
    report.append((plist.get("ITSAppUsesNonExemptEncryption") is False,
                   f"Info.plist ITSAppUsesNonExemptEncryption = {plist.get('ITSAppUsesNonExemptEncryption')!r}"))
    report.append((has(r'TARGETED_DEVICE_FAMILY = "1,2";'), 'pbxproj TARGETED_DEVICE_FAMILY = "1,2"  (iPhone and iPad)'))
    report.append((has(r"DEVELOPMENT_TEAM = \S+?;"), "pbxproj DEVELOPMENT_TEAM set"))
    report.append((has(r'PRODUCT_NAME = "' + re.escape(name) + '";'), f"pbxproj PRODUCT_NAME = {name}"))
    report.append((has(r'CODE_SIGN_STYLE = "?(Automatic|Manual)"?;'), "pbxproj CODE_SIGN_STYLE set"))
    report.append((has(r"IPHONEOS_DEPLOYMENT_TARGET = " + re.escape(MIN_IOS_VERSION) + r";"),
                   f"pbxproj IPHONEOS_DEPLOYMENT_TARGET = {MIN_IOS_VERSION}"))
    bundle = re.search(r"PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);", pbxproj)
    bundle_id = bundle.group(1).strip('"') if bundle else ""
    report.append((bool(re.fullmatch(r"[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+", bundle_id)), f"bundle identifier {bundle_id}"))
    if version:
        report.append((has(r"MARKETING_VERSION = " + re.escape(version) + ";"),
                       f"pbxproj MARKETING_VERSION = {version}  (project.godot config/version)"))

    # Check exported 1024x1024 App Store icon is present and opaque RGB.
    icon_candidates = sorted(root.glob("*/Images.xcassets/AppIcon.appiconset/Icon-1024.png"))
    if icon_candidates:
        info = _png_info(icon_candidates[0].read_bytes())
        is_ok = info is not None and info[0] == 1024 and info[1] == 1024 and info[2] == 8 and info[3] == 2
        report.append((is_ok, f"AppIcon Icon-1024.png opaque 1024x1024 RGB ({info})"))
    else:
        report.append((False, "AppIcon.appiconset/Icon-1024.png present and opaque"))

    pck = root / f"{name}.pck"
    payload = pck.read_bytes() if pck.exists() else b""
    for member in PCK_MEMBERS:
        report.append((member in payload, f"{pck.name} carries {member.decode()}"))
    engine = root / f"{name}.xcframework" / "ios-arm64"
    report.append((engine.is_dir() and any(engine.iterdir()), f"device slice {name}.xcframework/ios-arm64"))
    return _print_report(report, "IOS_PROJECT")


def verify_ipa(ipa_path: pathlib.Path) -> int:
    ipa = ipa_path.resolve()
    if not ipa.is_file():
        sys.exit(f"IPA not found: {ipa}")
    version = _find_project_version(ipa.parent)
    report = []

    with zipfile.ZipFile(ipa, "r") as zf:
        bad = zf.testzip()
        report.append((bad is None, f"zip integrity OK ({ipa.name}, {ipa.stat().st_size} bytes)"
                       + ("" if bad is None else f"  (corrupt member: {bad})")))
        names = zf.namelist()
        apps = sorted({m.group(1) for n in names if (m := re.match(r"^(Payload/[^/]+\.app)/", n))})
        report.append((len(apps) == 1, f"single Payload/<Name>.app bundle ({apps})"))
        if len(apps) != 1:
            return _print_report(report, "IOS_IPA")
        app_prefix = apps[0] + "/"
        app_name = pathlib.PurePosixPath(apps[0]).stem

        plist_name = app_prefix + "Info.plist"
        if plist_name not in names:
            report.append((False, f"{plist_name} present"))
            return _print_report(report, "IOS_IPA")
        plist = plistlib.loads(zf.read(plist_name))

        for key in ORIENTATION_KEYS:
            val = plist.get(key)
            report.append((val == LANDSCAPE, f"Info.plist {key} = {val}"))
        report.append((plist.get("UIRequiresFullScreen") is True,
                       f"Info.plist UIRequiresFullScreen = {plist.get('UIRequiresFullScreen')!r}"))
        report.append((plist.get("ITSAppUsesNonExemptEncryption") is False,
                       f"Info.plist ITSAppUsesNonExemptEncryption = {plist.get('ITSAppUsesNonExemptEncryption')!r}"))
        empty_usage = sorted(
            k for k, v in plist.items()
            if k.startswith("NS") and k.endswith("UsageDescription") and isinstance(v, str) and v.strip() == ""
        )
        report.append((not empty_usage,
                       "Info.plist zero empty NS*UsageDescription keys"
                       + ("" if not empty_usage else f"  (found {empty_usage})")))
        min_os = plist.get("MinimumOSVersion")
        report.append((min_os == MIN_IOS_VERSION, f"Info.plist MinimumOSVersion = {min_os!r} (expected {MIN_IOS_VERSION!r})"))
        bundle_id = str(plist.get("CFBundleIdentifier", ""))
        report.append((bool(re.fullmatch(r"[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+", bundle_id)),
                       f"Info.plist CFBundleIdentifier = {bundle_id}"))
        short_ver = str(plist.get("CFBundleShortVersionString", ""))
        if version:
            report.append((short_ver == version,
                           f"Info.plist CFBundleShortVersionString = {short_ver} (project.godot {version})"))
        else:
            report.append((bool(short_ver), f"Info.plist CFBundleShortVersionString = {short_ver}"))
        report.append((bool(plist.get("CFBundleVersion")), f"Info.plist CFBundleVersion = {plist.get('CFBundleVersion')}"))

        has_assets = (app_prefix + "Assets.car") in names or any(
            n.startswith(app_prefix + "AppIcon") and n.endswith(".png") for n in names
        )
        report.append((has_assets, "app icon resources (Assets.car or AppIcon*.png)"))
        report.append(((app_prefix + "PrivacyInfo.xcprivacy") in names, "PrivacyInfo.xcprivacy present"))

        pck_name = app_prefix + f"{app_name}.pck"
        pck_bytes = zf.read(pck_name) if pck_name in names else b""
        for member in PCK_MEMBERS:
            report.append((member in pck_bytes, f"{app_name}.pck carries {member.decode()}"))

        exec_rel = str(plist.get("CFBundleExecutable", ""))
        exec_name = app_prefix + exec_rel
        if exec_rel and exec_name in names:
            if sys.platform == "darwin":
                with tempfile.TemporaryDirectory() as td:
                    bin_path = pathlib.Path(td) / exec_rel
                    bin_path.write_bytes(zf.read(exec_name))
                    lipo = subprocess.run(["lipo", "-info", str(bin_path)], capture_output=True, text=True)
                    lipo_out = (lipo.stdout + lipo.stderr).strip()
                    report.append((lipo.returncode == 0 and "arm64" in lipo_out, f"Mach-O arch: {lipo_out}"))
                    otool = subprocess.run(["otool", "-l", str(bin_path)], capture_output=True, text=True)
                    otool_out = otool.stdout
                    # Extract LC_BUILD_VERSION block
                    m_blk = re.search(r"cmd LC_BUILD_VERSION\s+cmdsize \d+\s+platform (\S+)\s+minos (\S+)", otool_out)
                    if m_blk:
                        plat, minos = m_blk.group(1), m_blk.group(2)
                        plat_ok = plat in ("IOS", "2")
                        report.append((plat_ok, f"Mach-O platform = {plat} (expected IOS/2)"))
                        report.append((minos == MIN_IOS_VERSION, f"Mach-O minos = {minos} (expected {MIN_IOS_VERSION})"))
                    else:
                        report.append((False, "Mach-O LC_BUILD_VERSION found"))
            else:
                report.append((True, f"executable present ({exec_rel}, Mach-O check requires macOS)"))
        else:
            report.append((False, f"executable present ({exec_name})"))

    return _print_report(report, "IOS_IPA")


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", nargs="?", type=pathlib.Path, help="the folder Godot exported the Xcode project into")
    parser.add_argument("--check", action="store_true", help="report only; write nothing")
    parser.add_argument("--verify-ipa", type=pathlib.Path, help="inspect a packaged .ipa instead of an Xcode project")
    args = parser.parse_args()
    if args.verify_ipa is not None:
        return verify_ipa(args.verify_ipa)
    if args.folder is None:
        parser.error("provide either <exported project folder> or --verify-ipa <ipa>")
    return check_xcode_project(args.folder, args.check)


if __name__ == "__main__":
    sys.exit(main())
