#!/bin/bash
# Bots play full runs. Prints each game as it ends, then a summary.
# Usage: tests/balance.sh [runs per strategy] [strategy ...]
#        FIRST=11 starts at land 11.  JOBS=6 games at once.  LIMIT=100 seconds per game.
cd "$(dirname "$0")/.." || exit 1
export GODOT="${GODOT:-godot}" LIMIT="${LIMIT:-100}"
runs="${1:-6}"; shift
first="${FIRST:-1}"
strategies=("$@")
[ ${#strategies[@]} -eq 0 ] && strategies=(idle grower settler rusher guided)
"$GODOT" --headless --path . --import >/dev/null 2>&1
# Each game stops itself at the limit, so nothing keeps running if this script is stopped.
play() {
	out=$(perl -e 'alarm shift; exec @ARGV' "$LIMIT" "$GODOT" --headless --path . --fixed-fps 60 -s tests/balance.gd -- "$1" "$2" 2>&1 | grep -E "WIN|LOSS|TIME|SCRIPT ERROR|at: .*res://" | sort | uniq -c | sort -rn | sed 's/^ *[0-9]* //' | head -5)
	echo "${out:-$1 TIMEOUT land=$2}"
}
export -f play
for i in $(seq "$first" $((first + runs - 1))); do for s in "${strategies[@]}"; do echo "$s $i"; done; done |
	xargs -P "${JOBS:-6}" -L 1 bash -c 'play "$0" "$1"' | tee "${VERBOSE:-/dev/null}" /dev/stderr |
	awk '/ (WIN|LOSS|TIME) / { n[$1]++; if ($2=="WIN") w[$1]++; for (i=3;i<=NF;i++) { split($i,kv,"="); t[$1 kv[1]]+=kv[2] } }
	     END { printf "%-8s %7s %6s %7s %6s %6s %8s\n","strategy","wins","raids","people","lost","fires","minutes";
	           for (s in n) printf "%-8s %3d/%-3d %6.1f %7.1f %6.1f %6.1f %8.1f\n", s, w[s], n[s], t[s "raids"]/n[s], t[s "people"]/n[s], t[s "lost"]/n[s], t[s "fires"]/n[s], t[s "minutes"]/n[s] }'
