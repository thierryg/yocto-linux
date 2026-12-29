#!/bin/sh
# Lab 13: run testimage and check the results of the custom tests.
# Run it in the build directory, with the build environment loaded.
set -eu

command -v bitbake >/dev/null || { echo "FAIL: load the build environment first"; exit 1; }

log=$(mktemp)
trap 'rm -f "$log"' EXIT

results=$(bitbake-getvar --value LOG_DIR | tail -n 1)/oeqa/testresults.json
rm -f "$results"

if ! bitbake -c testimage training-image >"$log" 2>&1; then
    tail -n 40 "$log"
    echo "FAIL: testimage reported an error"
    exit 1
fi
[ -f "$results" ] || { echo "FAIL: $results was not written"; exit 1; }

python3 - "$results" <<'EOF'
import json
import sys

expected = ("test_default_greeting", "test_named_greeting", "test_library_from_libdir")
status = {}
for run in json.load(open(sys.argv[1])).values():
    for name, result in run["result"].items():
        status[name] = result["status"]

failed = False
for test in expected:
    name = "training_hello.TrainingHelloTest." + test
    value = status.get(name, "not run")
    good = value == "PASSED"
    failed |= not good
    print("%s: %s: %s" % ("PASS" if good else "FAIL", test, value))
sys.exit(1 if failed else 0)
EOF
