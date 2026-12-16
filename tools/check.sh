#!/usr/bin/env bash
# Runs the sim tests and boots the game headless, printing any errors or warnings.
# Exits non-zero if a test fails or Godot reports an error or warning.
set -uo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
status=0

echo "== sim tests"
"$GODOT" --headless --path . --debug --script res://tests/test_game.gd < /dev/null 2>&1 | tee /tmp/tribes-test.log
[ "${PIPESTATUS[0]}" -eq 0 ] || status=1

echo "== autoplay balance (informational)"
"$GODOT" --headless --path . --debug --script res://tests/test_autoplay.gd < /dev/null 2>&1 | tee /tmp/tribes-autoplay.log

echo "== scene playthrough (all views, two full runs)"
"$GODOT" --headless --path . --debug --script res://tests/test_scene.gd < /dev/null > /tmp/tribes-boot.log 2>&1
grep -q "scene run 2 ended" /tmp/tribes-boot.log || { echo "scene playthrough did not finish"; status=1; }

# --debug is what makes Godot print GDScript warnings on the command line.
if grep -E "ERROR|WARNING" -A2 /tmp/tribes-test.log /tmp/tribes-autoplay.log /tmp/tribes-boot.log; then
	status=1
else
	echo "no errors or warnings"
fi
exit $status
