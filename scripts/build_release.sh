#!/bin/zsh
# Production build (signed with android/key.properties), using dart_defines.json
# for the Google client ID and the Resend mail key.
#   scripts/build_release.sh            -> AAB + APK in release/
set -e
cd "$(dirname "$0")/.."

export JAVA_HOME=/opt/homebrew/opt/openjdk@17
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export PATH="$JAVA_HOME/bin:$PATH"

DEFINES=()
if [ -f dart_defines.json ]; then
  DEFINES=(--dart-define-from-file=dart_defines.json)
else
  echo "No dart_defines.json: building without Google client ID / mail key."
fi

flutter build appbundle --release --obfuscate --split-debug-info=build/symbols "${DEFINES[@]}"
flutter build apk --release --obfuscate --split-debug-info=build/symbols "${DEFINES[@]}"

VERSION=$(grep '^version:' pubspec.yaml | awk '{print $2}' | tr '+' '-')
rm -rf release && mkdir -p release
cp build/app/outputs/bundle/release/app-release.aab "release/todo-planner-$VERSION.aab"
cp build/app/outputs/flutter-apk/app-release.apk "release/todo-planner-$VERSION.apk"
cp -R build/symbols release/debug-symbols
ls release
