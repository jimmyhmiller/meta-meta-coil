#!/bin/sh
set -eu
compiler=$1
log=$2
cd "$(dirname "$0")"
check_case() {
  file=$1
  name=$2
  status=$3
  message=$4
  observed=0
  "$compiler" check "src/$file.coil" --lint-param "test.case=$name" >"$log" 2>&1 || observed=$?
  if [ "$observed" -ne "$status" ] || ! grep -F "$message" "$log" > /dev/null; then
    echo "Unexpected result for $file $name (exit $observed)" >&2
    cat "$log" >&2
    exit 1
  fi
  echo "$file/$name OK"
}
check_case fixture plan 0 "source then add then confirm"
check_case fixture claim 1 "SessionState claimed by lower and profile"
check_case fixture good 0 'contract check observed 42'
check_case fixture identity 0 'two distinct keys named same'
check_case fixture duplicate 1 'multiple writers for Seed'
check_case fixture duplicate-name 1 'duplicate pass source'
check_case fixture malformed 1 'expected a pass, source or check'
check_case fixture preflight 1 'Bad expected Text'
check_case fixture compiler 1 'multiple writers for Program'
check_case fixture bad-port 1 'repeated port Mode'
check_case fixture unbound 1 'confirm needs Answer with no writer'
check_case fixture conflict 1 'needs (Seed one Text) but source provides (Seed one Int)'
check_case fixture cycle 1 'cycle blocks'
check_case fixture pin 1 'required writer for Seed is someone-else'
check_case fixture missing-result 1 'missing output Seed'
check_case fixture extra-result 1 'undeclared output from source'
check_case fixture repeated-result 1 'repeated output from source'
check_case fixture bad-value 1 'Seed expected Int'
check_case fixture bad-row 1 'wrong row shape for Seed'
check_case fixture bad-count 1 'wrong row count for Seed'
check_case fixture bad-read 1 'unavailable input Program'
check_case fixture bad-key 1 'duplicate key in Seed'
check_case fixture bad-optional 1 'wrong row count for Seed'
check_case fixture bad-sort 1 'unknown sort Unknown'
check_case mapping chain 0 'chain ends at c and keeps the implementation'
check_case mapping cyclic 1 'cyclic body mapping'
check_case mapping unresolved 1 'no dependency facts for tests.mapping.unknown'
check_case mapping wrong-entry 1 'no matching definition to omit'
check_case mapping repeat-entry 1 'duplicate omission'
check_case mapping hidden 1 'cannot omit implementation'
check_case wiring ok 0 'two increments produced 42'
check_case wiring typo 1 'no port In on increment'
check_case wiring repeat 1 'repeated connection for Input'
check_case wiring bad-link 1 'a connection is (local-name project-name)'
check_case phases wrong-phase 1 'Sources must come from an earlier phase'
check_case phases same-phase 1 'Sources must come from an earlier phase'
check_case phases bad-output 1 'transform needs output (Size one Modules)'
check_case phases bad-export 1 'transform needs output (Size one Name)'
check_case phases no-session 1 'cross-phase publications require'
check_case phases pin 1 'repeated writer pin'
check_case phases bad-spec 1 'expected a pass, source or check'
check_case phases bad-data 1 'Foo expected Modules'
check_case phases diagonal 1 'repeated port Forms'
check_case phases explain 0 'compiler feeds Program to edit'
check_case phases too-soon 1 'typed cannot run at before-expand'
check_case phases too-late 1 'raw cannot run at checked'
check_case phases duplicate-at 1 'invalid or repeated clause'
check_case phases bad-at 1 'unknown phase gone'
check_case phases duplicate-phase 1 'repeated phase'
check_case phases dropped-claim 1 'missing transform claim for counter'
check_case phases shared-claim 1 'transform and input both claim counter'
check_case phases repeat-source 1 'cannot reuse an input publication name'
check_case graph large 0 'scheduled 256 passes, 255 edges from declarations alone'
check_case graph malformed 1 'expected a list of declarations'
check_case graph empty 0 'empty graph OK'
check_case graph self 1 'loop needs Name from loop'
check_case graph no-source 1 'needs Empty with no writer'
check_case graph repeat-claim 1 'repeated resource slot'
check_case graph reserved 1 'compiler is reserved'
check_case graph invalid-key 1 'a map key must be a Binding, Name or Module'
