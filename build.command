#!/bin/zsh
set -eu
cd -- "${0:A:h}"
bundle="奶蛙桌宠.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
deployment_target="${MACOSX_DEPLOYMENT_TARGET:-14.0}"
swiftc -O -target "$(uname -m)-apple-macosx${deployment_target}" -framework AppKit Sources/*.swift -o "$bundle/MacOS/PenguinPocket"
cp Info.plist "$bundle/Info.plist"
cp Assets/*.png Assets/MilkFrog.icns "$bundle/Resources/"
mkdir -p "$bundle/Resources/Journal"
cp Assets/Journal/*.jpg "$bundle/Resources/Journal/"
mkdir -p "$bundle/Resources/Opening"
cp Assets/Opening/*.jpg "$bundle/Resources/Opening/"
codesign -f -s - "奶蛙桌宠.app"
