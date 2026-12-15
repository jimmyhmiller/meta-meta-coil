#!/bin/sh
# Use a private build directory. The standalone suite only needs this
# checkout. The integration run also needs its two sibling packages.
set -eu
case "${1:-}" in
  ""|--integration) ;;
  *) echo "Usage: $0 [--integration]" >&2; exit 2 ;;
esac
compiler=$(command -v "${COIL:-coil}") || { echo 'Set COIL to an installed compiler' >&2; exit 2; }
case "$compiler" in /*) ;; *) compiler="$PWD/$compiler" ;; esac
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
cd "$root"
mkdir -p build
work=$(mktemp -d "$root/build/check.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

"$compiler" --version
(
  mkdir -p "$work/quick/src"
  cat >"$work/quick/Coil.toml" <<'MANIFEST'
[package]
name = "myapp"
source-roots = ["src"]
[dependencies]
interop = { path = "../../.." }
MANIFEST
  awk '/^```coil$/ {copy=1; next} /^```$/ {copy=0} copy' README.md >"$work/quick/src/rules.coil"
  cd "$work/quick"
  grep -F '(meta/register-checker inspect)' src/rules.coil >/dev/null
  "$compiler" check src/rules.coil
  echo 'README example OK'
)
sh tests/check.sh "$compiler" "$work/log"
(
  cd examples/basics
  "$compiler" check src/main.coil >"$work/log" 2>&1 || { cat "$work/log"; exit 1; }
  grep -F "found the project's entry module" "$work/log" >/dev/null || { cat "$work/log"; exit 1; }
  echo 'basics OK'
)
(
  cd tests
  "$compiler" build src/session.coil -o "$work/session" --emit-state "$work/session.state"
  "$work/session" "$work/session.state"
)
if [ "${1:-}" = --integration ]; then
  sh tests/integration.sh "$compiler" "$work"
fi
echo 'All checks passed.'
