#!/usr/bin/env bash
# Runs the test suites at the same time, each in its own headless Godot.
#   GODOT=/path/to/godot tools/run_tests.sh [suite ...]
# Suites: chart roles judge link input menus calibration fuzz lesson playthrough playthrough2 playthrough3 scenes board feedback fulllesson fullsong fullsong2 fullsong3 keys pads keys2 pads2
#         shared sharedfights sharedfights2 sharedfights3 online onlinewaits onlinemenus twogames twogames2 twogames3 twogames4
#         twogameslong (a whole song played twice at once, takes minutes: only runs if you name it)
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
[ -d .godot/imported ] || "$GODOT" --headless --path . --import >/dev/null 2>&1   # a fresh clone
suites=("$@")
[ ${#suites[@]} -eq 0 ] && suites=(chart roles judge link input menus calibration fuzz lesson playthrough playthrough2 playthrough3 scenes board feedback fulllesson fullsong fullsong2 fullsong3 keys pads keys2 pads2
	shared sharedfights sharedfights2 sharedfights3 online onlinewaits onlinemenus twogames twogames2 twogames3 twogames4)

logs=$(mktemp -d)
failed=0

# Runs these suites at the same time and prints what they said.
run() {
	local suite pids=()
	for suite in "$@"; do
		"$GODOT" --headless --path . res://tests/test_runner.tscn -- "$suite" >"$logs/$suite" 2>&1 &
		pids+=($!)
	done
	for suite in "$@"; do
		wait "${pids[0]}" || failed=1
		pids=("${pids[@]:1}")
		grep -qE '^(SCRIPT )?ERROR' "$logs/$suite" && failed=1
		grep -q '^ALL PASSED' "$logs/$suite" || failed=1  # a run that said nothing didn't pass
		grep -vE '^(Godot Engine|ALL PASSED|[0-9]+ FAILED|[[:space:]]*$)' "$logs/$suite"
	done
}

# The two-game suites play in real time, so they wait until the computer has nothing else to do.
quick=()
real_time=()
for suite in "${suites[@]}"; do
	case $suite in twogames*) real_time+=("$suite") ;; *) quick+=("$suite") ;; esac
done
run "${quick[@]}"
run "${real_time[@]}"
rm -rf "$logs"
[ $failed -eq 0 ] && echo "ALL SUITES PASSED" || echo "SOME TESTS FAILED"
exit $failed
