# Taller y Picada

Simulador para PC de taller mecánico, armado de motores, chapa y pintura, picadas de 400 m y búsqueda de autos en un mapa abierto, hecho en Godot 4.8.
Los autos, motores, marcas, texturas y sonidos son originales: todo se genera por código.

## Jugar

Abrí el proyecto con [Godot 4.8](https://godotengine.org/download) y apretá F5.
Para generar el `.exe`: Proyecto > Exportar > Windows (Godot ofrece bajar las plantillas la primera vez).

### Por dónde empezar

- **Partida nueva**: elegís nombre y país. Arrancás con $ 150 y un Picaflor viejo con el motor desarmado. Se empieza haciendo encargos para juntar plata, y después se arregla ese auto o se compran otros.
- **Prueba libre**: elegís cualquier auto y salís a la ciudad, a una picada o a la sala de práctica, con $ 60.000 para probar. No se guarda ni toca tu partida.
- **Ayuda (F1)**: guía corta por temas, con recomendaciones y primeros pasos que dejan algo de plata.
- **Mi perfil**: nombre, país, nivel, mejor tiempo, picadas, kilómetros y lugares conocidos. Los demás ven tu nombre y tu bandera. El nombre se elige una sola vez; el país se puede cambiar. Si en una sala dos se llaman igual, al segundo se le agrega un número.

### Orden recomendado para el primer motor

1. **Rectificadora**: rectificá los cilindros y el cigüeñal, que vienen gastados, y cepillá la tapa.
2. **Motor**: seguí la guía amarilla. Clic en la pieza marcada para colocarla y clic en cada tornillo para apretarlo. La medida que conviene comprar aparece resaltada.
3. **Puesta a punto**: luz de válvulas, avance, chicleres y bujías.
4. **Banco**: medí par y potencia.
5. **Picadas**: calentá las cubiertas y corré.

### El taller

- **Mecánica**: tocá una pieza en el auto o en la lista. Se revisan, sacan, ponen y mejoran ruedas, llantas, frenos, espirales, amortiguadores, brazos, silenciador, filtros, batería y correa. Hay que respetar el orden y apretar cada tornillo a su torque.
- **Otros elevadores**: el taller tiene tres. En los otros dos esperan tus demás autos o los de los clientes.
- **Aceite**: subí el auto, sacá el tapón, cambiá el filtro, poné el tapón a 30 Nm, bajalo y cargá 4,5 litros.
- **Líquidos y alineación**: después de tocar los frenos hay que purgar, y después de tocar el tren hay que alinear.
- **Chapa**: cada panel tiene bollos, óxido y pintura propios. Se martilla, se suelda, se lija, se enmasilla, se da fondo y se pinta.
- **Encargos**: la gente deja su auto para un arreglo, un service, chapa o una mejora. Cada oferta dice cuánto se gasta en hacerla; si no alcanza, en los trabajos chicos el cliente adelanta la plata una vez por día. A veces sólo cuenta el síntoma y hay que revisar. El pedido se ve con casillas que se tildan solas al terminar cada cosa, en Encargos y mientras se trabaja en el auto. Si el auto vuelve con piezas peores que las que traía, se descuenta.
- El ayudante hace cualquiera de estos trabajos pagando.
- **Te falta poner**: cuando hay algo afuera, el panel de la derecha dice qué es, cuánto sale y te lleva a esa pieza. Al comprarla queda colocada.

Lo que se gasta o se rompe manejando también se arregla acá: los choques abollan el lado que pega.

### Opciones

En el menú principal y en la pausa del mapa se elige calidad Baja, Media, Alta o Ultra, pantalla completa, sincronía vertical, volumen y si se ven los cuadros por segundo.

### Controles

| Taller | |
|---|---|
| Clic | Colocar pieza, apretar tornillo, seleccionar |
| Clic derecho | Sacar la pieza |
| Arrastrar / rueda | Girar la vista / acercar |
| W / S | Acercarse / alejarse |
| A / D | Dar la vuelta alrededor del auto o del motor |
| R | Dar vuelta el motor |
| E | Subir o bajar el elevador |

| Pista | Teclado | Joystick |
|---|---|---|
| Acelerar / frenar | W / S | Gatillos |
| Volante | A y D | Stick izquierdo |
| Embrague | Espacio | LB |
| Subir / bajar cambio | E / Q | A / X |
| Caja automática o manual | T | Y |
| Quemar cubiertas | B + W | B + gatillo |
| Iniciar la largada | Enter | Start |
| Cámara | C | |

| Mapa abierto | Teclado | Joystick |
|---|---|---|
| Acelerar / frenar y marcha atrás | W / S | Gatillos |
| Volante | A y D | Stick izquierdo |
| Freno de mano | Espacio | B |
| Ver un auto, entrar, revolver | F | A |
| Bajar del auto o subir | G | Y |
| Caminar / correr | W, S, A, D / Mayúsculas | Stick izquierdo / B |
| Luces | L | |
| Mapa / pausa | M / Esc | Back / Start |
| Caja manual o automática | T, con E y Q | |
| Mirar alrededor | Arrastrar con clic derecho | |

En la pista se acelera con W y los cambios se pasan con E, con el embrague solo. Un cambio en la zona verde entra más rápido. Con T se elige caja automática, que es más lenta, o manual completa con embrague.

### Mapa abierto

Hay 155 autos inventados (61 comunes, 40 clásicos, 30 de colección y 24 de alta gama), con aire de Asia, Europa, América y Sudamérica: cupés livianas de los 80, deportivos de los 90, clásicos con aletas, todoterrenos, utilitarios, superdeportivos de motor central y más. Los mueven 11 motores, de un 1.4 de cuatro cilindros a un V12, con varilleros, doble árbol de levas, dos turbo y un V10.

Cada modelo tiene su propia trompa, cola, llanta de fábrica y silueta, y detalles como tomas de aire, compresor a la vista, escapes laterales o ruedas de atrás más grandes. Se eligen auto por auto en `tools/autos/rasgos.py`.

**Salir a la ruta** está arriba a la derecha en el taller. Si tu auto no está en condiciones, salís en una camioneta prestada.
Hay diez pueblos, 68 km de ruta, caminos de ripio, huellas de tierra y 144 lugares: granjas, casas abandonadas, desarmaderos, corralones de grúas, estancias, garages de pueblo y una concesionaria de clásicos.
El mapa (M) marca de entrada el taller, la pista y el desarmadero más cercano. Los demás lugares, los siete pueblos nuevos y las huellas se anotan al encontrarlos. No todos los lugares tienen autos y algunas huellas no llevan a nada.
Los autos cambian cada tres días de juego, y los modelos que te faltan en el álbum aparecen más seguido. Los de colección y alta gama aparecen sobre todo en las estancias, que están lejos del asfalto.
Los pueblos tienen comercios, edificios con balcones, plazas y autos estacionados. Hay tránsito en las rutas y las calles, y gente en las veredas. Los vehículos frenan si te cruzás. De noche se prenden faroles, ventanas y faros, y circula menos gente.
A pie se pueden revolver las pilas de los desarmaderos y los galpones abandonados, donde aparecen repuestos usados.
La pestaña **Encargos** del taller ofrece cinco trabajos nuevos cada día. Con más clientes contentos llegan autos de colección y de alta gama.
Se puede regatear una vez por auto. La grúa lo lleva a tu taller, donde se restaura, se pinta, se modifica o se vende.

### El Club

- **Copas**: 12 copas, con 3 categorías y 4 fechas cada una. Cada una pide un tipo de auto.
- **Colección**: el álbum de los 155 modelos. Entra el que tengas con la chapa al 95 % y listo para andar.
- **Logros**: 24, con premio. Uno es completar los autos de colección.
- **Temporada**: puntos y 6 divisiones, con cierre el primer día de cada mes. Los puntos vuelven a cero y la división se conserva.
- **Muro**: foto de tu auto con tu diseño, me gusta y comentarios. Se comparte con los amigos que estén en la misma sala.

### Reportar un error

F8, el menú, la pausa o la Ayuda. El reporte se guarda en la PC y puede abrir la página de errores de GitHub con todo cargado; ahí decidís si lo enviás. No incluye tu nombre de usuario de Windows.

### En línea

**Sala de práctica**: tres pilotos de la computadora aceptan desafíos, te desafían y andan por el mapa. Sirve para probar todo sin otro jugador y sin internet.

Con amigos:

1. Uno entra a la pestaña **En línea** y toca **Crear sala**.
2. Le pasa el código a sus amigos (hasta 8 jugadores en total).
3. En la sala se desafían a picadas, con o sin apuesta, y se ven en el mapa abierto.

**Torneo**: en la misma pestaña, uno elige 4, 5 o 6 pilotos y 8 o 10 carreras, y los demás se anotan. Corren todos a la vez.

- El primero suma 5 puntos, el segundo 3 y el tercero 1. Del cuarto en adelante, los que hacen falta y los que no llegan no suman.
- Si faltan jugadores, quien lo armó puede largar igual: los lugares libres los ocupan pilotos de la computadora. También se puede correr solo, desde la sala de práctica.
- Entre carreras hay hasta 45 segundos para mirar la tabla o pasar por el taller. Si todos tocan **Listo**, larga antes.
- Quien rompe el motor mira las carreras hasta que lo arregla. Quien se va deja su lugar a un piloto de la computadora, que empieza de cero.
- Si hay empate en puntos, define quien ganó más carreras y después el mejor tiempo.

Quien crea la sala hace de servidor. El juego intenta abrir solo el puerto UDP 47710 del router (UPnP) y lo cierra al salir.
Si el router no lo permite, hay que abrirlo a mano. Todos necesitan la misma versión del juego.
La búsqueda de autos es de cada uno: si uno compra un auto, los demás lo siguen viendo en venta.

### Actualizaciones

Al abrirse, el juego pregunta en la página de versiones de GitHub si salió una nueva. Si la hay, avisa en el menú, la baja, se reemplaza solo y se vuelve a abrir. La partida no se toca.

- Sin internet, o si no hay nada nuevo, no aparece nada.
- **Ahora no** lo deja para después: queda un botón abajo a la derecha del menú.
- Si la descarga se corta o llega dañada, el juego queda como estaba.

Para publicar una versión: subir `config/version` en `project.godot`, exportar, y crear una release con la etiqueta `v` + versión (por ejemplo `v0.10.0`) y un solo `.zip` con el `.exe` adentro. El texto de la release se muestra en el aviso.

## Qué se simula

- **Armado**: orden de montaje, torque por tornillo y en etapas, luces de bancada, biela, pistón y aros, sobremedidas y submedidas.
- **Motor**: llenado según leva y caudales, compresión, avance, mezcla, detonación, fricción, flotación de válvulas y presión de aceite.
- **Roturas**: un armado o ajuste malo gasta o rompe aros, cojinetes, válvulas, junta o bielas.
- **Estado del auto**: frenos, agarre, tiro hacia un lado y potencia salen del desgaste de cada pieza, del aceite, los filtros y la alineación.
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
| `assets/` | Autos, texturas y luces, ya generados |
| `tools/` | Programas en Python que generan los autos, los motores y las texturas |
| `tests/` | `GODOT=/ruta/a/godot tests/run.sh` corre todo en paralelo; `tests/net.sh` conecta tres copias del juego y `tests/tour.sh` corre un torneo con cuatro |

## Próximas etapas

1. Lluvia y piso mojado.
2. Más mapa y más lugares.
3. Más piezas de motor, como inyección e intercooler.

Imágenes de luz del taller (`assets/luz`): [Poly Haven](https://polyhaven.com), dominio público (CC0), tomadas del paquete `@pmndrs/assets`.

Tipografía: Barlow Condensed, licencia SIL OFL (`assets/fonts/OFL.txt`).
