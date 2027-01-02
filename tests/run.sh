#!/bin/sh
# Corre todas las pruebas en paralelo. Uso: GODOT=/ruta/a/godot tests/run.sh
cd "$(dirname "$0")/.." || exit 1
G=${GODOT:-godot}
T=$(mktemp -d); S=0; P=""
"$G" --headless --path . --import >"$T/import" 2>&1
grep -A2 -E "SCRIPT ERROR|Parse Error" "$T/import" && S=1
for p in armado tero nandu carancho rivales roturas motores mapa manejo transito encargos chapista inicio metas muro torneo; do
  "$G" --headless --path . -s tests/run_tests.gd -- $p >"$T/$p" 2>&1 & P="$P $!:$p"
done
timeout 100 "$G" --headless --path . -s tests/cabida.gd >"$T/cabida" 2>&1 & P="$P $!:cabida"
for s in 1 2; do timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/loco.gd -- $s 45 >"$T/loco$s" 2>&1 & P="$P $!:loco$s"; done
for p in taller mecanica nombres service chapa varios pista mundo paseo novedades club reporte arranque; do
  timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/play.gd -- "$T" $p >"$T/$p" 2>&1 & P="$P $!:$p"
done
for m in picaflor_l4 quebracho_v8 yacare_v6 carpincho_l4t; do timeout 100 "$G" --headless --fixed-fps 60 --path . -s tests/sacar_motor.gd -- $m >"$T/sacar_$m" 2>&1 & P="$P $!:sacar_$m"; done
timeout 100 "$G" --headless --path . -s tests/practice.gd >"$T/practica" 2>&1 & P="$P $!:practica"
for p in sola linea torneo; do timeout 170 "$G" --headless --path . -s tests/motor_parado.gd -- $p >"$T/motor_$p" 2>&1 & P="$P $!:motor_$p"; done
check() { for q in $P; do wait "${q%%:*}" || S=1; grep -v -e '^Godot' -e '^$' "$T/${q#*:}"; grep -q "SCRIPT ERROR" "$T/${q#*:}" && S=1; done; P=""; }
check
# Sola y al final: tiene un servidor de prueba con tiempos reales y con la máquina cargada no llega
timeout 100 "$G" --headless --path . -s tests/update.gd >"$T/actualizar" 2>&1 & P="$P $!:actualizar"
check
rm -r "$T"; [ $S = 0 ] && echo "TODO BIEN" || echo "HAY FALLAS"; exit $S
