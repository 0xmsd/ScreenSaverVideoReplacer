#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
xcodebuild -project ScreenSaverVideoReplacer.xcodeproj -scheme ScreenSaverVideoReplacer -configuration Release -derivedDataPath build/DerivedData -destination 'generic/platform=macOS' build
ditto "build/DerivedData/Build/Products/Release/ScreenSaver Video Replacer.app" "build/ScreenSaver Video Replacer.app"
codesign --verify --strict "build/ScreenSaver Video Replacer.app"
ditto -c -k --norsrc --keepParent "build/ScreenSaver Video Replacer.app" build/ScreenSaverVideoReplacer.zip
