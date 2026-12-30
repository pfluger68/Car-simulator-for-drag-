# Taller y Picada

Simulador para PC de armado de motores, picadas de 400 m y búsqueda de autos en un mapa abierto, hecho en Godot 4.8.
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

| Mapa abierto | Teclado | Joystick |
|---|---|---|
| Acelerar / frenar y marcha atrás | W / S | Gatillos |
| Volante | A y D | Stick izquierdo |
| Freno de mano | Espacio | B |
| Ver un auto, entrar, revolver, cargar | F | A |
| Bajar del auto o subir | G | Y |
| Caminar / correr | W, S, A, D / Mayúsculas | Stick izquierdo / B |
| Luces | L | |
| Mapa / pausa | M / Esc | Back / Start |
| Caja manual o automática | T, con E y Q | |
| Mirar alrededor | Arrastrar con clic derecho | |

### Mapa abierto

Hay 16 autos y 7 motores inventados, de un 1.4 de cuatro cilindros a un V12.

**Salir a la ruta** está arriba a la derecha en el taller. Si tu auto no arranca, salís en una camioneta prestada.
Hay tres pueblos, rutas, caminos de ripio y 67 lugares: granjas, casas abandonadas, desarmaderos, corralones de grúas, estancias y una concesionaria de clásicos.
Los autos cambian cada tres días de juego. Los de colección y alta gama aparecen sobre todo en las estancias, que están lejos del asfalto.
Hay tránsito en las rutas y las calles, y gente en las veredas. Los vehículos frenan si te cruzás. De noche se prenden faroles, ventanas y faros, y circula menos gente.
A pie se pueden revolver las pilas de los desarmaderos y los galpones abandonados, donde aparecen repuestos usados.
La pestaña **Encargos** del taller ofrece trabajos nuevos cada día: fletes entre lugares, repuestos pedidos y autos a medida.
Se puede regatear una vez por auto. La grúa lo lleva a tu taller, donde se restaura, se pinta, se modifica o se vende.

### En línea

1. Uno entra a la pestaña **En línea** y toca **Crear sala**.
2. Le pasa el código a sus amigos (hasta 8 jugadores en total).
3. En la sala se desafían a picadas, con o sin apuesta, y se ven en el mapa abierto.

Quien crea la sala hace de servidor. El juego intenta abrir solo el puerto UDP 47710 del router (UPnP) y lo cierra al salir.
Si el router no lo permite, hay que abrirlo a mano. Todos necesitan la misma versión del juego.
La búsqueda de autos es de cada uno: si uno compra un auto, los demás lo siguen viendo en venta.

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
| `net/` | Salas en línea |
| `game/` | Taller, pista, mapa abierto, interfaz, modelos 3D y sonido |
| `tests/` | `GODOT=/ruta/a/godot tests/run.sh` corre todo en paralelo; `tests/net.sh` conecta tres copias del juego |

## Próximas etapas

1. Lluvia y piso mojado.
2. Más mapa y más lugares.
3. Más piezas de motor, como turbo e inyección.

Tipografía: Barlow Condensed, licencia SIL OFL (`assets/fonts/OFL.txt`).
