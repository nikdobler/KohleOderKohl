#!/bin/sh
# Fuehrt alle Testsuiten in vier parallelen Teilen aus. Exit-Code 1, sobald ein Teil fehlschlaegt.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot_4.8.app/Contents/MacOS/Godot}"
pids=""
for i in 0 1 2 3; do
	"$GODOT" --headless --path . --script res://tests/test_runner.gd -- "$i/4" > "${TMPDIR:-/tmp}/kuk_tests_$i.log" 2>&1 &
	pids="$pids $!"
done
status=0
for pid in $pids; do wait "$pid" || status=1; done
for i in 0 1 2 3; do grep -E "^FAIL|^ERROR|SCRIPT ERROR|bestanden|Fehler\." "${TMPDIR:-/tmp}/kuk_tests_$i.log"; done
exit $status
