#!/usr/bin/env bash
# Run every headless test suite and report a single result.
#
# Exit codes:
#   0  all suites reported no failures and no setup errors
#   1  at least one suite failed or reported a setup error
#   2  the test environment itself is broken (Godot missing, import failed)
#
# Two details that are easy to get wrong:
# - HOME is redirected to a throwaway directory. Godot writes user://logs on
#   startup and segfaults when that path is unwritable, which looks like a
#   crash in the game rather than an environment problem.
# - --import runs first, so a fresh clone with no .godot/ cache works too.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-godot}"

if ! command -v "$GODOT" >/dev/null 2>&1; then
	echo "error: '$GODOT' not found in PATH" >&2
	exit 2
fi

HOME_DIR="$(mktemp -d)"
export HOME="$HOME_DIR"

cleanup() { rm -rf "$HOME_DIR"; }
trap cleanup EXIT

cd "$ROOT" || exit 2

echo "== importing project =="
if ! "$GODOT" --headless --path . --import >/dev/null 2>&1; then
	echo "error: project import failed" >&2
	exit 2
fi

mapfile -t suites < <(find . -type f -path '*/tests/test_*.gd' -not -path './.godot/*' -not -path '*/tests/lib/*' | sed 's#^\./##' | sort)
total_pass=0
total_fail=0
total_known=0
failed_suites=()

for suite in "${suites[@]}"; do
	[ -e "$suite" ] || continue
	output="$("$GODOT" --headless --path . --script "$suite" 2>&1)"
	status=$?
	echo "$output" | grep -E '^(==|  (PASS|FAIL|KNOWN|SETUP))' || true

	summary="$(echo "$output" | grep -E '^\[.*\] [0-9]+ passed' | tail -1)"
	echo "$summary"

	# Accumulate counts from the summary line, if the suite printed one.
	if [[ "$summary" =~ ([0-9]+)\ passed,\ ([0-9]+)\ failed,\ ([0-9]+)\ known ]]; then
		total_pass=$((total_pass + BASH_REMATCH[1]))
		total_fail=$((total_fail + BASH_REMATCH[2]))
		total_known=$((total_known + BASH_REMATCH[3]))
	fi

	if [ "$status" -ne 0 ]; then
		failed_suites+=("$suite")
	fi
done

echo ""
echo "================================"
echo " TOTAL: $total_pass passed, $total_fail failed, $total_known known fail"
if [ ${#failed_suites[@]} -gt 0 ]; then
	echo " FAILED SUITES: ${failed_suites[*]}"
	echo "================================"
	exit 1
fi
if [ "$total_fail" -ne 0 ]; then
	echo "================================"
	exit 1
fi
echo " ALL SUITES GREEN"
echo "================================"
exit 0
