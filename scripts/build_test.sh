#!/bin/sh
# Tests scripts/build.sh end to end: build into a temp directory with a fake
# Flutter web build, start the binary it produced, and check over HTTP that
# it serves the web build at "/" and the API under /api.
# Run from anywhere: scripts/build_test.sh
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
pid=""
cleanup() {
	[ -n "$pid" ] && kill "$pid" 2>/dev/null || true
	rm -rf "$work"
}
trap cleanup EXIT INT TERM

fail() { echo "FAIL: $*" >&2; exit 1; }

# A fake Flutter web build stands in for app/build/web.
mkdir -p "$work/webbuild/assets"
echo '<html>fake choreban web build</html>' >"$work/webbuild/index.html"
echo 'asset' >"$work/webbuild/assets/a.txt"

# Build with the fake web build, skipping the Flutter step.
CHOREBAN_SKIP_FLUTTER=1 CHOREBAN_WEB_BUILD="$work/webbuild" \
	"$repo/scripts/build.sh" "$work/dist" >/dev/null || fail "build.sh exited non-zero"

[ -x "$work/dist/choreban" ] || fail "dist/choreban is missing or not executable"
[ -f "$work/dist/web/index.html" ] || fail "dist/web/index.html is missing"
[ -f "$work/dist/web/assets/a.txt" ] || fail "dist/web/assets/a.txt is missing"

# Run the built binary the way the service does and check what it serves.
port=$(( 20000 + $$ % 20000 ))
CHOREBAN_ADDR="127.0.0.1:$port" CHOREBAN_DB="$work/choreban.db" \
	CHOREBAN_WEB="$work/dist/web" CHOREBAN_TIMEZONE=America/New_York \
	"$work/dist/choreban" 2>"$work/server.log" &
pid=$!

i=0
until curl -fsS "http://127.0.0.1:$port/api/health" >/dev/null 2>&1; do
	i=$((i + 1))
	[ "$i" -lt 50 ] || { cat "$work/server.log" >&2; fail "server did not start"; }
	sleep 0.1
done

body=$(curl -fsS "http://127.0.0.1:$port/")
[ "$body" = '<html>fake choreban web build</html>' ] || fail "GET / returned $body, want the web build's index.html"
health=$(curl -fsS "http://127.0.0.1:$port/api/health")
case "$health" in *'"ok"'*) ;; *) fail "GET /api/health returned $health" ;; esac
[ -f "$work/choreban.db" ] || fail "SQLite file was not created at CHOREBAN_DB"

# Without a web build, the build still succeeds and leaves no web directory.
CHOREBAN_SKIP_FLUTTER=1 CHOREBAN_WEB_BUILD="$work/no-such-build" \
	"$repo/scripts/build.sh" "$work/dist2" >/dev/null 2>&1 || fail "build.sh without a web build exited non-zero"
[ -x "$work/dist2/choreban" ] || fail "dist2/choreban is missing"
[ ! -e "$work/dist2/web" ] || fail "dist2/web exists without a web build"

echo "PASS: build.sh"
