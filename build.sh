#!/usr/bin/env bash
set -euo pipefail
rm -rf src build Payload Kemet-unsigned.ipa
mkdir -p src build
unzip -q kemet-swiftui-project.zip -d src
echo "--- Project contents ---"
find src -maxdepth 4 -print
PROJECT=$(find src -name '*.xcodeproj' -print -quit)
if [ -z "$PROJECT" ]; then
  SPEC=$(find src \( -name 'project.yml' -o -name 'project.yaml' \) -print -quit)
  if [ -n "$SPEC" ]; then
    brew install xcodegen
    (cd "$(dirname "$SPEC")" && xcodegen generate)
    PROJECT=$(find src -name '*.xcodeproj' -print -quit)
  fi
fi
WORKSPACE=$(find src -name '*.xcworkspace' -not -path '*.xcodeproj/*' -print -quit)
if [ -n "$WORKSPACE" ]; then
  TARGET_FLAG="-workspace"
  TARGET="$WORKSPACE"
elif [ -n "$PROJECT" ]; then
  TARGET_FLAG="-project"
  TARGET="$PROJECT"
else
  echo "No .xcodeproj or .xcworkspace found in the zip"
  exit 1
fi
echo "Building target: $TARGET"
xcodebuild -list -json "$TARGET_FLAG" "$TARGET" > /tmp/list.json || true
cat /tmp/list.json || true
SCHEME=$(python3 -c 'import json; d=json.load(open("/tmp/list.json")); s=d.get("workspace", d.get("project", {})).get("schemes", []); print(next((x for x in s if "test" not in x.lower()), s[0] if s else ""))' 2>/dev/null || true)
if [ -z "$SCHEME" ]; then
  SCHEME=$(basename "$TARGET" | sed 's/\.[^.]*$//')
fi
echo "Scheme: $SCHEME"
xcodebuild build "$TARGET_FLAG" "$TARGET" -scheme "$SCHEME" -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM="" IPHONEOS_DEPLOYMENT_TARGET=17.0
APP=$(find build/Build/Products -name '*.app' -print -quit)
if [ -z "$APP" ]; then
  echo "No .app product found"
  find build -maxdepth 5 -print
  exit 1
fi
echo "App: $APP"
mkdir -p Payload "${BITRISE_DEPLOY_DIR:-.}"
cp -R "$APP" Payload/
zip -qry Kemet-unsigned.ipa Payload
cp Kemet-unsigned.ipa "${BITRISE_DEPLOY_DIR:-.}/Kemet-unsigned.ipa.zip"
ls -lh Kemet-unsigned.ipa
