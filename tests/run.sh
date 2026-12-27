#!/bin/bash
# Runs every test case, JOBS at a time (6 if not set). Pass case names to run only those.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
cases=("$@")
[ ${#cases[@]} -eq 0 ] && cases=($(sed -n 's/^func case_\([a-z0-9_]*\).*/\1/p' tests/test_*.gd))
"$GODOT" --headless --path . --import >/dev/null 2>&1
out=$(mktemp -d)
printf '%s\n' "${cases[@]}" | xargs -P "${JOBS:-6}" -I{} sh -c \
  'perl -e "alarm 110; exec @ARGV" "$1" --headless --path . --fixed-fps 60 -s "$(grep -l "^func case_$2()" tests/test_*.gd)" -- "$2" >"$3/$2" 2>&1; echo $? >"$3/$2.code"' _ "$GODOT" {} "$out"
bad=0
for c in "${cases[@]}"; do
  grep -vE '^Godot Engine|^$' "$out/$c"
  # A script error counts as a failure even if every check passed.
  if [ "$(cat "$out/$c.code")" != 0 ] || grep -q 'ERROR' "$out/$c"; then bad=$((bad + 1)); fi
done
rm -rf "$out"
echo "${#cases[@]} cases, $bad failed"
[ $bad -eq 0 ]
