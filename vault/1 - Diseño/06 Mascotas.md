---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 06 Mascotas
↑ [[00 Índice]]

## Para qué sirven
Cada mascota tiene un **multiplicador** (`mult`). Las mascotas **equipadas** suben el [[04 Fórmulas#Multiplicador de entreno|multiplicador de entreno]]:
`bonus = 1 + Σ(mult − 1)`

## Reglas
| Regla | Valor | Config |
|---|---|---|
| Máximo equipadas | 3 | `Config.MaxEquippedPets` |
| Inventario máximo | 100 | `Config.MaxInventory` |
| Si el inventario está lleno | El drop se pierde y aparece "(Inventario lleno)" | |
| Equipar / desequipar | Clic en la mascota (toggle) | `Remotes.EquipPet` |

Cada mascota guardada tiene un **id único** (GUID), así puedes tener varias iguales.

## Mascotas por bioma (resumen)
| Bioma | Común | Raro | Épico | Legendario | Mítico | Secreto |
|---|---|---|---|---|---|---|
| [[11 Pradera]] | Conejo ×1,05 · Pollito ×1,08 | Zorro ×1,15 | Ciervo ×1,3 | Unicornio ×1,6 | Trébol Vivo ×2,2 | |
| [[12 Desierto]] | Escorpión ×1,25 · Camello ×1,3 | Fénec ×1,45 | Esfinge ×1,8 | Escarabajo Sol ×2,5 | Faraón Momia ×3,5 | |
| [[13 Tundra]] | Pingüino ×1,8 · Foca ×1,9 | Lobo Ártico ×2,3 | Yeti ×3 | Fénix de Hielo ×4,5 | Mamut Eterno ×7 | |
| [[14 Volcán]] | Salamandra ×3 | Golem de Lava ×4 | Dragón Rojo ×6 | Ifrit ×10 | Titán Magma ×16 | |
| [[15 Cosmos]] | Alien ×6 | Cometa ×9 | Nebulosa ×14 | Agujero Negro ×25 | Dios Estelar ×45 | ??? ×100 |

Las comunes de cada bioma superan a la Épica del anterior más o menos. Eso empuja a avanzar.

## Pendiente
- [ ] Modelos 3D y que las mascotas te sigan en el mundo.
- [ ] Botón "equipar mejores".
- [ ] Borrar mascotas o borrar varias a la vez.
- [x] Fusión: 5 iguales se convierten en una Dorada con ×1,5 de mult → [[41 Fusión de mascotas]]
- [ ] Intercambio entre jugadores (cuidado con los duplicados y el DataStore).

## Granja (v0.4)
Además de equiparlas, puedes tener hasta 10 mascotas viviendo en tu parcela del mapa: ver [[47 Granjas de mascotas]].
