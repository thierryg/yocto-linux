#!/bin/sh
# Lab 2: compare the predictions with the values computed by BitBake.
# Run it in the build directory, with the build environment loaded.
# Usage: verify.sh [predictions file]
set -eu

file=${1:-predictions.txt}
command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }
[ -f "$file" ] || { echo "FAIL: $file not found"; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Print the P variables of one recipe as NAME=value.
values() {
    sed -n 's/^\(P[0-9][0-9]\)="\(.*\)"$/\1=\2/p' "$work/$1" | sed 's/\\\$/$/g'
}
squeeze() { sed 's/[[:space:]][[:space:]]*/ /g; s/= /=/; s/ $//'; }

for recipe in predict predict-native; do
    bitbake -e "$recipe" > "$work/$recipe" ||
        { echo "FAIL: BitBake cannot parse $recipe"; exit 1; }
done
{
    values predict
    values predict-native | sed -n 's/^P21=/P21-native=/p'
} | squeeze > "$work/actual"

status=0
total=0
right=0
grep '^P[0-9]' "$file" | squeeze > "$work/predicted"
while IFS= read -r line; do
    name=${line%%=*}
    total=$((total + 1))
    if grep -qxF -- "$line" "$work/actual"; then
        right=$((right + 1))
        echo "PASS: $name"
    else
        echo "FAIL: $name, see: bitbake-getvar -r predict ${name%-native}"
        status=1
    fi
done < "$work/predicted"

if [ "$total" -ne 23 ]; then
    echo "FAIL: $total predictions found, 23 expected"
    status=1
fi
echo "$right of $total predictions are correct"
exit $status
