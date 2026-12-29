#!/bin/bash

set -euo pipefail

PROJECT_NAME="PixDeluxe"
PROJECT_PATH="../${PROJECT_NAME}.xcodeproj"
SCHEME="PixDeluxe - Release"
CONFIGURATION="Release"
DERIVED_DATA_PATH="${DERIVED_DATA_PATH:-}"
README_PATH="dmg_assets/README.md"
CHANGELOG_PATH="../CHANGELOG.md"
BACKGROUND_IMAGE="dmg_assets/dmg-background.png"
VOLUME_ICON="dmg_assets/dmg-icon.icns"
MIN_SPACE_MB=1024

usage() {
    echo "Usage: $0 [--project <project_path>] [--scheme <scheme>] [--configuration <config>] [--derived-data <path>]"
    echo
    echo "Env vars:"
    echo "  SPARKLE_PUBLIC_KEY           Known public key (base64)"
    echo "  SPARKLE_PRIVATE_KEY          Private key contents (base64)"
    echo "  SPARKLE_PRIVATE_KEY_PATH     Path to file with private key"
    echo "  DERIVED_DATA_PATH            Optional DerivedData path for xcodebuild & Sparkle tools"
    echo "  RELEASE_NOTES_CONTENT        Optional HTML release notes for appcast.xml"
    echo "  RELEASE_NOTES_FILE           Optional path to HTML release notes file for appcast.xml"
    echo "                               (defaults to latest section from CHANGELOG.md)"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --project) PROJECT_PATH="$2"; shift ;;
        --scheme) SCHEME="$2"; shift ;;
        --configuration) CONFIGURATION="$2"; shift ;;
        --derived-data) DERIVED_DATA_PATH="$2"; shift ;;
        -h|--help) usage ;;
        *) usage ;;
    esac
    shift
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARCHIVE_PATH="${SCRIPT_DIR}/build/${PROJECT_NAME}.xcarchive"
EXPORT_PATH="${SCRIPT_DIR}/build"
APP_PATH="${EXPORT_PATH}/${PROJECT_NAME}.app"
README_PATH="${SCRIPT_DIR}/${README_PATH}"
CHANGELOG_PATH="${SCRIPT_DIR}/${CHANGELOG_PATH}"
BACKGROUND_IMAGE="${SCRIPT_DIR}/${BACKGROUND_IMAGE}"
VOLUME_ICON="${SCRIPT_DIR}/${VOLUME_ICON}"
DMG_DIR="${SCRIPT_DIR}/../dist"
DMG_BASE_PATH="${DMG_DIR}/${PROJECT_NAME}.dmg"
if [[ "$PROJECT_PATH" != /* ]]; then
    PROJECT_PATH="${SCRIPT_DIR}/${PROJECT_PATH}"
fi

for file in "$PROJECT_PATH" "$README_PATH" "$CHANGELOG_PATH" "$BACKGROUND_IMAGE" "$VOLUME_ICON" "$SCRIPT_DIR/gendmg.sh"; do
    if [ ! -e "$file" ]; then
        echo "Error: File not found at $file"
        exit 1
    fi
done

mkdir -p "$DMG_DIR" || { echo "Error: Failed to create $DMG_DIR"; exit 1; }

AVAILABLE_SPACE=$(df -Pk "$DMG_DIR" | awk 'END { print int($4 / 1024) }')
if [ "$AVAILABLE_SPACE" -lt "$MIN_SPACE_MB" ]; then
    echo "Error: Insufficient disk space. Need $MIN_SPACE_MB MB, got ${AVAILABLE_SPACE} MB."
    exit 1
fi

echo "Cleaning build directory..."
rm -rf "$EXPORT_PATH"
mkdir -p "$EXPORT_PATH"

ARCHIVE_ARGS=(
    archive
    -project "$PROJECT_PATH"
    -scheme "$SCHEME"
    -configuration "$CONFIGURATION"
    -archivePath "$ARCHIVE_PATH"
    ARCHS="arm64 x86_64"
    ONLY_ACTIVE_ARCH=NO
    -allowProvisioningUpdates
    -skipPackagePluginValidation
    -skipMacroValidation
)
if [[ -n "$DERIVED_DATA_PATH" ]]; then
    ARCHIVE_ARGS+=(-derivedDataPath "$DERIVED_DATA_PATH")
fi

echo "Archiving $SCHEME..."
xcodebuild "${ARCHIVE_ARGS[@]}" \
    || { echo "Error: Archive failed"; exit 1; }

echo "Copying .app from archive..."
cp -R "$ARCHIVE_PATH/Products/Applications/${PROJECT_NAME}.app" "$APP_PATH" \
    || { echo "Error: Copying app failed"; exit 1; }

if [ ! -d "$APP_PATH" ]; then
    echo "Error: Exported app not found at $APP_PATH"
    exit 1
fi

for executable in \
    "$APP_PATH/Contents/MacOS/$PROJECT_NAME" \
    "$APP_PATH/Contents/PlugIns/PixDeluxePreviewExtension.appex/Contents/MacOS/PixDeluxePreviewExtension" \
    "$APP_PATH/Contents/PlugIns/PixDeluxeThumbnailExtension.appex/Contents/MacOS/PixDeluxeThumbnailExtension"; do
    if [ ! -f "$executable" ]; then
        echo "Error: Expected binary not found at $executable"
        exit 1
    fi
    ARCHITECTURES="$(lipo -archs "$executable")"
    echo "Verified architectures for $(basename "$executable"): $ARCHITECTURES"
    if [[ "$ARCHITECTURES" != *arm64* || "$ARCHITECTURES" != *x86_64* ]]; then
        echo "Error: Expected a universal binary (arm64 + x86_64), got '$ARCHITECTURES' for $executable"
        exit 1
    fi
done

INFO_PLIST_PATH="${APP_PATH}/Contents/Info.plist"
if ! /usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$INFO_PLIST_PATH" >/dev/null 2>&1; then
    echo "Error: SUPublicEDKey missing in Info.plist"
    exit 1
fi
APP_PUB=$(/usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$INFO_PLIST_PATH")

if [[ "$(/usr/libexec/PlistBuddy -c "Print :SUEnableInstallerLauncherService" "$INFO_PLIST_PATH" 2>/dev/null)" != "true" ]]; then
    echo "Error: SUEnableInstallerLauncherService must be enabled for the sandboxed app"
    exit 1
fi

APP_ENTITLEMENTS=$(/usr/bin/codesign -d --entitlements :- "$APP_PATH" 2>/dev/null)
for mach_service in \
    "com.theblifemovement.PixDeluxe-spks" \
    "com.theblifemovement.PixDeluxe-spki"; do
    if ! grep -Fq "<string>${mach_service}</string>" <<< "$APP_ENTITLEMENTS"; then
        echo "Error: Missing Sparkle Mach service entitlement: ${mach_service}"
        exit 1
    fi
done

if [[ -n "${SPARKLE_PUBLIC_KEY:-}" && "$APP_PUB" != "$SPARKLE_PUBLIC_KEY" ]]; then
    echo "Error: SUPublicEDKey does not match SPARKLE_PUBLIC_KEY"
    exit 1
fi

SPARKLE_KEY_CONTENTS="${SPARKLE_PRIVATE_KEY:-}"
if [[ -z "$SPARKLE_KEY_CONTENTS" && -n "${SPARKLE_PRIVATE_KEY_PATH:-}" ]]; then
    if [[ ! -f "$SPARKLE_PRIVATE_KEY_PATH" ]]; then
        echo "Error: SPARKLE_PRIVATE_KEY_PATH not found: $SPARKLE_PRIVATE_KEY_PATH"
        exit 1
    fi
    SPARKLE_KEY_CONTENTS="$(<"$SPARKLE_PRIVATE_KEY_PATH")"
fi

if [[ -n "$SPARKLE_KEY_CONTENTS" ]]; then
    DERIVED_PUB=$(SPARKLE_KEY_CONTENTS="$SPARKLE_KEY_CONTENTS" /usr/bin/swift - <<'SWIFT'
import CryptoKit
import Foundation
let environment = ProcessInfo.processInfo.environment
guard let encoded = environment["SPARKLE_KEY_CONTENTS"],
      let data = Data(base64Encoded: encoded) else { exit(2) }
let seed: Data
switch data.count {
case 32: seed = data
case 64: seed = data.prefix(32)
default: exit(3)
}
let key = try Curve25519.Signing.PrivateKey(rawRepresentation: seed)
print(key.publicKey.rawRepresentation.base64EncodedString())
SWIFT
)
    if [[ "$APP_PUB" != "$DERIVED_PUB" ]]; then
        echo "Error: SUPublicEDKey does not match the provided private key"
        exit 1
    fi
fi

echo "Creating DMG with gendmg.sh..."
bash "$SCRIPT_DIR/gendmg.sh" \
    --readme "$README_PATH" \
    --changelog "$CHANGELOG_PATH" \
    --app "$APP_PATH" \
    --dmg "$DMG_BASE_PATH" \
    --background "$BACKGROUND_IMAGE" \
    --volicon "$VOLUME_ICON" \
    || { echo "Error: DMG creation failed (exit code $?)"; exit 1; }

echo "Build and packaging complete."

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$INFO_PLIST_PATH")
BUILD_NUMBER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$INFO_PLIST_PATH")
DMG_NAME="${PROJECT_NAME}-${VERSION}_${BUILD_NUMBER}.dmg"
DMG_FINAL_PATH="${DMG_DIR}/${DMG_NAME}"
ZIP_NAME="${PROJECT_NAME}-${VERSION}_${BUILD_NUMBER}.zip"
ZIP_PATH="${DMG_DIR}/${ZIP_NAME}"
APPCAST_PATH="${SCRIPT_DIR}/../appcast.xml"

echo "Creating ZIP for Sparkle..."
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ZIP_PATH"

find_sparkle_bin_dir() {
    local candidate=""
    if [[ -n "$DERIVED_DATA_PATH" ]]; then
        candidate="${DERIVED_DATA_PATH}/SourcePackages/artifacts/sparkle/Sparkle/bin"
        if [[ -x "${candidate}/sign_update" ]]; then
            echo "$candidate"
            return 0
        fi
    fi

    local settings_args=(-project "$PROJECT_PATH" -scheme "$SCHEME" -showBuildSettings -json)
    if [[ -n "$DERIVED_DATA_PATH" ]]; then
        settings_args+=(-derivedDataPath "$DERIVED_DATA_PATH")
    fi
    local objroot
    objroot=$(xcodebuild "${settings_args[@]}" | sed -n 's/.*"OBJROOT" : "\([^"]*\)".*/\1/p' | head -1)
    if [[ -n "$objroot" ]]; then
        local dd_root
        dd_root=$(dirname "$(dirname "$objroot")")
        candidate="${dd_root}/SourcePackages/artifacts/sparkle/Sparkle/bin"
        if [[ -x "${candidate}/sign_update" ]]; then
            echo "$candidate"
            return 0
        fi
    fi

    local match
    for match in "${HOME}/Library/Developer/Xcode/DerivedData/${PROJECT_NAME}"-*/SourcePackages/artifacts/sparkle/Sparkle/bin; do
        if [[ -x "${match}/sign_update" ]]; then
            echo "$match"
            return 0
        fi
    done

    return 1
}

SPARKLE_BIN_DIR=$(find_sparkle_bin_dir || true)
if [[ -z "$SPARKLE_BIN_DIR" ]]; then
    echo "Error: Could not locate Sparkle bin directory containing sign_update."
    exit 1
fi
SIGN_UPDATE_TOOL="${SPARKLE_BIN_DIR}/sign_update"
GENERATE_KEYS_TOOL="${SPARKLE_BIN_DIR}/generate_keys"

for tool in "$SIGN_UPDATE_TOOL" "$GENERATE_KEYS_TOOL"; do
    if [[ ! -x "$tool" ]]; then
        echo "Error: Sparkle tool not found: $tool"
        exit 1
    fi
done

if [[ -z "$SPARKLE_KEY_CONTENTS" ]]; then
    KEYCHAIN_PUB=$("$GENERATE_KEYS_TOOL" -p)
    if [[ "$APP_PUB" != "$KEYCHAIN_PUB" ]]; then
        echo "Error: SUPublicEDKey does not match the default Sparkle Keychain account"
        exit 1
    fi
fi

if [[ -n "$SPARKLE_KEY_CONTENTS" ]]; then
    RAW_SIG_OUT=$(printf '%s' "$SPARKLE_KEY_CONTENTS" | "$SIGN_UPDATE_TOOL" --ed-key-file - "$ZIP_PATH")
else
    RAW_SIG_OUT=$("$SIGN_UPDATE_TOOL" "$ZIP_PATH")
fi
SIGNATURE=$(sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' <<< "$RAW_SIG_OUT")
ZIP_SIZE=$(sed -n 's/.*length="\([^"]*\)".*/\1/p' <<< "$RAW_SIG_OUT")
SIGNATURE="${SIGNATURE:-$RAW_SIG_OUT}"
ZIP_SIZE="${ZIP_SIZE:-$(stat -f %z "$ZIP_PATH")}"
SIGNATURE=$(tr -d '\r\n' <<< "$SIGNATURE")
if [[ -z "$SIGNATURE" ]]; then
    echo "Error: sign_update returned no signature"
    exit 1
fi

RESOLVED_RELEASE_NOTES="${RELEASE_NOTES_CONTENT:-}"
if [[ -z "$RESOLVED_RELEASE_NOTES" && -n "${RELEASE_NOTES_FILE:-}" ]]; then
    if [[ ! -f "$RELEASE_NOTES_FILE" ]]; then
        echo "Error: RELEASE_NOTES_FILE not found: $RELEASE_NOTES_FILE"
        exit 1
    fi
    RESOLVED_RELEASE_NOTES="$(<"$RELEASE_NOTES_FILE")"
fi

if [[ -z "$RESOLVED_RELEASE_NOTES" ]]; then
    RESOLVED_RELEASE_NOTES=$(python3 - "$CHANGELOG_PATH" "$VERSION" "$BUILD_NUMBER" <<'PY'
import html
import re
import sys

changelog_path, version, build_number = sys.argv[1:4]

def format_inline(text: str) -> str:
    escaped = html.escape(text, quote=False)
    escaped = re.sub(
        r'\[([^\]]+)\]\((https?://[^)\s]+)\)',
        lambda m: f'<a href="{html.escape(m.group(2), quote=True)}">{m.group(1)}</a>',
        escaped,
    )
    escaped = re.sub(r'\*\*([^*]+)\*\*', r'<strong>\1</strong>', escaped)
    escaped = re.sub(r'`([^`]+)`', r'<code>\1</code>', escaped)
    return escaped

try:
    with open(changelog_path, 'r', encoding='utf-8') as f:
        lines = f.read().splitlines()
except OSError:
    lines = []

sections = []
current_header = None
current_body = []
for line in lines:
    if line.startswith('## '):
        if current_header is not None:
            sections.append((current_header, current_body))
        current_header = line[3:].strip()
        current_body = []
    elif current_header is not None:
        current_body.append(line)
if current_header is not None:
    sections.append((current_header, current_body))

selected = None
for header, body in sections:
    if f'Build {build_number}' in header:
        selected = (header, body)
        break
if selected is None and sections:
    selected = sections[0]

if selected is None:
    print(f'\n<p>PixDeluxe {html.escape(version)} (Build {html.escape(build_number)}).</p>\n')
    sys.exit(0)

_, body_lines = selected
out = ['']
bullets = []

def flush_bullets():
    if bullets:
        out.append('<ul>')
        for item in bullets:
            out.append(f'    <li>{format_inline(item)}</li>')
        out.append('</ul>')
        bullets.clear()

for raw_line in body_lines:
    stripped = raw_line.strip()
    if not stripped:
        continue
    if stripped.startswith('### '):
        flush_bullets()
        out.append(f'<h4>{format_inline(stripped[4:].strip())}</h4>')
    elif stripped.startswith('- ') or stripped.startswith('* '):
        bullets.append(stripped[2:].strip())
    elif bullets and (raw_line.startswith('  ') or raw_line.startswith('\t')):
        bullets[-1] = f'{bullets[-1]} {stripped}'
    else:
        flush_bullets()
        out.append(f'<p>{format_inline(stripped)}</p>')

flush_bullets()
out.append('')
print('\n'.join(out))
PY
)
fi

PUB_DATE=$(date -R)
DOWNLOAD_URL="https://github.com/GINNOV/PixDeluxe/releases/download/v${VERSION}.${BUILD_NUMBER}/$ZIP_NAME"

if [ ! -f "$APPCAST_PATH" ]; then
    echo "Creating new appcast file at ${APPCAST_PATH}"
    cat > "$APPCAST_PATH" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
  <channel>
    <title>PixDeluxe Changelog</title>
  </channel>
</rss>
XML
fi

DESCRIPTION_PLACEHOLDER="##SPARKLE_DESCRIPTION_PLACEHOLDER##"

RELEASE_NOTES_CONTENT="$RESOLVED_RELEASE_NOTES" python3 - "$APPCAST_PATH" "$VERSION" "$BUILD_NUMBER" "$DOWNLOAD_URL" "$ZIP_SIZE" "$PUB_DATE" "$DESCRIPTION_PLACEHOLDER" "$SIGNATURE" <<'PY'
import os
import re
import sys
import xml.etree.ElementTree as ET

appcast_path, version, build_number, zip_url, zip_size, pub_date, description_placeholder, signature = sys.argv[1:9]
release_notes = os.environ.get('RELEASE_NOTES_CONTENT', '').replace(']]>', ']]]]><![CDATA[>')

sparkle_ns = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
ET.register_namespace('sparkle', sparkle_ns)

with open(appcast_path, 'r', encoding='utf-8') as f:
    xml_content = f.read()

if not re.search(r'<rss[^>]*xmlns:sparkle=', xml_content):
    xml_content = re.sub(r'(<rss[^>]*)', r'\1 xmlns:sparkle="' + sparkle_ns + '"', xml_content, count=1)

# Preserve existing CDATA blocks on older items when re-serializing via ElementTree
preserved_cdata = {}
def protect_cdata(match):
    key = f'##PRESERVED_CDATA_{len(preserved_cdata)}##'
    preserved_cdata[key] = match.group(0)
    return key

protected_xml = re.sub(r'<!\[CDATA\[.*?\]\]>', protect_cdata, xml_content, flags=re.DOTALL)

tree = ET.ElementTree(ET.fromstring(protected_xml))
root = tree.getroot()
channel = root.find('channel')
if channel is None:
    channel = ET.SubElement(root, 'channel')

# Replace only an existing item for the exact same build number (keep older build history)
for item in list(channel.findall('item')):
    enc = item.find('enclosure')
    if enc is not None and enc.get(f'{{{sparkle_ns}}}version') == build_number:
        channel.remove(item)

new_item = ET.Element('item')
title = ET.SubElement(new_item, 'title')
title.text = f'Version {version} (Build {build_number})'

desc = ET.SubElement(new_item, 'description')
desc.text = description_placeholder

pde = ET.SubElement(new_item, 'pubDate')
pde.text = pub_date

enc = ET.SubElement(new_item, 'enclosure')
enc.set('url', zip_url)
enc.set(f'{{{sparkle_ns}}}version', build_number)
enc.set(f'{{{sparkle_ns}}}shortVersionString', version)
enc.set('length', zip_size)
enc.set('type', 'application/octet-stream')
enc.set(f'{{{sparkle_ns}}}edSignature', signature)

title_el = channel.find('title')
insert_index = list(channel).index(title_el) + 1 if title_el is not None else 0
channel.insert(insert_index, new_item)

ET.indent(tree, space='  ')
xml_text = ET.tostring(root, encoding='utf-8', xml_declaration=True).decode('utf-8')
xml_text, replacements = re.subn(
    re.escape(description_placeholder),
    lambda _: f'<![CDATA[{release_notes}]]>',
    xml_text,
    count=1,
)
if replacements != 1:
    raise RuntimeError('Failed to inject release notes CDATA block into appcast XML')

for key, cdata_block in preserved_cdata.items():
    xml_text = xml_text.replace(key, cdata_block)

if not xml_text.endswith('\n'):
    xml_text += '\n'

with open(appcast_path, 'w', encoding='utf-8') as f:
    f.write(xml_text)

print(f'Appcast updated with {version} (Build {build_number})')
PY

echo "Created DMG: ${DMG_FINAL_PATH}"
echo "Created ZIP: ${ZIP_PATH}"
echo "Updated appcast: ${APPCAST_PATH}"
