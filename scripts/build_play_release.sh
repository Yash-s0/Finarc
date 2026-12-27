#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "Running flutter analyze..."
flutter analyze

echo "Running flutter test..."
flutter test

echo "Building Play-safe release APK..."
flutter build apk --release -t lib/main.dart --dart-define=APP_MODE=release

echo "Building Play-safe release app bundle..."
flutter build appbundle --release -t lib/main.dart --dart-define=APP_MODE=release

# Check the manifest of this build, not one left over from another build type.
export MERGED_MANIFEST_OVERRIDE="$ROOT_DIR/build/app/intermediates/merged_manifest/release/processReleaseMainManifest/AndroidManifest.xml"
if [[ ! -f "$MERGED_MANIFEST_OVERRIDE" ]]; then
  echo "ERROR: Release manifest not found: $MERGED_MANIFEST_OVERRIDE"
  exit 1
fi
APP_VERSION="$(sed -nE 's/^version:[[:space:]]*([^[:space:]]+).*/\1/p' pubspec.yaml)"
if ! grep -q "android:versionCode=\"${APP_VERSION#*+}\"" "$MERGED_MANIFEST_OVERRIDE"; then
  echo "ERROR: Release manifest is not for version $APP_VERSION."
  exit 1
fi

echo "Validating release merged manifest..."
"$ROOT_DIR/scripts/check_play_manifest.sh"

echo "Auditing release APK contents..."
"$ROOT_DIR/scripts/audit_release_apk.sh"

AAB_PATH="$ROOT_DIR/build/app/outputs/bundle/release/app-release.aab"
APK_PATH="$ROOT_DIR/build/app/outputs/flutter-apk/app-release.apk"
MAPPING_PATH="$ROOT_DIR/build/app/outputs/mapping/release/mapping.txt"
if [[ -f "$AAB_PATH" ]]; then
  echo
  echo "Play release AAB ready: $AAB_PATH"
else
  echo
  echo "WARNING: AAB path not found at expected location: $AAB_PATH"
fi

if [[ -f "$APK_PATH" ]]; then
  echo "Play release APK ready: $APK_PATH"
else
  echo "WARNING: APK path not found at expected location: $APK_PATH"
fi

if [[ -f "$MAPPING_PATH" ]]; then
  echo "R8 mapping file ready: $MAPPING_PATH"
else
  echo "WARNING: R8 mapping file not found at expected location: $MAPPING_PATH"
fi
