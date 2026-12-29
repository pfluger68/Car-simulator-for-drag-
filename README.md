# Taller y Picada

Simulador de armado de motores y picadas de 400 m para PC, hecho en Godot 4.8.
Los autos, motores, marcas y sonidos son originales: todo se genera por código.

## Jugar

Abrí el proyecto con [Godot 4.8](https://godotengine.org/download) y apretá F5.
Para generar el `.exe`: Proyecto > Exportar > Windows (Godot ofrece bajar las plantillas la primera vez).

### Orden recomendado para el primer motor

1. **Rectificadora**: rectificá los cilindros y el cigüeñal, que vienen gastados, y cepillá la tapa.
2. **Motor**: seguí la guía amarilla. Clic en la pieza marcada para colocarla y clic en cada tornillo para apretarlo. La medida que conviene comprar aparece resaltada.
3. **Puesta a punto**: luz de válvulas, avance, chicleres y bujías.
4. **Banco**: medí par y potencia.
5. **Picadas**: calentá las cubiertas y corré.

### Controles

| Taller | |
|---|---|
| Clic | Colocar pieza, apretar tornillo, seleccionar |
| Clic derecho | Sacar la pieza |
| Arrastrar / rueda | Girar la vista / acercar |
| R | Dar vuelta el motor |

| Pista | Teclado | Joystick |
|---|---|---|
| Acelerar / frenar | W / S | Gatillos |
| Volante | A y D | Stick izquierdo |
| Embrague | Espacio | LB |
| Subir / bajar cambio | E / Q | A / X |
| Quemar cubiertas | B + W | B + gatillo |
| Iniciar la largada | Enter | Start |
| Cámara | C | |

## Qué se simula

- **Armado**: orden de montaje, torque por tornillo y en etapas, luces de bancada, biela, pistón y aros, sobremedidas y submedidas.
- **Motor**: llenado según leva y caudales, compresión, avance, mezcla, detonación, fricción, flotación de válvulas y presión de aceite.
- **Roturas**: un armado o ajuste malo gasta o rompe aros, cojinetes, válvulas, junta o bielas.
- **Auto**: embrague, caja, patinamiento y temperatura de cubiertas, transferencia de peso y aerodinámica.

El orden de armado y los límites de planitud se contrastaron con *Ajuste de Motores* (INACAP). La tolerancia de torque, el reapriete de la tapa y los rangos de torques y luces, con el manual de armado de FRACO.

Son modelos simplificados, con valores verosímiles. No sirven como manual para un motor real.

## Código

| Carpeta | Contenido |
|---|---|
| `data/` | Motores, piezas, autos y rivales en JSON |
| `sim/` | Reglas y física, sin gráficos |
| `game/` | Taller, pista, interfaz, modelos 3D y sonido |
| `tests/` | `GODOT=/ruta/a/godot tests/run.sh` corre todo en paralelo |

## Próximas etapas

1. Picadas en línea por salas de 2 a 8 jugadores.
2. Mapa abierto grande para buscar autos abandonados y repuestos.

Tipografía: Barlow Condensed, licencia SIL OFL (`assets/fonts/OFL.txt`).
