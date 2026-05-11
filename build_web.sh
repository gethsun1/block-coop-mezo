#!/usr/bin/env bash
set -euo pipefail

# Define Flutter path
FLUTTER_ROOT="$HOME/.flutter-sdk"
export PATH="$PATH:$FLUTTER_ROOT/bin"

# Install Flutter if not already present
if ! command -v flutter &> /dev/null; then
  echo "Flutter not found. Installing stable channel..."
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 "$FLUTTER_ROOT"
fi

# Ensure web is enabled and fetch dependencies
flutter config --enable-web
cd mobile
flutter pub get

# Collect environment variables to pass to the Flutter build
# This allows Vercel environment variables to be accessible in the Flutter app
DART_DEFINES=""
for var in $(env | cut -d= -f1 | grep -E '^(GOLDSKY_|MEZO_|BLOCKCOOP_|REOWN_|WRAPPED_|PASSPORT_|BTC_|MUSD_)'); do
  DART_DEFINES="$DART_DEFINES --dart-define=$var=${!var}"
done

echo "Building with defines: $DART_DEFINES"

# Build the web application
flutter build web --release $DART_DEFINES
