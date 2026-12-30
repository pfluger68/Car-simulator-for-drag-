#!/bin/sh
# Recalcula los rivales de las copas: data/copas.json. Usa cuatro procesos.
G=${GODOT:-godot}; D=${1:-$(mktemp -d)}; export G D
python3 -c "import json;print(*json.load(open('data/cars.json')))" | xargs -n1 | xargs -P4 -I{} sh -c '$G --headless --path . -s tools/copas.gd -- auto "$D" {} >/dev/null 2>&1'
python3 -c "import re;print(*re.findall(r'\"id\": \"(\w+)\"',open('sim/cups.gd').read()))" | xargs -n1 | xargs -P4 -I{} sh -c '$G --headless --path . -s tools/copas.gd -- copa "$D" {} 2>&1 | grep "autos\|llega\|ERROR"'
$G --headless --path . -s tools/copas.gd -- juntar "$D"
