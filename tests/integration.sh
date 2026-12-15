#!/bin/sh
# Called by test.sh. The scratch copy has the same relative dependencies
# as the real demo. Every edit below is confined to that copy.
set -eu
compiler=$1
work=$2
for dependency in coil-live safe-coil; do
  if [ ! -f "../$dependency/Coil.toml" ]; then
    echo "Integration tests require ../$dependency" >&2
    exit 2
  fi
done
src="$PWD/examples/live-safe"
cp "$src/Coil.toml" "$work/"
cp -R "$src/src" "$work/"
cd "$work"
require() {
  if ! grep -F "$2" "$1" >/dev/null; then
    echo "Expected $2 in $1" >&2
    cat "$1" >&2
    exit 1
  fi
}
refuse() {
  name=$1
  message=$2
  shift 2
  result=0
  "$compiler" "$@" >log 2>&1 || result=$?
  if [ "$result" -ne 1 ]; then
    echo "$name should fail with a diagnostic, got $result" >&2
    cat log >&2
    exit 1
  fi
  require log "$message"
  echo "integration/$name OK"
}

"$compiler" check src/main.coil --lint-param demo.describe=yes >log 2>&1 || { cat log; exit 1; }
require log '(view Surface safe.ownership)'
require log '(functions Functions calls)'
require log '(platform Opaque safe.ownership)'
echo 'integration/graph OK'
# A static description is usable without loading or running Live. DOT is
# just text here, so Graphviz is optional for this test.
"$compiler" build src/inspect.coil -o inspect
./inspect live >log
require log 'source live.publication (at before-expand) (owns live.program live.selection)'
require log 'reads  (Surface one Modules) from view [pinned]'
require log 'check safe.ownership (at checked)'
./inspect counter dot >log
require log '"counter" -> "review" [label="Implementations"'
require log '"view" -> "safe.ownership" [label="Surface"'
if grep -F 'live.publication' log >/dev/null; then
  echo 'unexpected Live registration in the counter plan' >&2
  exit 1
fi
echo 'integration/inspection OK'

"$compiler" build src/main.coil -o live-app --emit-state live.state
./live-app live.state >live.log 2>&1 || { cat live.log; exit 1; }
awk '/^[0-9]+%$/ || /^Progress / { print }' live.log >actual
cat >expected <<'OUTPUT'
75%
80%
Progress 80/100
Progress 80/100
Progress 85/100
Progress 90/100
OUTPUT
diff -u expected actual
awk '/^warning: candidate generation / { print $NF }' live.log >actual
printf '%s\n' 2 3 4 4 4 4 4 5 >expected
diff -u expected actual
require live.log 'demo: output belongs in the host'
require live.log 'demo: platform did not grant demo.host.trace!'
require live.log '[S0601]: a linear'
require live.log '[S0505]: this is private'
require live.log 'demo: expected one same-signature body edit'
require live.log 'live/only is part of the initial program'
require live.log '<jit>'
echo 'integration/app and host edits, rejections and recovery OK'

"$compiler" build src/counted.coil -o counted --emit-state counted.state
./counted >actual
printf '75%%\nMeter counted 1 call\n' >expected
diff -u expected actual
echo 'integration/counter OK'

# The same project checks run in each build. The counter wraps run but
# leaves percent alone, so include failures in both functions.
check_policy() {
  refuse "direct/$1" "$2" check src/main.coil
  require log 'app.coil:'
  refuse "live/$1" "$2" build src/main.coil -o bad --emit-state bad.state
  require log 'app.coil:'
  refuse "counter/$1" "$2" build src/counted.coil -o bad --emit-state bad.state
  require log 'app.coil:'
}
sed 's/(progress inherent\$demo.host.Progress\$report!)//' "$src/src/grants.coil" >src/grants.coil
check_policy denied 'demo: platform did not grant inherent$demo.host.Progress$report!'
cp "$src/src/grants.coil" src/
sed 's/^  75)$/  (trace! 75))/' "$src/src/app.coil" >src/app.coil
check_policy not-granted 'demo: platform did not grant demo.host.trace!'
# The same call must work once the project actually grants it. Neither
# the checker nor the transform needs to know about this new permission.
sed 's/(Grants (progress /(Grants (diagnostics demo.host.trace!) (progress /' "$src/src/grants.coil" >src/grants.coil
"$compiler" build src/counted.coil -o granted --emit-state granted.state
./granted >actual
printf 'trace 75\n75%%\nMeter counted 1 call\n' >expected
diff -u expected actual
echo 'integration/new grant OK'
cp "$src/src/grants.coil" src/
sed 's/^  75)$/  (println "no") 75)/' "$src/src/app.coil" >src/app.coil
check_policy direct-output 'demo: output belongs in the host'
sed 's/(Progress::report! p/(Ticket :value 90) (Progress::report! p/' "$src/src/app.coil" >src/app.coil
check_policy linear '[S0601]: a linear'
sed 's/(Progress::report! p/(Progress::report! (Progress)/' "$src/src/app.coil" >src/app.coil
check_policy private '[S0505]: this is private'
cp "$src/src/app.coil" src/
sed 's/(live\/only demo.app demo.host)/(live\/only demo.app demo.unknown)/' "$src/src/main.coil" >src/main.coil
refuse unknown-module 'live/only: unknown module' build src/main.coil -o bad --emit-state bad.state
sed 's/(live\/only demo.app demo.host)/(live\/only demo.app demo.app)/' "$src/src/main.coil" >src/main.coil
refuse duplicate-module 'live/only: duplicate module' build src/main.coil -o bad --emit-state bad.state
sed 's/(live\/only demo.app demo.host)/(live\/only demo.app live.interop)/' "$src/src/main.coil" >src/main.coil
refuse ineligible-module 'live/only: module is not editable' build src/main.coil -o bad --emit-state bad.state
sed 's/(live\/only demo.app demo.host)/(live\/only)/' "$src/src/main.coil" >src/main.coil
refuse empty-selection 'live/only expects at least one module' build src/main.coil -o bad --emit-state bad.state
cp "$src/src/main.coil" src/
sed 's/(demo\.host\.Progress)/(demo.host.Unknown)/' "$src/src/grants.coil" >src/grants.coil
refuse unknown-opaque 'error[S0509]: expected a qualified struct or function in Opaque' check src/main.coil
cp "$src/src/grants.coil" src/
sed 's/(Scope ~@/(Scope (demo.missing) ~@/' "$src/src/policy.coil" >src/policy.coil
refuse unknown-scope 'error[S0508]: module missing from the checked surface' check src/main.coil
