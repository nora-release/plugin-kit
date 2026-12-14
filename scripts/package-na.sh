#!/bin/bash
# Packs a plugin into one .na package: its manifest, process, steps and
# schemas, and, when its manifest has a `ui` section, its pages in an
# application this script makes, signed ad hoc, with no Apple account.
#
#   scripts/package-na.sh --plugin <folder> --output <folder>
#       [--pages-package <swift package> --pages-product <product> --principal-class <Module.Class>]
#       [--debug]
#
# <folder> holds nora-plugin.json and what it names, its process already
# built (bin/...). The pages product is an ExtensionKit extension built from
# the Swift package; the application around it is plugin-kit's NoraPluginShell.
set -euo pipefail

kit_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
plugin="" output="" pages_package="" pages_product="" principal_class="" debug=0
while (($#)); do
    case "$1" in
        --plugin) plugin="$2"; shift 2 ;;
        --output) output="$2"; shift 2 ;;
        --pages-package) pages_package="$2"; shift 2 ;;
        --pages-product) pages_product="$2"; shift 2 ;;
        --principal-class) principal_class="$2"; shift 2 ;;
        --debug) debug=1; shift ;;
        *) echo "Unknown option: $1" >&2; exit 64 ;;
    esac
done
fail() { echo "$1" >&2; exit 1; }
[[ -n "$plugin" && -n "$output" ]] || fail "Give --plugin and --output."
plugin="$(cd "$plugin" && pwd)"
manifest="$plugin/nora-plugin.json"
[[ -f "$manifest" ]] || fail "No nora-plugin.json in $plugin."

field() { plutil -extract "$1" raw -o - "$manifest" 2>/dev/null || true; }
id="$(field id)"
version="$(field version)"
name="$(field name)"
[[ -n "$id" && -n "$version" && -n "$name" ]] || fail "The manifest needs id, name and version."

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
root="$staging/$id"
mkdir -p "$root"
rsync -a --exclude ui --exclude .DS_Store "$plugin/" "$root/"

application="$(field ui.application)"
if [[ -n "$application" ]]; then
    extension_id="$(field ui.extensionBundleIdentifier)"
    [[ "$extension_id" == "$id".* ]] || fail "ui.extensionBundleIdentifier must start with $id."
    [[ "$application" == *.app && "$application" != /* && "$application" != *..* ]] \
        || fail "ui.application must be a path in the package ending in .app."
    [[ -n "$pages_package" && -n "$pages_product" && -n "$principal_class" ]] \
        || fail "The manifest has pages: give --pages-package, --pages-product and --principal-class."
    [[ "$principal_class" =~ ^[A-Za-z_][A-Za-z0-9_]*\.[A-Za-z_][A-Za-z0-9_]*$ ]] \
        || fail "--principal-class must be Module.Class."

    build=(build --configuration release --arch arm64 --arch x86_64)
    ((debug)) && build=(build --configuration debug)
    swift "${build[@]}" --package-path "$kit_root" --product NoraPluginShell >&2
    swift "${build[@]}" --package-path "$pages_package" --product "$pages_product" >&2
    shell_bin="$(swift "${build[@]}" --package-path "$kit_root" --show-bin-path | tail -1)"
    pages_bin="$(swift "${build[@]}" --package-path "$pages_package" --show-bin-path | tail -1)"

    app="$root/$application"
    appex="$app/Contents/Extensions/Pages.appex"
    mkdir -p "$app/Contents/MacOS" "$appex/Contents/MacOS"
    cp "$shell_bin/NoraPluginShell" "$app/Contents/MacOS/NoraPluginShell"
    cp "$pages_bin/$pages_product" "$appex/Contents/MacOS/$pages_product"
    # macOS draws a program in the look of the SDK it says it was built with;
    # a toolchain other than Xcode's (swiftly's) writes the minimum system
    # there, so the pages would draw as on that older system. Each binary
    # names the SDK it was built against.
    sdk_version="$(xcrun --sdk macosx --show-sdk-version)"
    for binary in "$app/Contents/MacOS/NoraPluginShell" "$appex/Contents/MacOS/$pages_product"; do
        vtool -set-build-version macos 14.0 "$sdk_version" -replace -output "$binary" "$binary" 2>/dev/null
    done
    bundle_version="${version%%[-+]*}"
    info() { # path identifier executable type [extra plist keys]
        cat > "$1" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleIdentifier</key><string>$2</string>
    <key>CFBundleExecutable</key><string>$3</string>
    <key>CFBundlePackageType</key><string>$4</string>
    <key>CFBundleName</key><string>$name</string>
    <key>CFBundleShortVersionString</key><string>$bundle_version</string>
    <key>CFBundleVersion</key><string>$bundle_version</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
$5
</dict>
</plist>
PLIST
    }
    info "$app/Contents/Info.plist" "$id" NoraPluginShell APPL \
        "    <key>LSUIElement</key><true/>"
    info "$appex/Contents/Info.plist" "$extension_id" "$pages_product" 'XPC!' \
        "    <key>EXAppExtensionAttributes</key><dict>
        <key>EXExtensionPointIdentifier</key><string>com.nora.plugin.native</string>
        <key>EXExtensionPrincipalClass</key><string>$principal_class</string>
    </dict>"
    entitlements="$staging/sandbox.entitlements"
    printf '{"com.apple.security.app-sandbox":true}' | plutil -convert xml1 -o "$entitlements" -
    codesign --force --sign - --options runtime --entitlements "$entitlements" "$appex"
    codesign --force --sign - --options runtime --entitlements "$entitlements" "$app"
    codesign --verify --deep --strict "$app"
fi

mkdir -p "$output"
package="$(cd "$output" && pwd)/$id-$version.na"
rm -f "$package"
(cd "$staging" && ditto -c -k --norsrc --noextattr --noqtn --keepParent "$id" "$package")
digest="$(shasum -a 256 "$package" | cut -d' ' -f1)"
echo "Package: $package"
echo "SHA-256: $digest"
