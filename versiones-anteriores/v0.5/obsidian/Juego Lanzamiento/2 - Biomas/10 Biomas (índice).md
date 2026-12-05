---
tags: [juego-lanzamiento, bioma]
estado: borrador v0.1
---
# 10 Biomas (índice)
↑ [[00 Índice Lanzamiento]]

Cada bioma es una **fase** del juego, con su propia tabla de mascotas y rarezas. Se desbloquean por [[07 Rebirth y progresión#Récord de altura|récord de altura]].

| # | Bioma | Desbloqueo (récord) | Altura justa | Suerte máx. desde | Mascota top |
|---|---|---|---|---|---|
| 1 | [[11 Pradera]] | 0 m | 50 | 800 | Trébol Vivo (Mítico ×2,2) |
| 2 | [[12 Desierto]] | 300 m | 400 | 6.400 | Faraón Momia (Mítico ×3,5) |
| 3 | [[13 Tundra]] | 2.500 m | 3.000 | 48.000 | Mamut Eterno (Mítico ×7) |
| 4 | [[14 Volcán]] | 20.000 m | 25.000 | 400.000 | Titán Magma (Mítico ×16) |
| 5 | [[15 Cosmos]] | 200.000 m | 250.000 | 4.000.000 | ??? (Secreto ×100) |

- **Altura justa** (`reqAltura`): con esa [[04 Fórmulas#Puntuación|puntuación]] la suerte vale 1.
- **Suerte máx. desde**: puntuación con la que llegas al tope de suerte (×4).
- Los umbrales crecen ~×8–10 por bioma.

## Cómo añadir un bioma
1. Añade una entrada en `Config.Biomes` ([[21 Config (código)]]) con `id`, `unlock`, `reqAltura` y `pets`.
2. No hay que tocar nada más del código. El botón aparece solo.
3. (Opcional) Construye la zona en el mapa y teletransporta al jugador en `SetBiome` ([[24 GameServer (código)]]).

## Ideas de biomas futuros
- Océano/Abismo (lanzas **hacia abajo**: ¿mecánica invertida?)
- Cielo de nubes, entre Tundra y Volcán
- Dimensión de caramelo (evento de temporada)
