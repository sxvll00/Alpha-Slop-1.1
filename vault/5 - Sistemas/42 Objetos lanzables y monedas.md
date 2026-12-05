---
tags: [juego-lanzamiento, sistema]
estado: programado v0.2
---
# 42 Objetos lanzables y monedas
↑ [[00 Índice]] · [[03 Lanzamiento y rotura]] · [[05 Suerte y rarezas]]

## Monedas 🪙
- Cada lanzamiento da `max(1, floor(√puntuación))` monedas (`Config.CoinMult` para ajustarlo).
- Ejemplos: con una puntuación de 100 ganas 10 🪙, con 1M ganas 1.000 🪙 y con 100M ganas 10.000 🪙.
- **No** se pierden con el [[07 Rebirth y progresión|rebirth]].

## Objetos
Se compran **en orden** y siempre lanzas el mejor que tengas.

| Objeto | Coste | Altura | Suerte |
|---|---|---|---|
| Huevo | gratis | ×1 | ×1 |
| Caja | 500 | ×1,10 | ×1,15 |
| Cofre | 10.000 | ×1,25 | ×1,35 |
| Huevo Dorado | 250.000 | ×1,45 | ×1,60 |
| Meteorito | 10M | ×1,75 | ×2 |

- **Altura**: multiplica la altura, así que también ayuda al récord y a desbloquear biomas.
- **Suerte**: se aplica **después** del tope de suerte (4). Con el Meteorito, la suerte máxima real es 8.
- Cada objeto tiene un color distinto en la animación. Más adelante se cambiará por un modelo de verdad.

## Cómo se usa
Botón **"Mejorar a X (coste 🪙)"** a la izquierda. Si no te llega, te dice cuántas monedas te faltan.
