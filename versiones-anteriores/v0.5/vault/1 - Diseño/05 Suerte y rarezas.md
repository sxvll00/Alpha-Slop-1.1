---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 05 Suerte y rarezas
↑ [[00 Índice]] · Fórmula: [[04 Fórmulas#Suerte]]

## Rarezas
| Rareza | Tier | Color | Peso base típico |
|---|---|---|---|
| Común | 0 | gris `#C8C8C8` | 300–600 |
| Raro | 1 | azul `#50A0FF` | 80–100 |
| Épico | 2 | morado `#AA50FF` | 15–18 |
| Legendario | 3 | naranja `#FFB428` | 4 |
| Mítico | 4 | rojo `#FF3C5A` | 0,8 |
| Secreto | 5 | negro `#141414` | 0,002 (solo en [[15 Cosmos]]) |

## Cómo se decide la mascota
1. Se calcula la **suerte** con la puntuación del lanzamiento y la altura justa del bioma.
2. Cada mascota del bioma recibe un peso: `peso_base · suerte^(tier · 0,7)`.
3. Se elige una al azar según los pesos.

## Suerte en la práctica (tabla de [[11 Pradera]])
| Tu puntuación frente a la justa | Suerte | Raro | Épico | Legendario | Mítico |
|---|---|---|---|---|---|
| 0,09× o menos | 0,3 | 1/27 | 1/337 | 1/2.938 | 1/34.117 |
| 1× | 1 | 1/12 | 1/67 | 1/250 | 1/1.250 |
| 4× | 2 | 1/8 | 1/28 | 1/64 | 1/196 |
| 16× o más (tope) | 4 | 1/6 | 1/13 | 1/18 | 1/34 |

Cada bioma tiene su tabla completa en su nota ([[11 Pradera]], [[12 Desierto]]…).

## Por qué hay tope de suerte
Sin tope, al volver a Pradera con stats de Cosmos sacarías un Mítico casi siempre. Con el tope en 4:
- Volver a un bioma viejo **sigue sirviendo** para completar la colección (el Mítico sale 1/34).
- Pero las mascotas del bioma siguiente multiplican mucho más, así que **conviene avanzar**.

## Por qué hay suelo de suerte
Con suerte 0,3, aunque vayas muy infra-nivelado, sigue saliendo algo. Eso permite "colarse" en un bioma nuevo en cuanto se desbloquea.

## Ideas
- ✅ Los [[42 Objetos lanzables y monedas|objetos lanzables]] ya multiplican la suerte después del tope (hasta ×2).
- Pociones de suerte (×2 durante 15 min), con la misma idea. Ver [[30 Monetización]].
- Un "pity": garantizar un Legendario cada X lanzamientos sin ninguno.
- Anuncio en el servidor cuando alguien saca un Mítico o un Secreto.
