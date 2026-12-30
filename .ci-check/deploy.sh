# Runs the reported project against a local server, on the old and the new code.
set -u
ROOT=$PWD
export PATH="$ROOT/.venv/bin:$PATH" PREFECT_API_URL=http://127.0.0.1:4200/api NO_COLOR=1 COLUMNS=200
prefect server start > /tmp/server.log 2>&1 &
for _ in $(seq 60); do curl -sf $PREFECT_API_URL/health > /dev/null && break; sleep 1; done
prefect work-pool create process-pool --type process > /dev/null
cd "$ROOT/.ci-check/project"

git -C "$ROOT" fetch -q --depth 1 origin "$BASE_SHA"
git -C "$ROOT" checkout -q "$BASE_SHA" -- src/prefect/flows.py
echo "=== OLD CODE: deploy"
prefect --no-prompt deploy --all > /tmp/old.log 2>&1; old=$?
tail -5 /tmp/old.log; echo "exit code: $old"

git -C "$ROOT" checkout -q HEAD -- src/prefect/flows.py
echo "=== NEW CODE: deploy"
prefect --no-prompt deploy --all > /tmp/new.log 2>&1; new=$?
tail -25 /tmp/new.log; echo "exit code: $new"
prefect deployment ls

echo "=== NEW CODE: run without the dependency"
prefect deployment run test_flow/test-deployment > /dev/null
timeout 90 prefect worker start --pool process-pool --run-once > /tmp/run1.log 2>&1
grep -E "ModuleNotFoundError|Crashed|Failed|Completed" /tmp/run1.log | tail -5
prefect flow-run ls

echo "=== NEW CODE: run with the dependency"
echo 'unknown_import = "dependency is here"' > unknown_module.py
prefect deployment run test_flow/test-deployment > /dev/null
timeout 90 prefect worker start --pool process-pool --run-once > /tmp/run2.log 2>&1
grep -E "hook|Completed|Error" /tmp/run2.log | tail -8
prefect flow-run ls
kill %1
test "$old" != 0 && test "$new" = 0
