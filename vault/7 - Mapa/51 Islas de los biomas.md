---
tags: [juego-lanzamiento, mapa, biomas]
estado: programado v0.6
---
# 51 Islas de los biomas
↑ [[00 Índice]] · Granja: [[50 La granja (mapa)]]

Cada bioma (Desierto, Tundra, Volcán, Cosmos) es una isla flotante con **la misma forma y distribución que la granja**: la parte llana mide 300 × 240 studs (X -150..150, Z -120..120) y alrededor hay un borde con colinas y roca colgando. La construye **BiomeBuilder**; los números están en `Config.Mundos`.

```
+------------------+---------------------+---------------------------+
|  🏪 MERCADO      |   🏠 LOBBY          |  🏋️ ENTRENAMIENTO          |
|  4 puestos       |   monolito, spawn   |  💪 fuerza (izquierda)     |
|                  |   y portal de vuelta|  🛡️ dureza + cascada (fondo)|
+------------------+---------------------+  ⚡ agilidad (derecha)     |
|  🗿 EXPLANADA: monumento del bioma y atrezo   |                     |
+-----------------------------------------------+---------------------+
```

| Zona | Sitio (relativo al centro de la isla) | Qué hay |
|---|---|---|
| 🏠 Lobby | plaza en (2.5, -50), spawn en (2.5, -30) | monolito con el nombre del mundo, portal de vuelta a la granja en (34, -46) |
| 🏪 Mercado | plaza en (-100, -60) | Tienda, Rebirth, Gamepasses y Biomas (abren las mismas ventanas que en la granja) |
| 🏋️ Entrenamiento | plaza en (81, 0) | 💪 (107, -80) · ⚡ (107, 80) · 🛡️ (122, 0) con acantilado y cascada del color del mundo |
| 🗿 Explanada | monumento en (-45, 62) | pirámide, fortaleza de hielo, volcán o planeta; oasis (desierto), lago helado (tundra), ríos de lava (volcán) |

- Entre zonas hay muros bajos de la piedra del bioma en las mismas líneas que los setos de la granja.
- Las zonas de entreno son cuadradas (`size` en Config.Mundos.<id>.zones); entrenas estando dentro.
- El atrezo se reparte por toda la isla evitando plazas, caminos, muros, zonas y monumento.
