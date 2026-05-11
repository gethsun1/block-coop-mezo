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

# Build the web application (Simplified command to avoid renderer flag issues)
flutter build web --release
