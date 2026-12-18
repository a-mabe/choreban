#!/bin/sh
# Builds Choreban for running at home: the server binary plus the Flutter
# web build it serves. See docs/deployment.md.
#
#   scripts/build.sh [OUT_DIR]        (default OUT_DIR: dist)
#
# Produces:
#   OUT_DIR/choreban   the server binary (pure Go, no cgo)
#   OUT_DIR/web/       the Flutter web build, if there is one
#
# Steps:
#   1. If app/ is a Flutter project and `flutter` is installed, run
#      `flutter build web --release` in app/ (skip with CHOREBAN_SKIP_FLUTTER=1).
#   2. Build the server binary. Set GOOS/GOARCH to build for another machine,
#      e.g. GOOS=linux GOARCH=arm64 for a Raspberry Pi.
#   3. Copy the web build (CHOREBAN_WEB_BUILD, default app/build/web) into
#      OUT_DIR/web, if present.
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-dist}
mkdir -p "$out"
out=$(cd "$out" && pwd)
web_build=${CHOREBAN_WEB_BUILD:-$repo/app/build/web}

if [ "${CHOREBAN_SKIP_FLUTTER:-}" != 1 ] && [ -f "$repo/app/pubspec.yaml" ]; then
	if command -v flutter >/dev/null 2>&1; then
		echo "Building the Flutter web app..."
		(cd "$repo/app" && flutter build web --release)
	else
		echo "warning: flutter not found; using the existing web build, if any" >&2
	fi
fi

echo "Building the server..."
(cd "$repo/server" && CGO_ENABLED=0 go build -trimpath -o "$out/choreban" ./cmd/choreban)

rm -rf "$out/web"
if [ -d "$web_build" ]; then
	cp -R "$web_build" "$out/web"
	echo "Built $out/choreban and $out/web"
else
	echo "warning: no web build at $web_build; the server will show a placeholder page" >&2
	echo "Built $out/choreban (no web build)"
fi
