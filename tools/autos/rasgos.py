"""Lo que hace distinto a cada auto. Una línea por modelo:  id | rasgos separados por ;
Silueta      b.height, b.length, b.hood, b.roof_a, b.roof_b, b.deck, b.belt, b.nose, b.tail: cuánto se suma a data/cars.json (sólo la segunda tanda)
Ruedas       f: tamaño de la delantera respecto de la trasera; ar, af: ancho extra; out: cuánto salen; rin: llanta de fábrica; col: su color; goma: banda, redline o whitewall
Piezas       capot, escape, lado, techo2, atras, frente2: ver detalles.py (se suman con +)
Cara y cola  front, faro_r, parrilla, rejas, par (paragolpes), mold (molduras), cola: ver armar.py
Después de cambiar algo:  python flota.py && python armar.py [id...]
"""
T = '''
tero        | rin=chapa
nandu       | rejas=v; rin=artillera; techo2=vinilo; escape=doble_lado
carancho    | capot=toma_negra; f=.94; ar=.04; escape=gordos; rin=multi; parrilla=grande
churrinche  | frente2=defensa_cromada; atras=lonera; rin=plato; rejas=h
benteveo    | parrilla=partida; rin=lisa; mold=.54; cola=ojo
aguilucho   | capot=dobles; f=.91; ar=.05; escape=lateral_negro; atras=pato; parrilla=trapecio; rin=estrella; par=fino
condor      | parrilla=ovalada; rejas=c; lado=branquia; capot=persianas; escape=doble; goma=banda; rin=rayos
ciervo      | lado=polleras; goma=banda; techo2=visera; rejas=d; cola=corrida; rin=plato
huemul      | parrilla=escudo; rin=turbina; escape=ovalados; lado=branquia_negra; capot=lomos
picaflor    | rin=artillera; parrilla=ranura
hornero     | parrilla=ovalada; techo2=corredizo; goma=banda; rin=plato; cola=ojo
calandria   | parrilla=ranura; techo2=corredizo; rin=tapa
zorzal      | capot=toma; techo2=vinilo; rin=ocho; rejas=h; frente2=antifaz; escape=doble_lado
bagual      | capot=toma_ancha; f=.88; ar=.07; escape=costado_atras; rejas=c; rin=lisa; goma=redline; atras=persiana
yaguarete   | par=sin; lado=agallas; parrilla=ovalada; rejas=c; escape=cuatro_central; rin=rayos
puma        | capot=rejillas; escape=cuatro_central; parrilla=partida; rin=doble; lado=branquia_negra
chimango    | rin=tres; atras=pato_negro; lado=franja_negra; escape=gordo
tordo       | rin=telefono; escape=central; techo2=corredizo
cardenal    | frente2=auxiliares; rin=ocho; col=rimwhite; techo2=corredizo
halcon      | capot=toma; rin=malla; escape=gordo; lado=pollerin
martineta   | capot=toma; rin=ocho; col=rimgold; escape=gordo; lado=pollerin
gavilan     | techo2=negro; rin=doble; capot=rejillas; escape=gordos; parrilla=boca
golondrina  | techo2=lona; rin=malla; parrilla=boca; escape=ovalados
quirquincho | lado=ensanches; out=.025; ar=.03; rin=tres; capot=lomos; escape=doble; parrilla=grande
cascarudo   | lado=estribo; goma=banda; parrilla=sin; cola=ojo; escape=doble_lado; rin=lisa
tatu        | techo2=lona; atras=auxilio_alto; rejas=v; rin=artillera; frente2=cuernos
ratona      | techo2=corredizo; rin=lisa; parrilla=sin; goma=whitewall
garza       | capot=filo; parrilla=escudo_alas; escape=doble; rin=rayos; lado=agallas; atras=valija
lobizon     | lado=ensanches; out=.025; ar=.04; rin=telefono; escape=cuatro_central
huron       | rin=turbina; techo2=corredizo; parrilla=angosta; escape=doble_lado
coipo       | techo2=portaequipaje; parrilla=sin; rin=tres
aguara      | escape=tres; atras=difusor; rin=turbina; techo2=boca
potrillo    | f=.93; ar=.03; rin=artillera; goma=redline; rejas=c; atras=pato; escape=costado_atras; frente2=cuernos
chaja       | goma=banda; frente2=balas; cola=cohete; capot=filo; rin=lisa; lado=lanza; mold=0
nacurutu    | rejas=h; escape=doble; techo2=negro; rin=tres; f=.95; ar=.04; capot=invertida
tobiano     | frente2=defensa; atras=barra; techo2=luces; rin=seis; parrilla=grande

colibri     | rin=lisa; techo2=lona; parrilla=sin; mold=.50; goma=whitewall; par=fino
mojarra     | front=rect_chico; parrilla=angosta; b.height=.06; b.roof_b=.12; b.deck=.03; rc=.12; crease=.9; panza=0; techo_w=.80; cola=vertical; techo2=corredizo; rin=artillera; mold=.54
bagre       | b.height=-.07; b.roof_b=.09; lado=ensanches_negros; out=.03; rin=ocho; col=rimwhite; frente2=cuatro_faros; capot=correas; escape=central; par=sin; mold=0
bichofeo    | techo2=portaequipaje_carga; parrilla=sin; rin=plato; goma=banda; faro_r=1.12; cola=ojo; escape=doble_lado; mold=.50
cabure      | lado=polleras; parrilla=ovalada; techo2=corredizo; rin=lisa; frente2=cuernos; b.height=-.08; b.roof_b=.05; cola=cohete; escape=gordo; goma=banda
tingazu     | b.height=-.17; b.hood=.02; b.roof_a=.02; b.roof_b=-.03; parrilla=baja; rin=rayos; escape=central; capot=correas; atras=valija; par=sin; mold=0; techo2=negro
tortuga     | techo2=visera; parrilla=escudo; goma=banda; capot=filo; mold=.52; cola=ojo
boga        | rejas=d; frente2=balas; lado=lanza; mold=0; atras=auxilio; goma=banda; cola=cohete; b.height=-.07; b.length=.28; b.belt=-.02; rin=lisa; escape=doble
monte       | faro_r=1.15; parrilla=escudo_alas; rejas=v; rin=rayos; lado=estribo_cromado; techo2=vinilo; capot=persianas; b.hood=.02; b.roof_a=.02; b.deck=.04; par=fino; mold=.60
payador     | front=apilados; lado=polleras; cola=vertical; goma=banda; capot=lomo; par=grueso; frente2=cuernos; mold=.42,.58; rin=plato
charabon    | parrilla=baja; rin=plato; b.height=.05; b.roof_b=.02; cola=ojo; mold=0; atras=valija; rc=.22; crease=.3; faro_r=1.08
gorrion     | parrilla=partida; techo2=corredizo; rin=artillera; mold=.54; cola=vertical; b.roof_b=-.04; b.deck=-.05; b.tail=.03; b.length=.18; b.height=-.05; goma=whitewall
torcaza     | rejas=v; techo2=portaequipaje; rin=chapa; par=fino; lado=agallas; b.height=-.04; b.hood=.01; cola=finita; mold=.42; frente2=antifaz
lechuza     | rejas=v; techo2=vinilo; rin=artillera; capot=lomo; cola=corrida; par=doble; b.length=.12; frente2=cuernos
perdiz      | parrilla=trapecio; techo2=portaequipaje_carga; cola=ojo; mold=.56; rin=plato; rejas=h; b.height=.03; rc=.18; crease=.5
manduvi     | parrilla=partida; rin=malla; frente2=faldon_negro+antifaz; cola=round; lado=branquia; escape=doble_lado; b.height=-.05; techo2=corredizo; mold=0; par=fino
avutarda    | techo2=portaequipaje_carga; rejas=h; rin=artillera; cola=vertical; b.height=.03; par=doble; mold=.42,.58
paloma      | parrilla=escudo; cola=ojo; rin=lisa; b.roof_b=-.09; b.deck=0; mold=0; par=fino; b.height=-.03; rc=.2; crease=.4
bandurria   | front=rect_chico; techo2=canasto; lado=franja_negra; atras=escalera; rin=seis; parrilla=angosta; b.height=.05
sabalo      | capot=toma; f=.89; ar=.05; rin=estrella; goma=whitewall; escape=lateral; par=fino; techo2=negro; b.height=-.05; mold=0; cola=triple
caraya      | lado=madera; techo2=portaequipaje; goma=banda; rejas=d; frente2=cuernos; rin=plato; mold=0; capot=filo; b.belt=.01
cotorra     | parrilla=angosta; rin=tapa; techo2=corredizo; lado=franja_negra; b.height=.04; mold=0; cola=banda
urraca      | parrilla=chica; rin=artillera; techo2=antena; par=fino; front=rect_chico; b.roof_b=-.03; b.deck=-.01; rejas=v; mold=.60; b.height=-.01
tijereta    | front=doble; parrilla=partida; frente2=antifaz+faldon_negro; rin=malla; escape=doble_lado; b.height=-.05; b.hood=.015; cola=finita; mold=.42; techo2=corredizo
picabuey    | atras=persiana; rin=turbina; cola=vertical; parrilla=baja; frente2=auxiliares_ambar; mold=0; b.height=-.03; capot=rejillas; lado=pollerin_negro
gallareta   | front=rect_doble; rejas=c; techo2=vinilo; rin=plato; goma=whitewall; cola=corrida; capot=filo; b.length=.24; par=grueso; frente2=cuernos
pati        | lado=ensanches; out=.035; ar=.03; af=.02; capot=dobles; atras=alto; aleron=0; rin=ocho; col=rimwhite; escape=gordo; frente2=cuatro_faros; mold=0; par=color; b.height=-.04
jilguero    | techo2=corredizo; rin=artillera; parrilla=angosta; cola=vertical; b.height=.05; techo=0; mold=.56; par=fino
ratonera    | front=doble; rejas=h; frente2=faldon_negro; lado=pollerin_negro; rin=telefono; techo2=corredizo; escape=doble_lado; cola=finita; b.height=-.03; mold=0; aleron=0; atras=techo_negro
cabecita    | parrilla=sin; techo2=lona; rin=chapa; col=rimwhite; cola=ojo; faro_r=1.1; rc=.2; crease=.3; techo=0; b.height=.02; frente2=cuernos; mold=.50
corbatita   | b.roof_b=-.11; b.roof_a=.01; b.height=-.05; rin=tres; atras=persiana; parrilla=baja; cola=corrida; techo=0; mold=0; b.nose=-.05
misto       | front=rect_chico; capot=toma; atras=techo_negro; aleron=0; lado=ensanches; out=.02; rin=malla; col=rimgold; escape=gordo; parrilla=chica; mold=0; par=color
palometa    | capot=dobles_negras; techo2=boca; lado=ensanches; out=.045; ar=.03; af=.03; rin=ocho; col=rimgold; frente2=cuatro_faros; atras=techo_largo; aleron=0; escape=costado_atras; toma=0; mold=0; par=sin; techo=0; b.height=-.04
viudita     | parrilla=ranura; rin=tapa; techo2=portaequipaje; lado=franja_negra; b.height=.03
mielero     | parrilla=boca; rin=tres; capot=naso; techo2=corredizo; escape=ovalados; b.height=-.05; b.roof_b=-.06; atras=pato
piojito     | parrilla=sin; cola=ojo; rin=lisa; techo2=lona; b.height=.08; b.length=-.12; techo=0; b.belt=.01
chinchero   | lado=ensanches; out=.035; ar=.03; af=.02; capot=invertida; escape=tres; atras=techo_largo+difusor; aleron=0; rin=multi; col=rimred; frente2=canards; b.height=-.04; techo2=negro
monjita     | parrilla=ranura; techo2=antena; rin=tapa; cola=finita; b.height=.03; b.deck=-.02
carpintero  | parrilla=grande; rejas=v; reja_col=chrome; techo2=vinilo; rin=artillera; b.length=.24; b.height=-.01; rc=.24; crease=1.0; escape=doble_lado
pitanga     | parrilla=partida; cola=ojo; rin=tres; techo2=negro; atras=pato; b.roof_b=-.05; b.deck=.05; b.height=-.07; b.length=-.10; escape=gordo; lado=pollerin
federal     | parrilla=escudo; rejas=h; reja_col=chrome; capot=lomos; rin=turbina; escape=ovalados; lado=branquia; b.hood=.015; b.length=.22; b.height=.03; rc=.24; techo2=vidrio
espina      | parrilla=boca; capot=rejillas; atras=alto_carbono; aleron=0; rin=doble; col=rimgold; lado=ensanches; out=.02; escape=gordo; frente2=labio_carbono; techo2=aleta; b.height=-.04
suiriri     | parrilla=sin; techo2=vidrio; rin=tapa; b.roof_b=.05; b.deck=.06; b.height=-.02; escape=doble_lado
chaman      | parrilla=grande; rejas=h; reja_col=alu; capot=lomos; rin=artillera; techo2=corredizo; escape=ovalados; b.height=.03; crease=1.8; rc=.22; b.length=.12
venado      | parrilla=escudo; rejas=v; reja_col=chrome; rin=malla; lado=branquia; escape=ovalados; atras=pato; b.height=-.06; b.hood=.025; b.roof_a=.02; capot=lomo
corzuela    | capot=rejillas; parrilla=partida; lado=ensanches; out=.03; ar=.03; atras=alto+difusor; aleron=0; escape=doble; rin=tres; col=rimbronze; techo2=negro; b.height=-.05; frente2=canards
remolinera  | parrilla=grande; techo2=portaequipaje; lado=ensanches_negros; out=.02; rin=turbina; escape=doble; b.height=-.06; b.roof_b=-.06; atras=difusor
vencejo     | techo2=portaequipaje_carga; rin=tapa; lado=franja_negra; b.height=.05; parrilla=sin; cola=alta
overo       | lado=estribo; techo2=visera; rejas=h; rin=chapa; col=rimwhite; capot=filo; goma=whitewall; cola=ojo; atras=barra
tobita      | b.height=-.17; b.belt=-.03; capot=soplador; escape=lateral; f=.85; ar=.07; atras=lonera; rin=estrella; par=sin; mold=0; cola=cohete; parrilla=ovalada
zaino       | frente2=cuernos; rejas=h; rin=artillera; goma=whitewall; lado=estribo_cromado; mold=.60; parrilla=angosta
moro        | escape=chimeneas; techo2=luces_ambar; frente2=defensa_cromada; lado=ensanches; ar=.12; out=.07; rin=plato; f=.97; capot=lomo; rejas=v; par=grueso
rosillo     | front=redondo; parrilla=trapecio; atras=barra; frente2=malacate+auxiliares; rin=seis; col=rimwhite; lado=ensanches_negros; out=.04; ar=.03; af=.03; mold=0
lobuno      | atras=cupula; parrilla=ranura; rin=seis; lado=estribo; techo2=aleta; cola=alta
batara      | techo2=canasto; atras=escalera; parrilla=sin; cola=vertical; rin=chapa; col=rimwhite; b.height=.06; b.roof_a=-.02
macuco      | capot=rueda; techo2=canasto; frente2=malacate; rin=seis; col=rimwhite; atras=escalera; rejas=h
peludo      | techo2=luces; atras=auxilio_tapado; lado=estribo; frente2=defensa; rin=estrella; b.height=-.07; b.roof_b=-.05; parrilla=partida; goma=whitewall
paca        | techo2=portaequipaje; rin=tapa; parrilla=ranura; atras=techo_largo; techo=0; b.height=-.02; escape=doble_lado
guazuncho   | b.height=-.10; b.roof_b=-.15; b.deck=-.01; techo2=vidrio; parrilla=boca; lado=ensanches; out=.03; rin=turbina; escape=ovalados; atras=pato; techo=0; vestido=0
vizcacha    | techo2=canasto; atras=auxilio_tapado; frente2=defensa; rejas=v; rin=seis; b.height=.06; rc=.18; techo_w=.80; techo=0; lado=estribo
guanaco     | parrilla=grande; rejas=v; reja_col=chrome; lado=estribo_cromado; capot=lomos; rin=malla; techo2=corredizo; escape=doble; b.length=.30; vestido=0; rc=.22

tacuara     | parrilla=ovalada; rin=ocho; capot=naso; cola=ojo; b.roof_b=-.03; b.deck=-.07; cp=.12; par=fino; mold=0; escape=doble_lado; goma=whitewall
calafate    | parrilla=partida; capot=toma; atras=pato; lado=agallas; rin=artillera; b.deck=.05; b.height=-.02; rejas=v; escape=doble; mold=.42; techo2=vinilo
surubi      | frente2=antifaz; rin=tres; par=sin; lado=pollerin; escape=central; b.height=-.05; b.roof_b=.06; techo2=corredizo; mold=0; cola=finita
curiango    | rin=rayos; lado=branquia; capot=lomos; burbuja=1; cola=cohete; parrilla=escudo; escape=doble; goma=whitewall; b.hood=.02; b.roof_a=.02; mold=0
martinpescador | capot=trompetas; techo2=lona; parrilla=angosta; par=doble; b.hood=.03; b.roof_a=.03; b.roof_b=.01; rin=turbina; cola=round; lado=agallas; escape=costado_atras; faro_r=1.12
dorado      | capot=dobles; atras=persiana; rejas=v; f=.92; ar=.04; rin=estrella; par=fino; cola=corrida; escape=doble; mold=0; goma=whitewall
pacu        | techo2=vinilo; parrilla=trapecio; rin=malla; b.deck=-.08; b.roof_b=-.02; cp=.24; cola=ojo; mold=.56; capot=filo; b.height=.02
tararira    | aleron=0; atras=ballena_negra; capot=persianas_negras; lado=ensanches_abulonados; out=.045; ar=.05; af=.02; rin=telefono; col=rimgold; frente2=faldon_negro; par=sin; escape=costado_atras; mold=0; b.height=-.04; cola=round
sauce       | parrilla=angosta; techo2=corredizo; rin=artillera; par=color; capot=costado; b.roof_b=.06; b.deck=.03; cola=finita; b.height=.03; mold=.60; front=rect_chico
ceibo       | capot=shaker; escape=lateral_negro; f=.89; ar=.06; rin=ocho; frente2=antifaz; atras=pato_negro; par=negro; cola=triple; mold=0; goma=whitewall
timbo       | capot=shaker; f=.90; ar=.05; rin=artillera; goma=redline; escape=doble; atras=pato; rejas=v; par=fino
tala        | capot=soplador; f=.84; ar=.10; rin=estrella; escape=cortos; parrilla=angosta; techo2=negro; mold=0; toma=0; b.height=-.03; goma=whitewall
chanar      | capot=negro+dobles_negras; atras=puente; aleron=0; rin=lisa; parrilla=partida; cola=corrida; par=sin; escape=gordos; mold=0; frente2=faldon; f=.93; ar=.04; b.nose=-.04
espinillo   | techo2=vinilo; parrilla=ovalada; goma=banda; rin=plato; capot=costado; cola=ojo; lado=agallas; b.deck=-.09; b.roof_b=-.02; cp=.26; b.height=.02; mold=.42; faro_r=1.1
guayacan    | aleron=0; capot=invertida; escape=lateral; atras=persiana+pato_negro; f=.87; ar=.07; parrilla=partida; rin=multi; frente2=antifaz+faldon_negro; mold=0; par=negro; cola=finita
molle       | b.roof_b=-.02; b.deck=.07; capot=lomo; lado=branquia; rin=ocho; cola=vertical; escape=central; mold=0; parrilla=baja; b.height=-.05; b.hood=.01; par=fino
overa       | capot=trompetas; lado=ensanches; out=.05; ar=.09; f=.90; rin=malla; col=rimgold; atras=alto; aleron=0; frente2=faldon+cuatro_faros; par=sin; b.height=-.07; escape=lateral_negro; mold=0; toma=.6; cola=round
aromo       | capot=toma; rin=telefono; atras=ballena; aleron=0; lado=pollerin; cola=corrida; parrilla=baja; escape=gordo; mold=0; par=color
jacaranda   | capot=lomos; rin=turbina; techo2=vidrio; lado=branquia_negra; cola=round; b.hood=.02; b.roof_a=.015; atras=persiana; mold=0; escape=doble; b.height=-.02
curupi      | front=rect_chico; parrilla=partida; rin=tapa; techo2=corredizo; b.deck=-.07; b.roof_b=-.01; cola=finita; mold=.56; b.height=.03; cp=.12; par=fino
ibira       | lado=ensanches_abulonados; out=.055; ar=.06; af=.03; atras=alto; aleron=0; capot=rejillas; rin=ocho; col=rimgold; escape=costado_atras; frente2=faldon; par=sin; mold=0; b.height=-.04; techo2=boca; cola=cuatro
sombratoro  | b.deck=-.08; b.roof_b=.02; cp=.24; parrilla=angosta; rin=malla; techo2=vinilo; escape=doble_lado; mold=.44,.60; b.height=.02; front=rect; b.length=.10
viraro      | front=rect_doble; capot=invertida; techo2=negro; f=.92; ar=.05; atras=pato_negro; rin=estrella; escape=doble; cola=triple; mold=0; rejas=h; b.nose=.03
milagro     | capot=persianas_negras+trabas; lado=ensanches; out=.045; ar=.05; af=.02; atras=biplano; aleron=0; rin=multi; col=rimgold; escape=gordos; frente2=faldon_negro; par=sin; mold=0; b.height=-.05; cola=cuatro; parrilla=sin
araza       | capot=rejillas; parrilla=boca; aleron=0; atras=alto; rin=doble; escape=gordo; lado=pollerin; b.height=-.02; techo2=negro
guabiyu     | capot=toma; rin=ocho; col=rimgold; atras=biplano; aleron=0; lado=ensanches; out=.03; techo2=boca; escape=gordo; b.roof_b=-.03; b.deck=-.05; b.height=.03; frente2=auxiliares; parrilla=ranura
ubajay      | techo2=lona; parrilla=sin; rin=tres; cola=ojo; b.deck=-.07; b.roof_b=-.02; b.height=-.02; escape=central; b.length=-.12; faro_r=1
nangapiri   | parrilla=escudo; techo2=corredizo; rin=malla; capot=lomo; atras=pato; lado=branquia; escape=ovalados; b.roof_b=.05; b.deck=.03; reja_col=chrome; rejas=v

urutau      | parrilla=ovalada; rejas=c; capot=persianas; lado=branquia; rin=rayos; escape=costado_atras; par=sin; mold=0; cola=ojo; b.height=-.03
irupe       | techo2=lona; capot=filo; parrilla=escudo_alas; goma=banda; rin=lisa; lado=lanza; mold=0; cola=cohete; b.deck=-.07; b.roof_b=-.02; escape=doble; faro_r=1.1
flamenco    | parrilla=ovalada; rejas=c; capot=toma; lado=branquia; rin=rayos; escape=doble; atras=pato; par=sin; mold=0; b.length=.18; b.height=-.05; b.deck=.03; burbuja=1; cola=cohete; frente2=auxiliares
carau       | parrilla=trapecio; rejas=v; rin=turbina; lado=agallas; capot=lomos; cola=triple; b.deck=-.09; b.roof_b=-.02; techo2=vinilo; escape=doble_lado; b.height=.02
jabiru      | b.length=.22; b.roof_b=.10; b.deck=.03; parrilla=angosta; rin=lisa; capot=filo; escape=ovalados; cola=corrida; techo2=corredizo; goma=whitewall; mold=.52; b.height=.03; front=doble
tucan       | parrilla=baja; atras=persiana; rin=telefono; capot=rejillas; par=negro; escape=cuatro_central; cola=finita; mold=0; b.height=-.02; f=.95; ar=.04
guacamayo   | capot=trompetas; lado=ensanches; out=.05; ar=.07; f=.91; escape=lateral; par=sin; rin=ocho; atras=pato; mold=0; toma=0; b.height=-.05; parrilla=ovalada
nacunda     | parrilla=chica; capot=lomo; techo2=negro; rin=artillera; goma=redline; cola=ojo; mold=.42; b.roof_b=.05; b.deck=.02; frente2=cuernos; escape=doble_lado; faro_r=1.1; lado=agallas
aguapey     | parrilla=ovalada; rin=rayos; lado=agallas; par=sin; escape=central; cola=ojo; burbuja=1; mold=0; lama=0; capot=persianas
siriri      | par=sin; frente2=auxiliares; rin=ocho; escape=cuatro_central; lama=0; capot=trompetas; atras=pato; lado=ensanches; out=.04; ar=.05; mold=0; parrilla=chica; techo2=corredizo; f=.94
yaguarundi  | parrilla=trapecio; rin=estrella; col=rimgold; f=.92; ar=.07; techo2=vidrio; escape=tres; cola=round; par=fino; mold=0; b.nose=-.03; atras=persiana
macagua     | atras=puente; lama=0; capot=negro; frente2=faldon; par=sin; rin=tapa; escape=alto; cola=corrida; lado=pollerin; mold=0; b.height=-.03; b.length=.15; parrilla=sin
cisne       | front=apilados; atras=auxilio; lado=polleras; goma=banda; cola=cohete; capot=filo; par=grueso; rin=lisa; rejas=v; mold=.50
gaviota     | lado=lanza; mold=0; frente2=balas; techo2=visera; goma=banda; rejas=d; cola=round; rin=plato; b.height=-.04; b.deck=-.03
albatros    | b.length=.35; techo2=vinilo; parrilla=escudo_alas; rejas=v; rin=artillera; cola=corrida; frente2=cuernos; mold=.42,.62; b.height=.05; goma=whitewall; lado=estribo_cromado

tigre       | parrilla=grande; rejas=v; reja_col=chrome; capot=lomos; escape=cuatro_central; atras=difusor; rin=turbina; techo2=negro; b.hood=.01
ocelote     | parrilla=escudo; lado=branquia_negra; capot=rejillas; atras=pato; escape=ovalados; rin=tres; b.height=-.03; b.deck=-.04
gatopardo   | parrilla=ranura; techo2=lona; rin=malla; lado=branquia; escape=doble; b.deck=-.09; b.roof_b=-.03; cola=finita
margay      | capot=toma_negra; atras=alto_carbono; aleron=0; frente2=canards; rin=multi; col=rimbronze; escape=tres; parrilla=boca; lado=pollerin_negro; b.height=-.04; techo2=boca
aguarache   | rin=telefono; cola=finita; lado=branquia_negra; escape=cuatro_central; parrilla=baja; mold=0; techo2=corredizo; b.height=-.02
zorrogris   | aleron=0; atras=biplano; lado=ensanches; out=.045; ar=.06; rin=turbina; col=rimwhite; escape=central; lama=0; capot=toma; mold=0; b.length=.12; cola=cuatro; par=sin
puye        | techo2=negro; rin=tapa; cola=corrida; par=color; escape=doble; atras=pato; lado=franja_negra; mold=0; b.deck=.05; b.height=.03; parrilla=angosta
huillin     | parrilla=grande; escape=tres; atras=pato_negro+difusor; rin=doble; col=rimbronze; lado=ensanches; out=.03; ar=.05; techo2=negro; lama=0; capot=persianas_negras; b.height=.04; b.length=-.10; cola=barras
lobito      | parrilla=sin; rin=tapa; atras=pato; escape=uno_central; techo2=vidrio; lado=branquia; b.length=.14; b.height=-.02
pecari      | parrilla=partida; rin=turbina; atras=difusor_grande; techo2=negro; escape=ovalados; lama=0; capot=lomos; b.height=.02; b.deck=.05
tapir       | atras=alto_carbono; aleron=0; frente2=canards; lado=ensanches; out=.04; ar=.05; escape=alto; rin=malla; parrilla=grande; lama=0; capot=toma; f=.95
aullador    | parrilla=partida; rejas=v; capot=lomos; escape=doble; rin=tres; techo2=negro; atras=pato; b.height=.02; b.deck=-.05
huina       | capot=toma_negra; lado=ensanches; out=.03; ar=.03; atras=biplano; aleron=0; rin=ocho; col=rimbronze; parrilla=grande; escape=gordos; frente2=labio_carbono; b.roof_b=.02
pudu        | capot=rejillas+trabas; atras=alto_carbono+difusor_grande; aleron=0; frente2=canards+gancho; escape=uno_central; lado=ensanches_abulonados; out=.05; ar=.06; af=.02; rin=malla; techo2=boca; parrilla=boca; b.height=-.05
taruca      | capot=shaker; parrilla=boca; escape=gordos; f=.94; ar=.06; atras=pato_negro; lado=pollerin_negro; rin=estrella; toma=0; aleron=0
'''
def _v(v):
    v = v.strip()
    if ',' in v: return [float(q) for q in v.split(',')]
    try: return float(v) if '.' in v else int(v)
    except ValueError: return v
RASGOS = {q.split('|')[0].strip(): {a.split('=')[0].strip(): _v(a.split('=')[1]) for a in q.split('|')[1].split(';')} for q in T.strip().split('\n') if q.strip()}
RUEDA = ('f', 'ar', 'af', 'out', 'rin', 'col', 'goma')
def ruedas(car, id):
    """Datos de ruedas que lee el juego. La trasera (wheel_r) no cambia: es la que usa la física."""
    r = RASGOS.get(id, {}); [car.pop(k, None) for k in ('wheel_f', 'wide_r', 'wide_f', 'out', 'rim', 'rim_col', 'tire')]
    if r.get('f', 1) != 1: car['wheel_f'] = round(car['wheel_r'] * r['f'], 3)
    for a, b in (('ar', 'wide_r'), ('af', 'wide_f'), ('out', 'out'), ('rin', 'rim'), ('col', 'rim_col'), ('goma', 'tire')):
        if r.get(a): car[b] = r[a]
