#!/usr/bin/env bash
# Exports the iOS Xcode project on macOS and finishes it for signing.
#
#   tools/build_ios.sh /path/to/Godot [TEAM_ID BUNDLE_ID]
#
# The project lands in ios/Xcode/<name>/; open the .xcodeproj, check Signing &
# Capabilities, then Product > Archive. The IPA and the App Store upload are
# Xcode's job: Godot's own IPA build cannot apply the Info.plist fix below.
# Windows exports the same project with tools/build_ios.ps1.
#
# The iOS preset in export_presets.cfg is left exactly as committed: what the
# export needs is written into it for the export only.
set -euo pipefail

GODOT="${1:?usage: build_ios.sh /path/to/Godot [TEAM_ID BUNDLE_ID]}"
TEAM="${2:-XXXXXXXXXX}"
BUNDLE="${3:-com.yangshenlong.yingzao.puzuo}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/project"
PRESETS="$PROJECT/export_presets.cfg"
VERSION="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$PROJECT/project.godot")"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "config/version not found in project.godot" >&2; exit 1; }
[[ "$TEAM" =~ ^[A-Z0-9]{10}$ ]] || { echo "TEAM_ID must be the ten-character App Store Team ID." >&2; exit 1; }
# Xcode takes the project name from the file name Godot is given: dots would be
# cut off as extensions. Everything Godot writes lands next to that file, so
# the name is used twice to keep the project in a folder of its own.
NAME="Yingzao-Puzuo-v${VERSION//./_}"

case "$(uname -s)" in
  Darwin) ;;
  *) echo "This script is for macOS; on Windows use tools/build_ios.ps1." >&2; exit 1 ;;
esac
"$GODOT" --version | grep -q '^4\.8\.stable' || { echo "Godot 4.8 stable required." >&2; exit 1; }

backup="$(mktemp)"
cp "$PRESETS" "$backup"
restore() { cp "$backup" "$PRESETS"; rm -f "$backup"; }
trap restore EXIT

"$GODOT" --headless --path "$PROJECT" --import --quit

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

mkdir -p "$ROOT/ios/Xcode/$NAME"
"$GODOT" --headless --path "$PROJECT" --export-release "iOS" "$ROOT/ios/Xcode/$NAME/$NAME"

# Lists both landscape directions for iPhone and iPad in the Info.plist, then
# checks that the project carries everything the lesson needs on a device.
python3 "$ROOT/tools/ios_project_fix.py" "$ROOT/ios/Xcode/$NAME"
echo "Xcode project: ios/Xcode/$NAME  (open the .xcodeproj, check Signing & Capabilities, then Archive)"
