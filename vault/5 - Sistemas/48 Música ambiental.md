---
tags: [juego-lanzamiento, sistema]
estado: programado v0.7
---
# 48 Música ambiental
↑ [[00 Índice]] · Código: `StarterPlayerScripts/Musica` · Config: `Config.Musica`

Cada zona tiene su canción. Al cruzar de una zona a otra la música cambia con un **fundido cruzado** (la vieja baja mientras la nueva sube, 2,5 s). Si vuelves a una zona, su canción sigue por donde iba.

| Dónde | Clave en Config.Musica.Tracks | Canción (biblioteca de Roblox) | Ambiente |
|---|---|---|---|
| 🏠 Lobby | `Lobby` | Wonderment | alegre, bienvenida |
| 🏪 Mercado | `Mercado` | Hip Sway | animada |
| 🏋️ Entrenamiento | `Entrenamiento` | Rise Above | energía |
| 🐾 Granjas | `Granjas` | Floating On Air | tranquila |
| 🌙 Lobby y granjas de noche | `Noche` | Unwind Your Mind | suave |
| 🏜️ Isla Desierto | `Desierto` | Beyond The Ganges | aire oriental |
| ❄️ Isla Tundra | `Tundra` | Winter Longing | fría |
| 🌋 Isla Volcán | `Volcan` | Dark Ambition | tensión |
| 🌌 Isla Cosmos | `Cosmos` | Star Birth | espacial |

## Cambiar una canción
1. En Studio: **Toolbox > Audio > Music** (o el Creator Store en la web), busca una canción y copia su número.
2. En `Config.Musica.Tracks`, cambia el `id` de esa zona. `id = 0` = zona sin música.
3. `vol` ajusta el volumen de esa pista; `Config.Musica.Volume` el general.

> [!warning] Probar los ids antes de publicar
> Los ids vienen de la biblioteca de música con licencia que Roblox subió y que puede usar cualquier juego, pero no se han podido escuchar desde aquí. Si una zona se queda muda en Studio, cambia su id.

## Detalles
- La zona se decide con `Formulas.MundoAt` (islas) y `Formulas.AreaAt` (zonas de `Config.Map.Areas`).
- En la cinemática de lanzamiento la música baja a `CinematicDuck` (25 %).
- Ajustes ⚙️ → 🎵 Música Sí/No (se guarda con los datos del jugador). Los efectos de sonido tienen su propio interruptor (🔊).
