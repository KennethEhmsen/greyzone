#!/usr/bin/env bash
# Runs every headless test in tests/ (each *_test.gd in its own Godot) and
# prints a summary. Used by .github/workflows/tests.yml and by hand:
#   tools/run_tests.sh              # all tests, 2 at a time
#   JOBS=4 tools/run_tests.sh       # more at a time (coop/river can flake above 2)
#   tools/run_tests.sh city_test    # just these
# Needs `godot` (4.8) on PATH, the Rust extension built (cargo build in rust/)
# and one `godot --headless --import` first.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
JOBS="${JOBS:-2}"
TIMEOUT="${TEST_TIMEOUT:-900}"
LOGS="${LOGS:-test-logs}"
mkdir -p "$LOGS"

if [ $# -gt 0 ]; then
	tests=()
	for t in "$@"; do tests+=("tests/${t%.gd}.gd"); done
else
	mapfile -t tests < <(ls tests/*_test.gd)
fi

run_one() {
	local t="$1" name start rc
	name=$(basename "$t" .gd)
	start=$(date +%s)
	timeout "$TIMEOUT" "$GODOT" --headless --path . -s "$t" >"$LOGS/$name.log" 2>&1
	rc=$?
	echo "$rc $(( $(date +%s) - start )) $name" >"$LOGS/$name.result"
}
export -f run_one
export GODOT TIMEOUT LOGS
[ "$JOBS" -gt 1 ] && export GZ_PARALLEL=1

printf '%s\n' "${tests[@]}" | xargs -P "$JOBS" -I{} bash -c 'run_one {}'

failed=0
echo
echo "Test results:"
for t in "${tests[@]}"; do
	name=$(basename "$t" .gd)
	read -r rc secs _ <"$LOGS/$name.result"
	if [ "$rc" = 0 ]; then
		echo "  PASS  $name (${secs}s)"
	else
		failed=$((failed + 1))
		why="exit $rc"; [ "$rc" = 124 ] && why="timed out"
		echo "  FAIL  $name ($why, ${secs}s)"
		grep -E "^FAIL|SCRIPT ERROR|Parse Error" "$LOGS/$name.log" | head -15 | sed 's/^/        /'
	fi
done
echo
echo "${#tests[@]} test files, $failed failed. Full logs in $LOGS/"
[ "$failed" = 0 ]
