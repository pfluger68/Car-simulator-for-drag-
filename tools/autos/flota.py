"""Agrega a data/cars.json los autos de la segunda tanda. Cada uno parte de una
silueta (BASE) con sus propias medidas, estilo y mecánica; una variación fija por
nombre evita que dos de la misma silueta queden iguales. Todos son inventados.
  python flota.py     reescribe data/cars.json y tools/autos/flota.json (estilos)
"""
import json, os, random, zlib
from rasgos import RASGOS, ruedas
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
K = ('length', 'width', 'height', 'front_axle', 'hood', 'roof_a', 'roof_b', 'deck', 'belt', 'nose', 'tail')
c, m = 'clasico', 'moderno'
# silueta: medidas | entre ejes, rueda, peso, reparto, centro, aire | estilo
BASE = {
 'micro':    ((3.10, 1.42, 1.42, .60, .285, .38, .74, .95, .80, .63, .75), (1.96, .255, 560, .50, .52, .66), dict(kind=c, front='redondo', llanta='plato', rc=.28, crease=.2, flare=1.0, panza=.6)),
 'redondo':  ((4.05, 1.60, 1.52, .80, .30, .385, .64, .92, .85, .73, .8), (2.40, .300, 860, .53, .52, .82), dict(kind=c, front='redondo', llanta='plato', rc=.36, crease=0, flare=2.2, panza=1)),
 'sedan50':  ((4.45, 1.72, 1.62, .84, .32, .405, .7, .80, .93, .88, .88), (2.66, .330, 1240, .54, .57, .95), dict(kind=c, front='redondo', llanta='plato', rc=.24, crease=.3, flare=1.4, panza=.7)),
 'imperial': ((5.35, 1.97, 1.47, .97, .34, .425, .69, .77, .91, .85, .88), (3.05, .350, 1760, .54, .56, .96), dict(kind=c, front='doble', llanta='plato', rc=.11, crease=1.2)),
 'sedan60':  ((4.20, 1.60, 1.45, .80, .32, .4, .735, .81, .84, .77, .82), (2.46, .300, 960, .54, .54, .84), dict(kind=c, front='redondo', llanta='chapa', rc=.12, crease=.9)),
 'sedan70':  ((4.62, 1.75, 1.41, .86, .325, .415, .72, .80, .88, .81, .85), (2.70, .315, 1220, .55, .55, .86), dict(kind=c, front='doble', llanta='chapa', rc=.10, crease=1.1)),
 'sedan80':  ((4.40, 1.68, 1.40, .84, .315, .41, .735, .83, .87, .8, .9), (2.58, .300, 1050, .57, .53, .78), dict(kind=c, era=80, cola='banda', front='rect', llanta='chapa', rc=.09, crease=1.1)),
 'sedan90':  ((4.55, 1.75, 1.42, .88, .29, .4, .71, .83, .87, .71, .88), (2.66, .310, 1240, .59, .53, .74), dict(kind=m, front='oval', llanta='multi', rc=.32, crease=.4, cola='envolvente')),
 'sedan10':  ((4.72, 1.83, 1.45, .92, .27, .41, .72, .85, .92, .75, .97), (2.78, .335, 1430, .57, .54, .72), dict(kind=m, front='led', llanta='multi', rc=.32, crease=1.3, cola='barras', flare=.9)),
 'rural70':  ((4.60, 1.72, 1.46, .84, .30, .395, .91, .97, .88, .81, .86), (2.66, .310, 1220, .54, .56, .86), dict(kind=c, front='doble', llanta='chapa', rc=.10, crease=.9)),
 'rural00':  ((4.62, 1.78, 1.49, .90, .28, .39, .90, .97, .90, .73, .94), (2.70, .320, 1390, .57, .55, .78), dict(kind=m, front='compacto', llanta='multi', rc=.30, crease=.9, cola='alta', techo=1)),
 'hatch80':  ((3.72, 1.60, 1.39, .75, .29, .39, .87, .97, .83, .76, .86), (2.38, .280, 830, .61, .52, .72), dict(kind=c, era=80, front='rect', llanta='chapa', rc=.10, crease=1.0, techo=1)),
 'hatch00':  ((3.85, 1.68, 1.45, .80, .24, .39, .87, .975, .88, .71, .92), (2.46, .295, 1020, .62, .53, .70), dict(kind=m, front='compacto', llanta='multi', rc=.32, crease=.8, cola='alta', techo=1)),
 'cupe60':   ((4.15, 1.62, 1.30, .80, .35, .49, .69, .89, .80, .68, .75), (2.40, .295, 920, .54, .50, .70), dict(kind=c, front='redondo', llanta='estrella', rc=.14, crease=.8, flare=.9)),
 'cupe70':   ((4.45, 1.72, 1.31, .85, .37, .50, .68, .92, .83, .75, .79), (2.58, .310, 1160, .55, .51, .76), dict(kind=c, front='doble', llanta='estrella', rc=.12, crease=1.2, flare=1.1)),
 'cupe80':   ((4.30, 1.68, 1.30, .83, .35, .48, .68, .88, .82, .68, .85), (2.46, .300, 1080, .54, .49, .68), dict(kind=c, era=80, cola='banda', front='escamoteable', llanta='multi', rc=.09, crease=1.3, flare=1.0)),
 'cupe90':   ((4.42, 1.76, 1.28, .88, .36, .50, .69, .92, .82, .65, .86), (2.55, .315, 1310, .54, .48, .70), dict(kind=m, front='oval', llanta='doble', rc=.38, crease=.4, flare=1.5, cola='alta')),
 'cupe10':   ((4.45, 1.84, 1.32, .90, .34, .49, .70, .93, .86, .69, .94), (2.62, .335, 1430, .54, .47, .68), dict(kind=m, front='led', llanta='doble', rc=.34, crease=1.5, flare=1.6, cola='tira', splitter=1)),
 'musculo':  ((4.85, 1.90, 1.33, .93, .38, .51, .70, .88, .87, .81, .86), (2.82, .340, 1480, .56, .52, .84), dict(kind=c, front='doble', llanta='estrella', rc=.12, crease=1.3, flare=1.1, domo=1)),
 'musculo10':((4.92, 1.95, 1.41, .95, .36, .49, .70, .89, .94, .79, .96), (2.88, .355, 1760, .56, .52, .82), dict(kind=m, front='musculo', llanta='multi', rc=.25, crease=1.5, flare=1.8, cola='barras', splitter=1, domo=1)),
 'gt50':     ((4.30, 1.68, 1.24, .84, .44, .57, .70, .93, .80, .67, .73), (2.42, .320, 1120, .52, .46, .62), dict(kind=c, front='redondo', llanta='rayos', rc=.29, crease=.2, flare=1.9)),
 'gt60':     ((4.48, 1.74, 1.21, .87, .43, .56, .69, .93, .79, .67, .74), (2.52, .320, 1200, .51, .45, .60), dict(kind=c, front='redondo', llanta='rayos', rc=.28, crease=.4, flare=1.6, domo=1)),
 'gt10':     ((4.62, 1.92, 1.26, .93, .42, .55, .72, .95, .84, .66, .92), (2.72, .345, 1560, .50, .44, .62), dict(kind=m, front='fino', llanta='doble', rc=.36, crease=1.0, flare=1.8, cola='tira', splitter=1)),
 'medio80':  ((4.22, 1.92, 1.14, .94, .27, .45, .57, .67, .79, .61, .82), (2.48, .330, 1360, .42, .42, .65), dict(kind=c, era=80, cola='banda', front='escamoteable', llanta='doble', rc=.13, crease=1.1, flare=1.6, toma=1, lama=1)),
 'medio60':  ((4.15, 1.74, 1.10, .90, .28, .45, .58, .70, .75, .60, .72), (2.42, .320, 980, .42, .41, .56), dict(kind=c, front='redondo', llanta='rayos', rc=.30, crease=.2, flare=2.0, toma=1, lama=1)),
 'medio10':  ((4.55, 1.98, 1.16, 1.00, .25, .45, .59, .72, .80, .61, .91), (2.66, .350, 1440, .41, .41, .63), dict(kind=m, front='led', llanta='doble', rc=.36, crease=1.7, flare=2.0, cola='tira', splitter=1, toma=1, lama=1)),
 'pickup50': ((4.70, 1.82, 1.78, .84, .29, .358, .54, .565, 1.00, .94, .96), (2.90, .350, 1420, .57, .62, 1.05), dict(kind=c, front='redondo', llanta='plato', rc=.24, crease=.3, flare=1.8, pickup=1, panza=.5)),
 'pickup80': ((4.95, 1.86, 1.76, .84, .26, .33, .55, .575, 1.04, .99, 1.02), (3.05, .365, 1580, .57, .64, 1.10), dict(kind=c, era=80, front='rect', llanta='chapa', rc=.08, crease=1.1, pickup=1, alto=.07)),
 'pickup10': ((5.35, 1.95, 1.84, .93, .25, .325, .56, .585, 1.12, 1.05, 1.10), (3.25, .390, 2020, .57, .68, 1.20), dict(kind=m, front='musculo', llanta='multi', rc=.20, crease=1.1, flare=1.3, cola='alta', alto=.13, pickup=1, vestido=1)),
 'furgon':   ((4.10, 1.66, 1.90, .72, .23, .30, .925, .98, .98, .86, .94), (2.45, .295, 1020, .54, .62, .98), dict(kind=c, front='redondo', llanta='chapa', rc=.13, crease=.4, furgon=1)),
 'todoterreno': ((4.10, 1.74, 1.92, .70, .3, .352, .94, .985, 1.13, 1.08, 1.10), (2.48, .370, 1640, .53, .71, 1.25), dict(kind=c, front='redondo', llanta='chapa', rc=.08, crease=.5, flare=.6, alto=.16, vestido=1, recto=1, cuadrado=1, negro=1)),
 'suv':      ((4.50, 1.88, 1.66, .90, .25, .39, .87, .975, 1.02, .93, 1.03), (2.70, .360, 1560, .57, .61, .88), dict(kind=m, front='led', llanta='multi', rc=.30, crease=1.3, flare=1.3, cola='barras', alto=.09, vestido=1, techo=1)),
}
D4 = {'sedan50', 'imperial', 'sedan60', 'sedan70', 'sedan80', 'sedan90', 'sedan10', 'rural70', 'rural00', 'todoterreno', 'suv'}
MID = {'medio80', 'medio60', 'medio10'}
# motores: cuánto agregan al precio y al peso
E = {'pic': ('picaflor_l4', 0), 'chi': ('chingolo_l4', 60), 'alg': ('algarrobo_l4', 40), 'car': ('carpincho_l4t', 90), 'pam': ('pampero_l6', 120), 'yac': ('yacare_v6', 80), 'nan': ('nandubay_l6t', 160),
     'que': ('quebracho_v8', 170), 'tor': ('toro_v8', 240), 'and': ('andino_v12', 190), 'lap': ('lapacho_v10', 180)}
S, A, U, N = 'Sudamérica', 'Asia', 'Europa', 'América'
# id | nombre | origen | silueta | motor | precio | color | cambios de estilo
T = {
'comun': '''
colibri|Colibrí 600|U|micro|pic|850|#b8d0c2|llanta=chapa
mojarra|Mojarra|A|micro|pic|780|#d9c56a|front=doble;rc=.18;panza=.3
bichofeo|Bichofeo|S|redondo|pic|1250|#8b5a3c|llanta=chapa;panza=.7
tortuga|Tortuga 1200|S|sedan50|chi|1150|#6d7f63|
charabon|Charabón|S|sedan60|chi|1250|#c8b98a|
gorrion|Gorrión 1100|U|sedan60|pic|980|#8fa6b5|front=doble;crease=1.2
torcaza|Torcaza|S|sedan60|chi|1400|#a9a295|front=rect;crease=1.1
lechuza|Lechuza L6|S|sedan70|pam|2300|#6b4a36|
perdiz|Perdiz|S|sedan70|chi|1750|#8c8a5a|front=redondo;rc=.13
avutarda|Avutarda Familiar|S|rural70|pam|2450|#9a7b4a|
paloma|Paloma Rural|U|rural70|chi|1500|#d5d3c8|front=redondo
bandurria|Bandurria Rural|A|rural70|alg|1900|#7f8f9d|front=rect;era=80;cola=banda
cotorra|Cotorra 1.6|S|sedan80|alg|1950|#7fa05c|
urraca|Urraca GL|S|sedan80|chi|1850|#3e4a63|cola=alta
tijereta|Tijereta|U|sedan80|yac|2350|#8f9496|
picabuey|Picabuey|A|sedan80|alg|2100|#b9a98c|crease=1.4;rc=.07
gallareta|Gallareta V6|N|sedan80|yac|2250|#5d2f33|front=doble
jilguero|Jilguero|S|hatch80|pic|1300|#d8b13a|
ratonera|Ratonera Sport|U|hatch80|alg|2050|#b32a22|flare=1.2;aleron=1;llanta=estrella
cabecita|Cabecita 1300|U|hatch80|pic|1200|#4f7f86|front=redondo
corbatita|Corbatita|A|hatch80|alg|1700|#d7dadb|front=escamoteable;flare=.7
misto|Misto Turbo|A|hatch80|car|3100|#26303e|flare=1.4;aleron=2;llanta=multi
viudita|Viudita|U|hatch00|alg|2200|#e4e5e3|
mielero|Mielero 16v|A|hatch00|alg|2600|#d9782d|front=oval;cola=envolvente
piojito|Piojito|A|hatch00|pic|1650|#9fc3d4|front=oval;crease=.3;rc=.38
chinchero|Chinchero RS|U|hatch00|car|4600|#2f62a8|front=musculo;flare=1.5;splitter=1;aleron=1;llanta=doble
monjita|Monjita|S|sedan90|alg|2300|#c9ccd0|
carpintero|Carpintero|N|sedan90|yac|2600|#3e4f45|front=compacto;cola=barras
pitanga|Pitanga|A|sedan90|chi|2150|#8a1f2c|cola=tira
federal|Federal V6|U|sedan90|yac|3100|#1f2a3a|crease=.9;cola=alta
suirirí|Suirirí|A|sedan10|alg|4100|#8d9196|front=fino;cola=tira
chaman|Chamán|N|sedan10|yac|4600|#24272b|front=musculo
remolinera|Remolinera|U|rural00|car|4300|#5a6b7a|
vencejo|Vencejo Familiar|A|rural00|alg|3300|#a7a9a4|front=oval;cola=envolvente
overo|Overo Pickup|N|pickup50|pam|2100|#4c6b58|
zaino|Zaino 100|S|pickup80|pam|2500|#a53a2a|
moro|Moro Doble Trocha|N|pickup80|que|3900|#23303c|front=doble;alto=.12
rosillo|Rosillo 4x4|A|pickup80|chi|2300|#c7c2b2|alto=.12;crease=.7
lobuno|Lobuno V6|S|pickup10|yac|6100|#7a7f84|front=compacto
batara|Batará Furgón|U|furgon|chi|1600|#d9d6c6|
macuco|Macuco|S|todoterreno|chi|3200|#56603f|
peludo|Peludo Corto|A|todoterreno|pam|3700|#b89f6a|front=doble;negro=0
paca|Paca Urbana|A|suv|alg|4700|#9a2f2a|front=oval;crease=.6;cola=envolvente
guazuncho|Guazuncho|U|suv|car|5600|#e2e3e0|
vizcacha|Vizcacha V6|N|suv|yac|5200|#3b4148|front=musculo;crease=1.0''',
'clasico': '''
tacuara|Tacuara 1500|U|cupe60|chi|4100|#a03325|
calafate|Calafate Cupé|S|cupe60|pam|5300|#274b6d|domo=1
surubi|Surubí Sprint|U|cupe60|alg|5900|#c4c7c5|front=doble
dorado|Dorado GT|S|cupe70|pam|6100|#d08a1f|llanta=estrella
pacu|Pacú 3000|S|cupe70|yac|5700|#44503c|front=redondo
tararira|Tararira|A|cupe70|pam|7100|#c5421f|flare=1.7;aleron=1
sauce|Sauce Cupé|U|cupe70|chi|4400|#5e7b5b|front=rect
ceibo|Ceibo SS|S|cupe70|que|7900|#a4161a|domo=1;flare=1.4
timbo|Timbó V8|N|musculo|que|7200|#2f5233|
tala|Tala 7.0|N|musculo|tor|9100|#1d1f22|toma=.6
chañar|Chañar R|N|musculo|que|6900|#d6a823|front=rect;aleron=1
espinillo|Espinillo|N|musculo|que|6400|#7b3f8c|front=redondo;rc=.10
guayacan|Guayacán 440|N|musculo|tor|9900|#c94f18|aleron=2;crease=1.5
molle|Molle Fastback|N|musculo|que|7600|#33506e|front=escamoteable
aromo|Aromo Turbo|A|cupe80|car|8200|#e7e5dc|flare=1.4;aleron=1
jacaranda|Jacarandá|A|cupe80|nan|9600|#4b3f77|
curupi|Curupí|A|cupe80|alg|5200|#c23b22|front=rect
ibira|Ibirá Pista|U|cupe80|car|9300|#d9dcdc|front=doble;flare=1.9;aleron=2
sombratoro|Sombra de Toro|U|cupe80|yac|6800|#1f2b26|front=rect;cola=barras
viraro|Viraró|N|cupe80|que|6300|#2a2c30|domo=1
araza|Arazá Doble Turbo|A|cupe90|nan|12500|#b5b9bd|aleron=2
guabiyu|Guabiyú|A|cupe90|car|9800|#2553a0|aleron=1;front=compacto
ubajay|Ubajay|A|cupe90|alg|6400|#e0b62e|rc=.42;crease=.2
ñangapiri|Ñangapirí|U|cupe90|yac|7300|#7d1f28|cola=envolvente
palometa|Palometa Rally|U|hatch80|car|8800|#f0efe9|flare=2.0;aleron=1;llanta=doble;toma=.5
bagre|Bagre Mil|U|micro|chi|3900|#2c5b46|flare=1.8;panza=.4;llanta=estrella
manduvi|Manduví|U|sedan70|yac|5200|#33455e|front=doble;flare=1.2;llanta=multi
patí|Patí Sport Sedán|U|sedan80|car|7700|#b02020|flare=1.7;aleron=1;llanta=multi
boga|Boga Imperio|N|sedan50|que|5600|#15181c|front=doble
sabalo|Sábalo Rural SS|N|rural70|que|6100|#6f2b1f|domo=1;flare=1.2
tobita|Tobita Pickup SS|N|pickup50|que|6700|#c1121f|llanta=estrella;flare=2.0
espina|Espina de Plata|A|sedan90|nan|10400|#1b2f55|flare=1.3;aleron=2;domo=1''',
'coleccion': '''
urutau|Urutaú 1954|U|gt50|pam|24000|#8e9aa0|
irupe|Irupé Spider Duro|U|gt50|yac|19500|#b7c9bd|rc=.34;panza=.5
flamenco|Flamenco Rosso|U|gt60|and|64000|#a31621|
carau|Caraú GT|U|gt60|yac|27000|#28323c|front=doble;rc=.18
jabiru|Jabirú Largo|U|gt60|nan|33000|#d9d4c5|crease=.8
tucan|Tucán Berlinetta|U|gt60|and|58000|#d3a72c|front=escamoteable;rc=.18
guacamayo|Guacamayo|S|gt60|que|22500|#12507a|flare=2.1;toma=.6
curiango|Curiango|S|cupe60|yac|17500|#6a1b1f|front=doble;flare=1.5;llanta=rayos
aguapey|Aguapey Mil Millas|U|medio60|yac|49000|#d5d9da|
sirirí|Sirirí Le Sur|U|medio60|que|72000|#d9cfb0|flare=2.4
yaguarundi|Yaguarundí|U|medio60|and|96000|#b0121b|flare=2.2;domo=1
macagua|Macaguá Prototipo|A|medio60|nan|54000|#efeee6|front=escamoteable;rc=.18
martinpescador|Martín Pescador|U|cupe60|nan|29500|#1c4f77|flare=1.8;domo=1;llanta=rayos
ñacunda|Ñacundá|A|gt60|pam|31000|#e6e2d6|front=redondo;rc=.20
cisne|Cisne Cuello Negro|N|imperial|tor|21000|#101216|aletas=1
gaviota|Gaviota 1959|N|imperial|que|19800|#7fb9b4|aletas=1;llanta=plato
albatros|Albatros Presidencial|N|imperial|tor|26500|#3b0f16|rc=.14;crease=.9
caburé|Caburé|U|redondo|chi|15500|#4a4f55|flare=2.6;llanta=plato
tingazu|Tingazú|U|redondo|alg|18800|#9c2b1f|panza=.8;flare=2.8;llanta=rayos
monte|Señor del Monte|U|sedan50|pam|16800|#1a2f22|llanta=rayos
carayá|Carayá Woody|N|rural70|que|14900|#5a3c24|front=redondo;rc=.2;crease=.3
payador|Payador Imperial|S|sedan50|que|15900|#20314a|front=doble
overa|Overa Negra|N|musculo|tor|36000|#0e0f11|flare=1.7;aleron=1;toma=1
milagro|Milagro 77|A|cupe80|nan|27500|#c9a13b|flare=1.8;aleron=2;domo=1''',
'alta': '''
tigre|Tigre del Delta|U|gt10|and|78000|#a8adb1|
ocelote|Ocelote S|U|gt10|que|61000|#1f3b2e|front=led;cola=barras
gatopardo|Gato Pampeano|U|gt10|nan|54000|#7f1d20|front=oval;cola=envolvente
margay|Margay GTS|A|gt10|nan|57000|#ced2d4|front=led;crease=1.6;aleron=1
aguarache|Aguará Chaí|U|medio80|yac|44000|#c01921|
zorrogris|Zorro Gris|U|medio80|and|92000|#d9dadb|aleron=2;flare=2.0
puyé|Puyé V10|A|medio80|lap|84000|#1b1d20|front=rect;crease=.8
huillin|Huillín|U|medio10|que|105000|#e8b81a|
lobito|Lobito de Río|U|medio10|lap|118000|#1d5a3a|front=fino;crease=1.2
pecari|Pecarí Híbrido|A|medio10|nan|87000|#eef0ef|front=fino;cola=barras
tapir|Tapir Corrida|N|medio10|tor|99000|#c2410c|aleron=2;cola=barras
venado|Venado de las Pampas|U|sedan10|and|52000|#1c1f24|front=fino;flare=1.3;llanta=doble
corzuela|Corzuela RS|U|sedan10|nan|43000|#5b6b78|flare=1.5;splitter=1;aleron=1;llanta=doble
aullador|Aullador V8|U|cupe10|que|47000|#a9b7c2|
huina|Huiña R|A|cupe10|nan|49500|#d7dce0|front=musculo;aleron=2
pudu|Pudú GT3|U|cupe10|lap|74000|#f0c419|aleron=2;flare=2.1
taruca|Taruca 7.0|N|musculo10|tor|41000|#7c1417|toma=.6
guanaco|Guanaco Presidente|N|suv|tor|46500|#0f1113|front=musculo;llanta=doble;cola=tira''',
}
# pintura de fábrica: vinilo de CarBuild.DESIGNS, color, número
LOOK = dict(colibri=(8, '#efece0', -1), tortuga=(8, '#e6dfc8', -1), bichofeo=(8, '#e9dcc0', -1), overo=(8, '#ece7d8', -1), boga=(8, '#c9c4b4', -1), payador=(8, '#d8d2bf', -1), gaviota=(8, '#f3f1e8', -1), cisne=(8, '#e8e4d8', -1),
    ratonera=(5, '#101113', -1), misto=(4, '#c9ccd0', -1), palometa=(5, '#b3201a', 14), patí=(2, '#e9e4d6', -1), viraro=(5, '#e0a81a', -1), aromo=(4, '#2b2f36', -1), zaino=(4, '#e6dfc8', -1), batara=(4, '#6b2a22', -1), macuco=(8, '#ece7d8', -1), peludo=(4, '#5a3c24', -1),
    dorado=(2, '#101113', -1), tararira=(7, '#101113', -1), ceibo=(1, '#101113', -1), timbo=(1, '#e9e4d6', -1), tala=(1, '#b3201a', -1), guayacan=(5, '#101113', -1), molle=(3, '#e9e4d6', -1), sabalo=(1, '#e9e4d6', -1), tobita=(1, '#e9e4d6', -1), overa=(1, '#c49a3c', -1), taruca=(1, '#101113', -1),
    guacamayo=(1, '#e9e4d6', 11), siriri=(2, '#6b2a22', 6), macagua=(5, '#b3201a', 23), milagro=(3, '#101113', -1), ibira=(5, '#1d4f91', 7), bagre=(8, '#efece0', 37), tapir=(1, '#e9e4d6', -1), pudu=(3, '#101113', 9), carancho=None)
LOOK = {k.replace('í', 'i'): v for k, v in LOOK.items() if v}
# motor más abajo donde el capot es bajo
LOW = json.load(open(os.path.join(ROOT, 'tools/autos/motor_bajo.json')))
# trompa más larga de lo que da la silueta
HOOD = {'bagre': (.315, .41), 'viudita': (.25, .395), 'mojarra': (.275, .37), 'batara': (.226, .30)}
SHOP = {'charabon', 'jilguero', 'cotorra', 'zaino'}
CLS = {'S': S, 'A': A, 'U': U, 'N': N}

def slug(t):
    for a, b in zip('áéíóúñ', 'aeioun'): t = t.replace(a, b)
    return t

def make():
    cars, style = {}, {}
    for cls, rows in T.items():
        for row in rows.strip().split('\n'):
            id, name, org, base, eng, price, color, tw = row.split('|'); id = slug(id); body, mech, st = BASE[base]; st = dict(st)
            for q in filter(None, tw.split(';')):
                k, v = q.split('='); st[k] = v if not v.replace('.', '', 1).isdigit() else float(v) if '.' in v else int(v)
            R = random.Random(zlib.crc32(id.encode())); j = lambda a: 1 + R.uniform(-a, a)
            kl = j(.035); b = dict(zip(K, body)); b['length'] *= kl; b['width'] *= j(.018); b['height'] *= j(.02); b['front_axle'] *= j(.03)
            for k, a in (('hood', .02), ('roof_a', .012), ('roof_b', .012), ('deck', .012)): b[k] += R.uniform(-a, a)
            if b['roof_b'] > .85: b['deck'] = max(b['deck'], b['roof_b'] + .05); b['deck'] = min(b['deck'], .985)
            if id in HOOD: b['hood'], b['roof_a'] = HOOD[id]
            if st.get('pickup'): b['deck'] = b['roof_b'] + .025
            dy = R.uniform(-.018, .018); b['belt'] += dy; b['nose'] += dy + R.uniform(-.015, .015); b['tail'] += dy + R.uniform(-.015, .015)
            wb, wr, ms, fr, cg, cda = mech; wb = wb * kl * j(.012); st['rc'] = round(st['rc'] * j(.12), 3); st['crease'] = round(st['crease'] * j(.15), 2)
            wb = min(wb, b['length'] - b['front_axle'] - wr - .20)
            cars[id] = dict(name=name, price=int(price), mass=int(round((ms + E[eng][1]) * kl * j(.02) / 10) * 10), front=round(fr + R.uniform(-.01, .01), 3), wheelbase=round(wb, 2), cg=round(cg, 2), cda=round(cda * j(.03), 2), wheel_r=wr,
                engine=E[eng][0], color=color, body={k: round(v, 3) for k, v in b.items()}, **{'class': cls}, tail=R.choice(['round', 'bar', 'bar'] if base not in ('gt50', 'gt60', 'micro', 'redondo', 'medio60') else ['round']) if 'musculo' != base else 'triple', twin=E[eng][0] in ('quebracho_v8', 'toro_v8', 'andino_v12', 'lapacho_v10', 'yacare_v6', 'nandubay_l6t'), origin=CLS[org])
            for k, v in RASGOS.get(id, {}).items():  # silueta propia
                if k.startswith('b.'): cars[id]['body'][k[2:]] = round(cars[id]['body'][k[2:]] + v, 3)
            q = cars[id]['body']; q['deck'] = min(q['deck'], .985)
            if base in D4: cars[id]['doors'] = 4
            if base in MID: cars[id]['mid'] = True
            if id in LOOK: cars[id]['look'] = dict(zip(('kind', 'col', 'num'), LOOK[id]))
            if id in SHOP: cars[id]['shop'] = True
            style[id] = st
    return cars, style

if __name__ == '__main__':
    p = os.path.join(ROOT, 'data/cars.json'); old = json.load(open(p)); cars, style = make()
    prev = json.load(open(os.path.join(ROOT, 'tools/autos/flota.json'))) if os.path.exists(os.path.join(ROOT, 'tools/autos/flota.json')) else {}
    old = {k: v for k, v in old.items() if k not in prev}; miss = set(LOOK) - set(cars); assert not miss, miss; clash = set(old) & set(cars); assert not clash, clash
    names = [v['name'] for v in [*old.values(), *cars.values()]]; assert len(set(names)) == len(names), [n for n in names if names.count(n) > 1]
    old.update(cars)
    for k, y in LOW.items(): old[k]['engine_y'] = y
    for k in old: ruedas(old[k], k)
    old['ratona']['body'].update(hood=.285, roof_a=.395)
    with open(p, 'w') as f: f.write('{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), json.dumps(v, ensure_ascii=False)) for k, v in old.items()) + '\n}\n')
    json.dump(style, open(os.path.join(ROOT, 'tools/autos/flota.json'), 'w'), ensure_ascii=False, indent=0)
    n = {}; [n.__setitem__(v['class'], n.get(v['class'], 0) + 1) for v in old.values()]; print(len(old), n)
