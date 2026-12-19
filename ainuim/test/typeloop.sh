#!/bin/bash
# typeloop.sh PORT MODE-ID OUTFILE strings...: for each string: select all + delete, type it and a space through QMP key events, select all + copy, read the pasteboard over ssh
PORT=$1; MODE=$2; OUT=$3; shift 3
Q="bash /home/alxb421/.pear/wip/triage8/qmp.sh"
S="ssh -p $PORT -i /home/alxb421/fbsd-vm/id_ed25519 -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR macvm"
key() { local ks=""; for k in "$@"; do ks="$ks{\"type\":\"qcode\",\"data\":\"$k\"},"; done; echo "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[${ks%,}]}}"; }
$S "/tmp/sel2 $MODE" > /dev/null 2>&1
: > $OUT
for T in "$@"; do
  $Q "$(key meta_l a)" "$(key delete)" > /dev/null; sleep 0.5
  cmds=(); for ((i=0;i<${#T};i++)); do c="${T:i:1}"; if [ "$c" = " " ]; then c=spc; fi; cmds+=("$(key $c)"); done; cmds+=("$(key spc)")
  $Q "${cmds[@]}" > /dev/null; sleep 1
  $Q "$(key meta_l a)" "$(key meta_l c)" > /dev/null; sleep 1
  R=$($S "pbpaste" 2>&1)
  echo "[$T] -> [$R]" >> $OUT
done
cat $OUT
