#!/usr/bin/env bash
set -euo pipefail

cd mobile
flutter build web --release --web-renderer canvaskit
