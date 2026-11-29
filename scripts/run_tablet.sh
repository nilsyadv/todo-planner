#!/bin/zsh
# Debug run on the connected phone/tablet, with dart_defines.json.
cd "$(dirname "$0")/.."
export JAVA_HOME=/opt/homebrew/opt/openjdk@17
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export PATH="$JAVA_HOME/bin:$PATH"
if [ -f dart_defines.json ]; then
  flutter run --dart-define-from-file=dart_defines.json "$@"
else
  flutter run "$@"
fi
