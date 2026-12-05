---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 07 Rebirth y progresión
↑ [[00 Índice Lanzamiento]]

## Récord de altura
- Se guarda la **altura** más alta lograda (`BestHeight`), **sin** contar la rotura.
- Es lo que **desbloquea biomas**. Ver la tabla en [[10 Biomas (índice)]].
- Sale en el leaderboard como "Récord".

## Desbloqueo de biomas
- Al superar el umbral, el popup dice "¡Bioma desbloqueado: X!".
- Te cambias de bioma con los botones de la derecha. Los bloqueados muestran 🔒 y la altura que necesitas.
- Puedes volver a cualquier bioma desbloqueado para completar la colección.

## Rebirth
| | |
|---|---|
| **Coste** | `1000 · 2,5^rebirths` de stats totales |
| **Pierdes** | Fuerza, Agilidad y Dureza (vuelven a 0) |
| **Conservas** | Mascotas, récord, biomas desbloqueados y bioma actual |
| **Ganas** | +50 % de entreno permanente (se suma) |

| Rebirth nº | Coste | Mult. de entreno (sin mascotas) |
|---|---|---|
| 1 | 1.000 | ×1,5 |
| 2 | 2.500 | ×2 |
| 3 | 6.250 | ×2,5 |
| 5 | 39.062 | ×3,5 |
| 10 | 3,8M | ×6 |
| 20 | 36B | ×11 |

## Dudas de diseño
- ¿Debería el rebirth **resetear el récord**? Ahora mismo no lo hace, y el rebirth sirve solo para entrenar más rápido. Ver [[32 Preguntas abiertas]].
- ¿Añadir "super rebirths" o una tienda de puntos de rebirth más adelante?
