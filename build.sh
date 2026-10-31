#!/bin/zsh
# ./build.sh            — կառուցում է Clipboard V.app-ը
# ./build.sh install    — կառուցում ու դնում է /Applications-ում
set -e
cd "$(dirname "$0")"
APP="Clipboard V.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
[[ -f AppIcon.icns ]] && cp AppIcon.icns "$APP/Contents/Resources/"
xcrun swiftc -O -swift-version 5 -target arm64-apple-macos14.0 Sources/*.swift -o "$APP/Contents/MacOS/ClipboardV"
codesign --force --sign - "$APP"
echo "Built $PWD/$APP"

if [[ "$1" == "install" ]]; then
    pkill -x ClipboardV 2>/dev/null || true
    rm -rf "/Applications/$APP"
    mv "$APP" /Applications/
    sleep 0.5
    open "/Applications/$APP"
    echo "Installed to /Applications"
fi
