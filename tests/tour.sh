#!/bin/sh
# Un torneo con cuatro copias del juego, en tiempo real. Uso: GODOT=... tests/tour.sh [corto|entero]
cd "$(dirname "$0")/.." || exit 1
G=${GODOT:-godot}; T=$(mktemp -d); PORT=${PORT:-47821}; M=${1:-corto}; S=0; P=""
for r in host b c d; do
  timeout 560 "$G" --headless --path . -s tests/tour_peer.gd -- "$T" $r $PORT $M >"$T/$r" 2>&1 & P="$P $!:$r"; sleep 0.4
done
for q in $P; do wait "${q%%:*}" || S=1; echo "-- ${q#*:}"; grep -E 'bien  |FALLA|TABLA|fallas|SCRIPT ERROR|res://' "$T/${q#*:}"; grep -q "SCRIPT ERROR" "$T/${q#*:}" && S=1; done
# Todos tienen que ver la misma tabla
for r in b d; do grep TABLA "$T/host" >"$T/x"; grep TABLA "$T/$r" | cmp - "$T/x" || S=1; done
rm -r "$T"; [ $S = 0 ] && echo "TORNEO BIEN" || echo "TORNEO CON FALLAS"; exit $S
