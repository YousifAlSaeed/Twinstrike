#!/usr/bin/env bash
# Runs every test suite at the same time, each in its own headless Godot.
#   GODOT=/path/to/godot tools/run_tests.sh [suite ...]
# Suites: chart roles judge link input menus calibration fuzz lesson playthrough playthrough2 playthrough3 scenes feedback fulllesson fullsong fullsong2 fullsong3 keys pads
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
[ -d .godot/imported ] || "$GODOT" --headless --path . --import >/dev/null 2>&1   # a fresh clone
suites=("$@")
[ ${#suites[@]} -eq 0 ] && suites=(chart roles judge link input menus calibration fuzz lesson playthrough playthrough2 playthrough3 scenes feedback fulllesson fullsong fullsong2 fullsong3 keys pads)

logs=$(mktemp -d)
pids=()
for suite in "${suites[@]}"; do
	"$GODOT" --headless --path . res://tests/test_runner.tscn -- "$suite" >"$logs/$suite" 2>&1 &
	pids+=($!)
done

failed=0
for i in "${!suites[@]}"; do
	wait "${pids[$i]}" || failed=1
	grep -qE '^(SCRIPT )?ERROR' "$logs/${suites[$i]}" && failed=1
	grep -q '^ALL PASSED' "$logs/${suites[$i]}" || failed=1  # a run that said nothing didn't pass
	grep -vE '^(Godot Engine|ALL PASSED|[0-9]+ FAILED|[[:space:]]*$)' "$logs/${suites[$i]}"
done
rm -rf "$logs"
[ $failed -eq 0 ] && echo "ALL SUITES PASSED" || echo "SOME TESTS FAILED"
exit $failed
