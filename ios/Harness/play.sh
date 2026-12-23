#!/bin/bash
set +e
cd "$(dirname "$0")"; bin=$(ls -d "$RUNNER_TEMP"/h/Build/Products/*/Harness.app/Contents/MacOS/Harness)
play() { t=$1; W=$2 H=$3 OLD=$4 SLOW=3.2 "$bin" > $t.txt 2>&1 & pid=$!
  for w in $(seq 200); do grep -q " start" $t.txt && break; sleep .05; done
  id=$(./window); times=""; s=$(perl -MTime::HiRes=time -e 'print time')
  for i in $(seq 1 18); do screencapture -x -o -l "$id" -t jpg $t-$i.jpg; times="$times $(perl -MTime::HiRes=time -e 'printf "%.2f", time-shift' $s)"; sleep .2; done
  sleep 1; kill $pid
  echo "::notice title=log $t::shots$times|$(grep -E "start|began|tap area|opening|first picture|loaded|UNPLAY" $t.txt | head -c 3400 | tr '\n' '|')"; }
play $1-before $2 $3 1; play $1-after $2 $3 0
