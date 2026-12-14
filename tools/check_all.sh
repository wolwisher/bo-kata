#!/usr/bin/env bash
# Runs every offline check. Usage: tools/check_all.sh [TOOLS_DIR]
# TOOLS_DIR holds rojo, luau and luau-lsp (+ globalTypes.d.luau); defaults to whatever is on PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
T="${1:-}"
bin() { if [ -n "$T" ]; then echo "$T/$1"; else echo "$1"; fi; }
fail=0
step() { echo "== $1"; shift; if ! "$@"; then echo "FAILED: $1"; fail=1; fi; }

step "generate city" python3 tools/gen_city.py
step "generate menus" python3 tools/gen_menus.py
step "build place" "$(bin rojo)" build default.project.json -o BoKata.rbxlx
step "fix positions" python3 tools/fix_positions.py BoKata.rbxlx
step "sourcemap" "$(bin rojo)" sourcemap default.project.json -o sourcemap.json
if [ -n "$T" ] && [ -f "$T/globalTypes.d.luau" ]; then
	echo "== type check"
	out=$("$(bin luau-lsp)" analyze --sourcemap=sourcemap.json --definitions="$T/globalTypes.d.luau" \
		--ignore="**/Vendor/**" src 2>&1 | grep -v -e INFO -e WARN || true)
	if [ -n "$out" ]; then echo "$out"; echo "FAILED: type check"; fail=1; else echo "clean"; fi
fi
step "unit tests" "$(bin luau)" tests/run.luau
step "config tests" python3 tools/test_config.py "$(bin luau)"
step "UI" python3 tools/check_ui.py
step "names" python3 tools/check_names.py
if [ $fail -ne 0 ]; then echo "SOME CHECKS FAILED"; exit 1; fi
echo "ALL CHECKS PASSED"
