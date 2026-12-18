#!/bin/sh
# Every check, then the sim: sh Tests/run.sh. Each runs under limits (60 s, 1 GB), so a runaway can't take the
# machine; one line each, a failure's last lines under it. Exits non-zero if anything failed. The sim's bags depend on
# its seed modulo 3 and 4, so seeds 1 to 12 cover every setup.
cd "$(dirname "$0")/.." || exit 1
status=0

run() {
	name=$1
	shift
	out=$( (ulimit -v 1000000; timeout 60 "$@") 2>&1 )
	if [ $? -eq 0 ]; then
		echo "ok    $name"
	else
		echo "FAIL  $name"
		echo "$out" | tail -5 | sed 's/^/      /'
		status=1
	fi
}

run globals sh Tests/check_globals.sh
for t in files text parens resolve rules ranking setup autosort custom; do
	run "$t" lua "Tests/${t}_check.lua"
done
for seed in 1 2 3 4 5 6 7 8 9 10 11 12; do
	run "sim $seed" lua Tests/sim.lua "$seed"
done
exit $status
