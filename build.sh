#!/bin/zsh
# ./build.sh            — builds Clipboard V.app
# ./build.sh install    — builds and installs to /Applications
set -e
cd "$(dirname "$0")"
APP="Clipboard V.app"
SIGN_ID="${SIGN_IDENTITY:--}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
[[ -f AppIcon.icns ]] && cp AppIcon.icns "$APP/Contents/Resources/"
xcrun swiftc -O -swift-version 5 -target arm64-apple-macos14.0 Sources/*.swift -o "$APP/Contents/MacOS/ClipboardV"
if [[ "$SIGN_ID" == "-" ]]; then
    codesign --force --sign - "$APP"
else
    codesign --force --deep --options runtime --timestamp --sign "$SIGN_ID" "$APP"
fi
echo "Built $PWD/$APP"

if [[ "$1" == "install" ]]; then
    pkill -x ClipboardV 2>/dev/null || true
    rm -rf "/Applications/$APP"
    mv "$APP" /Applications/
    sleep 0.5
    open "/Applications/$APP"
    echo "Installed to /Applications"
fi
