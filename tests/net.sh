#!/bin/sh
# Tres copias del juego en una sala, en tiempo real. Uso: GODOT=... tests/net.sh
cd "$(dirname "$0")/.." || exit 1
G=${GODOT:-godot}; T=$(mktemp -d); PORT=${PORT:-47811}; S=0; P=""
for r in host b c; do
  timeout 100 "$G" --headless --path . -s tests/net_peer.gd -- "$T" $r $PORT >"$T/$r" 2>&1 & P="$P $!:$r"; sleep 0.4
done
for q in $P; do wait "${q%%:*}" || S=1; echo "-- ${q#*:}"; grep -v -e '^Godot' -e '^$' "$T/${q#*:}"; grep -q "SCRIPT ERROR" "$T/${q#*:}" && S=1; done
rm -r "$T"; [ $S = 0 ] && echo "RED BIEN" || echo "RED CON FALLAS"; exit $S
