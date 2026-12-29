#!/usr/bin/env bash
# Exports the iOS Xcode project on macOS, finishes it for signing, and can
# optionally build an unsigned arm64 device .ipa or an iOS Simulator .app.
#
#   tools/build_ios.sh /path/to/Godot [TEAM_ID BUNDLE_ID] [--ipa | --simulator] [--skip-tests]
#
# Examples:
#   tools/build_ios.sh /Applications/Godot.app/Contents/MacOS/Godot
#   tools/build_ios.sh /Applications/Godot.app/Contents/MacOS/Godot A1B2C3D4E5 com.example.puzuo
#   tools/build_ios.sh /Applications/Godot.app/Contents/MacOS/Godot --simulator
#   tools/build_ios.sh /Applications/Godot.app/Contents/MacOS/Godot --ipa
#
# The iOS preset in export_presets.cfg is left exactly as committed: what the
# export needs is written into it for the export only.
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "usage: build_ios.sh /path/to/Godot [TEAM_ID BUNDLE_ID] [--ipa | --simulator] [--skip-tests]" >&2
  exit 1
fi

GODOT="$1"
shift

TEAM="XXXXXXXXXX"
BUNDLE="com.yangshenlong.yingzao.puzuo"
MODE="project"   # project | ipa | simulator
SKIP_TESTS=0
POSITIONAL=()

for arg in "$@"; do
  case "$arg" in
    --ipa) MODE="ipa" ;;
    --simulator) MODE="simulator" ;;
    --skip-tests) SKIP_TESTS=1 ;;
    -h|--help)
      sed -n '2,15p' "$0"
      exit 0
      ;;
    *) POSITIONAL+=("$arg") ;;
  esac
done

if [[ ${#POSITIONAL[@]} -ge 1 ]]; then TEAM="${POSITIONAL[0]}"; fi
if [[ ${#POSITIONAL[@]} -ge 2 ]]; then BUNDLE="${POSITIONAL[1]}"; fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/project"
PRESETS="$PROJECT/export_presets.cfg"
WORK="$ROOT/build"
VERSION="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$PROJECT/project.godot")"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "config/version not found in project.godot" >&2; exit 1; }
[[ "$TEAM" =~ ^[A-Z0-9]{10}$ ]] || { echo "TEAM_ID must be the ten-character App Store Team ID." >&2; exit 1; }
[[ "$BUNDLE" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]] || { echo "Not a bundle identifier: $BUNDLE" >&2; exit 1; }

# Xcode takes the project name from the file name Godot is given: dots would be
# cut off as extensions. Everything Godot writes lands next to that file, so
# the name is used twice to keep the project in a folder of its own.
NAME="Yingzao-Puzuo-v${VERSION//./_}"

case "$(uname -s)" in
  Darwin) ;;
  *) echo "This script is for macOS; on Windows use tools/build_ios.ps1." >&2; exit 1 ;;
esac
"$GODOT" --version | grep -q '^4\.8\.stable' || { echo "Godot 4.8 stable required." >&2; exit 1; }

mkdir -p "$WORK"
backup="$(mktemp)"
cp "$PRESETS" "$backup"
restore() { cp "$backup" "$PRESETS"; rm -f "$backup"; }
trap restore EXIT

run_godot_checked() {
  local log_name="$1"
  shift
  local log_file="$WORK/${log_name}.log"
  local out_file="$WORK/${log_name}.out"
  set +e
  "$GODOT" --path "$PROJECT" --log-file "$log_file" "$@" >"$out_file" 2>&1
  local rc=$?
  set -e
  # Check Godot output strictly, ignoring only the harmless export-project-only warning.
  local bad
  bad="$(python3 - "$out_file" <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
text = re.sub(r'(?m)^WARNING: Xcode [^\r\n]*\.ipa [^\r\n]*macOS[^\r\n]*\r?\n(?:[ \t]+at: [^\r\n]*\r?\n)*', '', text)
text = re.sub(r'(?m)^WARNING: Project export for preset "[^"]*" completed with warnings\.\r?\n(?:[ \t]+at: [^\r\n]*\r?\n)*', '', text)
text = re.sub(r'(?m)^WARNING: .*export_project_only.*\r?\n(?:[ \t]+at: [^\r\n]*\r?\n)*', '', text)
pat = re.compile(r'(?im)^(?:SCRIPT |SHADER )?(?:ERROR|WARNING):|CHECK FAILED:|RID allocations|Objects? still in use')
hits = [line for line in text.splitlines() if pat.search(line)]
print("\n".join(hits[:20]))
PY
)"
  if [[ $rc -ne 0 || -n "$bad" ]]; then
    echo "Godot $log_name failed (rc=$rc). See $out_file and $log_file" >&2
    if [[ -n "$bad" ]]; then echo "$bad" >&2; fi
    exit 1
  fi
}

assert_marker() {
  local log_name="$1"
  local pattern="$2"
  local out_file="$WORK/${log_name}.out"
  if ! grep -Eq "$pattern" "$out_file"; then
    echo "Missing completion marker /$pattern/ in $out_file" >&2
    exit 1
  fi
  grep -E 'JOINTS_OK|MOUSE_DONE|ANGLE_CASES|QA_END|TOUCH_DONE|TEXT_AUDIT|STROKE_INK' "$out_file" || true
}

run_godot_checked "import_ios" --headless --import --quit

if [[ "$MODE" == "ipa" && "$SKIP_TESTS" -eq 0 ]]; then
  echo "=== Running automated regression & touch suites ==="
  run_godot_checked "input" --resolution 1280x800 --script "$ROOT/tools/input_test.gd" --quit-after 720
  assert_marker "input" 'QA_END count=[0-9]+ failed=0 '
  run_godot_checked "touch_phone" --resolution 1280x576 --script "$ROOT/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone --puzuo-dpi=236
  assert_marker "touch_phone" 'TOUCH_DONE profile=phone .* failures=0'
  run_godot_checked "touch_tablet" --resolution 1600x960 --script "$ROOT/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=tablet --puzuo-dpi=152
  assert_marker "touch_tablet" 'TOUCH_DONE profile=tablet .* failures=0'
  run_godot_checked "touch_phoneL" --resolution 1440x648 --script "$ROOT/tools/touch_test.gd" --quit-after 6000 -- --puzuo-profile=phone --puzuo-dpi=236
  assert_marker "touch_phoneL" 'TOUCH_DONE profile=phone .* failures=0'
fi

# Godot refuses to export without a Team ID and a bundle identifier. Only the
# iOS preset is edited: its section is the last one in the file.
python3 - "$PRESETS" "$TEAM" "$BUNDLE" <<'PY'
import sys, re
path, team, bundle = sys.argv[1:4]
text = open(path, encoding="utf-8").read()
head, ios = text.split('[preset.3.options]', 1)
def set_option(section, key, value):
    pattern = re.compile(r'^' + re.escape(key) + r'=.*$', re.M)
    if pattern.search(section):
        return pattern.sub(lambda m: key + '="' + value + '"', section, count=1)
    return section.rstrip('\n') + '\n' + key + '="' + value + '"\n'
ios = set_option(ios, 'application/export_project_only', 'true')
ios = set_option(ios, 'application/app_store_team_id', team)
ios = set_option(ios, 'application/bundle_identifier', bundle)
open(path, 'w', encoding="utf-8", newline="").write(head + '[preset.3.options]' + ios)
PY

if [[ "$MODE" == "simulator" ]]; then
  SIM_NAME="${NAME}_Sim"
  XCODE_DIR="$ROOT/ios/Xcode/$SIM_NAME"
  rm -rf "$XCODE_DIR"
  mkdir -p "$XCODE_DIR"
  echo "=== Exporting Debug Xcode project for iOS Simulator ==="
  run_godot_checked "export_ios_sim" --headless --export-debug "iOS" "$XCODE_DIR/$NAME"
  python3 "$ROOT/tools/ios_project_fix.py" "$XCODE_DIR"

  echo "=== Inspecting simulator xcframework slices ==="
  SIM_SLICE="$(find "$XCODE_DIR/${NAME}.xcframework" -maxdepth 2 -type d -name '*simulator*' | head -n 1 || true)"
  if [[ -z "$SIM_SLICE" ]]; then
    echo "No simulator slice found under $XCODE_DIR/${NAME}.xcframework" >&2
    exit 1
  fi
  SIM_LIB="$(find "$SIM_SLICE" -maxdepth 2 -name '*.a' | head -n 1 || true)"
  if [[ -z "$SIM_LIB" ]]; then
    echo "No static library (.a) found under $SIM_SLICE" >&2
    exit 1
  fi
  LIPO_INFO="$(lipo -info "$SIM_LIB")"
  echo "$LIPO_INFO"
  SIM_LIBS=("$SIM_LIB")
  for fw in AccessKit.xcframework MoltenVK.xcframework; do
    if [[ -d "$XCODE_DIR/$fw" ]]; then
      fw_bin="$(find "$XCODE_DIR/$fw" -path '*simulator*' -type f \( -name '*.a' -o -name 'AccessKit' -o -name 'MoltenVK' \) | head -n 1 || true)"
      if [[ -n "$fw_bin" ]]; then
        echo "  $fw: $(lipo -info "$fw_bin")"
        if [[ "$fw" == "AccessKit.xcframework" ]]; then
          SIM_LIBS+=("$fw_bin")
        fi
      fi
    fi
  done

  COMMON_ARCHS="$(python3 - "${SIM_LIBS[@]}" <<'PY'
import subprocess, sys
sets = []
for path in sys.argv[1:]:
    out = subprocess.check_output(["lipo", "-archs", path], text=True).strip()
    sets.append(set(out.split()))
common = set.intersection(*sets) if sets else set()
print(" ".join(sorted(common)))
PY
)"
  if [[ -z "$COMMON_ARCHS" ]]; then
    echo "ERROR: Simulator xcframework slices share no common architecture (Godot 4.8.stable ios.zip ships x86_64-only libgodot.a with arm64-only AccessKit)." >&2
    echo "Build the device arm64 package instead with: tools/build_ios.sh <godot> --ipa" >&2
    exit 1
  fi

  DERIVED="$WORK/DerivedData-iphonesimulator"
  rm -rf "$DERIVED"
  if echo "$COMMON_ARCHS" | grep -qw "arm64"; then
    SIM_ARCH="arm64"
    echo "=== Building iOS Simulator app (arm64) ==="
    xcodebuild clean build \
      -project "$XCODE_DIR/$NAME.xcodeproj" \
      -scheme "$NAME" \
      -sdk iphonesimulator \
      -configuration Debug \
      -derivedDataPath "$DERIVED" \
      ARCHS=arm64 \
      ONLY_ACTIVE_ARCH=NO \
      CODE_SIGNING_ALLOWED=NO \
      CODE_SIGNING_REQUIRED=NO \
      CODE_SIGN_IDENTITY="" \
      DEVELOPMENT_TEAM=""
  else
    SIM_ARCH="x86_64"
    echo "=== arm64 slice missing; building iOS Simulator app (x86_64) ==="
    xcodebuild clean build \
      -project "$XCODE_DIR/$NAME.xcodeproj" \
      -scheme "$NAME" \
      -sdk iphonesimulator \
      -configuration Debug \
      -derivedDataPath "$DERIVED" \
      ARCHS=x86_64 \
      ONLY_ACTIVE_ARCH=NO \
      EXCLUDED_ARCHS=arm64 \
      CODE_SIGNING_ALLOWED=NO \
      CODE_SIGNING_REQUIRED=NO \
      CODE_SIGN_IDENTITY="" \
      DEVELOPMENT_TEAM=""
  fi
  APP_PATH="$DERIVED/Build/Products/Debug-iphonesimulator/$NAME.app"
  [[ -d "$APP_PATH" ]] || { echo "Expected simulator app missing: $APP_PATH" >&2; exit 1; }
  echo "SIM_ARCH=$SIM_ARCH"
  echo "SIM_APP=$APP_PATH"
  exit 0
fi

XCODE_DIR="$ROOT/ios/Xcode/$NAME"
rm -rf "$XCODE_DIR"
mkdir -p "$XCODE_DIR"
echo "=== Exporting Release Xcode project ==="
run_godot_checked "export_ios" --headless --export-release "iOS" "$XCODE_DIR/$NAME"

# Lists both landscape directions for iPhone and iPad in the Info.plist, then
# checks that the project carries everything the lesson needs on a device.
python3 "$ROOT/tools/ios_project_fix.py" "$XCODE_DIR"

if [[ "$MODE" == "project" ]]; then
  echo "Xcode project: ios/Xcode/$NAME  (open the .xcodeproj, check Signing & Capabilities, then Archive)"
  exit 0
fi

# MODE == "ipa": build unsigned arm64 iphoneos Release app and package Payload/<Name>.app
DERIVED="$WORK/DerivedData-iphoneos"
rm -rf "$DERIVED"
echo "=== Building unsigned arm64 iphoneos Release app ==="
xcodebuild clean build \
  -project "$XCODE_DIR/$NAME.xcodeproj" \
  -scheme "$NAME" \
  -sdk iphoneos \
  -configuration Release \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM=""

APP_PATH="$DERIVED/Build/Products/Release-iphoneos/$NAME.app"
[[ -d "$APP_PATH" ]] || { echo "Expected device app missing: $APP_PATH" >&2; exit 1; }

IPA="$ROOT/ios/Yingzao-Puzuo-v${VERSION}-iOS-arm64-unsigned.ipa"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"; restore' EXIT
mkdir -p "$STAGE/Payload"
cp -R "$APP_PATH" "$STAGE/Payload/"
rm -f "$IPA"
(cd "$STAGE" && zip -qry "$IPA" Payload)

echo "=== Auditing unsigned IPA ==="
python3 "$ROOT/tools/ios_project_fix.py" --verify-ipa "$IPA"
echo "=== SHA256 ==="
shasum -a 256 "$IPA"
