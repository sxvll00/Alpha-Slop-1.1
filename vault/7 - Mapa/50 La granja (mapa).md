---
tags: [juego-lanzamiento, mapa]
estado: programado v0.6
---
# 50 La granja (mapa)
↑ [[00 Índice]] · Reglas: [[40 Zonas de entrenamiento]] · Granjas: [[47 Granjas de mascotas]] · Código: [[28 MapBuilder (código)]]

> [!info] v0.4: mapa rediseñado por zonas según el boceto (cada rectángulo del dibujo es una zona).

> [!note] v0.6 (Slop ALPHA 1.1): el mapa por zonas va sobre el código nuevo (mundos, Mascotas3D, huevos, evolución).
> - La distribución la construye **MapaZonas** (lobby, mercado con ranking, plaza de entrenamiento y granjas). **MapBuilder** pone el suelo de Terrain y las 3 zonas de entreno nuevas (gimnasio, pista y manantial con cascada), giradas para que su entrada mire a la plaza de entrenamiento.
> - El **Portal de Mundos** está en el lobby, a la derecha del spawn (Config.HubPortal = 34, 0, -46).
> - **Granjas**: en tu parcela pasean en 3D tus 10 mejores mascotas que no llevas equipadas (aforo = Config.PetFarm). Las dibuja cada cliente (LocalScript **MascotasGranja**); el servidor (**PetFarms**) solo publica la lista en la parcela.
> - Las **islas de los biomas** tienen la misma distribución: ver [[51 Islas de los biomas]].

El mapa es una granja vallada de **300 × 240 studs** dividida en 4 zonas por setos bajos, con huecos donde pasan los caminos.

![[plano-granja.png]]

## Distribución (vista desde arriba, el norte es -Z)
```
+------------------+---------------------+---------------------------+
|  🏪 MERCADO      |   🏠 LOBBY          |  🏋️ ZONA DE ENTRENAMIENTO  |
|  tienda, ranking |   spawn, caminos    |  💪 gimnasio (izquierda)   |
|  y compras       |   y piedras de viaje|  🛡️ cascada (fondo, centro)|
+----+-----+-----+-+---------------------+  ⚡ agilidad (derecha)     |
| 🐾1 | 🐾2 | 🐾3 | 🐾4   granjas de mascotas  |                        |
+----+-----+-----+------------------------+---------------------------+
```

| Zona | X | Z | Qué hay |
|---|---|---|---|
| 🏪 Mercado | -150 a -55 | -120 a 0 | 4 puestos de compra, ranking global con podio, fuente |
| 🏠 Lobby | -55 a 60 | -120 a 0 | spawn en (2.5, -50), poste de direcciones, piedras de viaje, granero, silo, huerto, pozo |
| 🏋️ Entrenamiento | 60 a 150 | -120 a 120 | plaza con trofeo + 💪 Fuerza (norte) · 🛡️ Dureza (este, al fondo) · ⚡ Agilidad (sur) |
| 🐾 Granjas | -150 a 60 | 0 a 120 | camino de las parcelas (z 0 a 10) y 4 parcelas de 46 × 105 |

## 🏠 Lobby (donde apareces)
- **Plaza redonda** con el spawn en el centro.
- **Poste de direcciones** justo delante del spawn: "◀ 🏪 MERCADO", "🏋️ ENTRENAR ▶", "▼ 🐾 GRANJAS".
- **Caminos con luces de colores** ("sigue las luces"): dorado al Mercado (oeste), rojo a Entrenamiento (este) y verde a las Granjas (sur).
- **Piedras de viaje** alrededor del spawn (pulsa **E**): 🏪 Mercado, 🏋️ Entrenamiento y 🐾 Mi granja (te deja en la puerta de tu parcela).
- Decorado: cartel "🌾 GRANJA DE LANZAMIENTO 🌾", granero rojo, silo, heno, huerto, pozo, farolas, bancos y flores.

## 🏪 Mercado (tienda, ranking y compras)
Plaza empedrada con una fuente en el centro. Cada puesto tiene tendero, toldo a rayas y un cartel. Al pulsar **E** en el mostrador se abre la ventana correspondiente:

| Puesto | Abre | Dónde |
|---|---|---|
| 🛒 TIENDA | ventana Tienda (objetos lanzables) | norte, derecha |
| 🔄 REBIRTH | ventana Rebirth | norte, izquierda |
| 💎 GAMEPASSES | ventana Auto (auto-entrenar / auto-lanzar) | sur, derecha |
| 🌍 BIOMAS | ventana Biomas | sur, izquierda |

- **🏆 Ranking global** en la pared oeste, mirando a la plaza, con un podio de oro, plata y bronce delante ([[43 Leaderboard global]]).
- Piedra "🏠 Volver al lobby" junto a la entrada.
- Para añadir un puesto: llama a `stall(...)` en `buildMercado` con el nombre de una ventana del cliente.

## 🏋️ Zona de Entrenamiento
Entras desde el lobby por el arco "🏋️ ZONA DE ENTRENAMIENTO" a una plaza con un **trofeo gigante** y un poste que indica: ◀ Fuerza · ▲ Dureza · Agilidad ▶. Caminos de luces llevan a cada sub-zona.

### 🛡️ Cascada del Maestro (al fondo, en el centro)
**Cascada grande** (16 de ancho y casi 40 de alto) cayendo desde un acantilado pegado a la valla este, con niebla, cortina de gotas, árboles encima y un estanque de agua de verdad (Terrain). Aparatos:
- **Meditar bajo la cascada**: roca plana en el estanque, bajo el agua (salpica en cada clic).
- **Roca de meditación** junto al estanque.
- **El Maestro**: anciano sabio con túnica y barba blanca que te da con su **bastón** en el abdomen para endurecerte (personaje neutro, sin estereotipos).
- **Tronco de golpes** (makiwara) que se tambalea en cada golpe.

### 💪 Gimnasio de la Granja (a la izquierda)
Suelo oscuro tipo goma. 2 barras de dominadas, press de banca, neumático gigante de tractor, rack de mancuernas y heno.

### ⚡ Pista de Agilidad (a la derecha)
2 cintas de correr, 2 esterillas de yoga, escalera de agilidad con conos y vallas de salto.

## 🐾 Granjas de mascotas (abajo)
4 parcelas en fila con la puerta hacia el camino. Cada jugador recibe una al entrar; el arco de la puerta pone "🐾 Granja de *nombre*" y un cartel junto al camino muestra el aforo ("🐾 7/10"). Dentro: caseta del color de la parcela, comedero, bebedero, heno, flores y tus mascotas paseando. Todo el detalle en [[47 Granjas de mascotas]].

## Cómo cambiarlo
Todo el mapa sale de [[28 MapBuilder (código)]] cada vez que arranca el servidor.
- Rectángulos de las zonas, spawn y destinos de las piedras de viaje: `Config.Map`.
- Zonas de entrenamiento (las que cuentan para ganar stats): `Config.Zones`. Si mueves una, mueve también su construcción en MapBuilder (cada sub-zona se construye en su propio marco: basta con cambiar el centro).
- Número de parcelas y aforo: `Config.PetFarm`.
- Ranking: `Config.Leaderboard.Pos` y `LookAt`.
- Si prefieres construir el mapa a mano en Studio, deja los aparatos, puestos, piedras y parcelas con sus nombres y atributos y quita la llamada a `MapBuilder.Build()`.
