#!/bin/bash
# Closed-loop absolute cursor move: ydotool's absolute coordinates are scaled on
# this machine, so aim, measure, and correct instead of trusting the request.
TX=$1; TY=$2
gx() { hyprctl cursorpos | cut -d, -f1 | tr -d ' '; }
gy() { hyprctl cursorpos | cut -d, -f2 | tr -d ' '; }
rx=$TX; ry=$TY
for i in 1 2 3 4 5 6; do
    ydotool mousemove -a -x "$rx" -y "$ry"
    sleep 0.15
    cx=$(gx); cy=$(gy)
    dx=$((TX-cx)); dy=$((TY-cy))
    echo "try$i requested=($rx,$ry) got=($cx,$cy) err=($dx,$dy)"
    if [ "${dx#-}" -le 2 ] && [ "${dy#-}" -le 2 ]; then echo "ON TARGET"; exit 0; fi
    rx=$((rx + dx/2 + (dx>0?1:-1) )) 2>/dev/null || rx=$((rx + dx/2))
    ry=$((ry + dy/2))
done
exit 1
