#!/usr/bin/env bash
set -euo pipefail

# Define Flutter path
FLUTTER_ROOT="$HOME/.flutter-sdk"
export PATH="$PATH:$FLUTTER_ROOT/bin"

# Install Flutter if not already present
if ! command -v flutter &> /dev/null; then
  echo "Flutter not found. Installing stable channel..."
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 "$FLUTTER_ROOT"
  flutter doctor -v
fi

# Build the web application
cd mobile
flutter pub get
flutter build web --release --web-renderer canvaskit
