#!/bin/zsh
# Average CPU of Halcyon 96 running on a simulator, from N one-second samples. Compare the same
# screen before and after a change to see what an animation costs (an idle desktop is ~0.5%).
#   Tools/cpu.sh [samples]      SIM overrides the device, as in run.sh
SIM=${SIM:-26F62EB3-2D46-4EF2-A826-E9E8F81E13F4}; N=${1:-8}
PID=$(ps -Ao pid,command | grep "Devices/$SIM/.*Halcyon96.app/Halcyon96" | grep -v grep | awk '{print $1}' | head -1)
[[ -z "$PID" ]] && { echo "Halcyon 96 isn't running on $SIM"; exit 1; }
top -l $((N + 1)) -s 1 -pid $PID -stats pid,cpu | grep -E "^$PID " | tail -n $N \
  | awk '{s+=$2; if ($2>m) m=$2} END {printf "avg %.1f%%  max %.1f%%  (%d samples)\n", s/NR, m, NR}'
