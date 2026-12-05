---
tags: [juego-lanzamiento, sistema]
estado: programado v0.2
---
# 41 Fusión de mascotas
↑ [[00 Índice]] · [[06 Mascotas]]

**5 mascotas iguales** (ni doradas ni equipadas) se convierten en **1 Dorada** con `mult × 1,5`.

| Ejemplo | Normal | Dorada |
|---|---|---|
| Unicornio | ×1,6 | ×2,4 |
| Mamut Eterno | ×7 | ×10,5 |
| Dios Estelar | ×45 | ×67,5 |

## Cómo se usa
1. Abre **Mascotas** y pulsa **Modo: Equipar** para que cambie a **Modo: Fusionar** (se pone amarillo).
2. Haz clic en cualquier mascota. Si tienes 5 iguales sin equipar, se fusionan.
3. La Dorada aparece con ★ y borde dorado.

## Detalles
- Config: `Config.Fusion.Amount = 5`, `Config.Fusion.GoldenMult = 1.5`.
- Se guarda como `{ id, name, golden = true }`. El multiplicador real se calcula con `Formulas.OwnedPetMult`.
- Las equipadas no se usan, para que no pierdas una mascota sin querer.
- Las doradas no se pueden volver a fusionar. Más adelante podría haber "Arcoíris": 5 doradas → ×2.

## Por qué
Le da uso a los duplicados y hace que farmear un bioma viejo siga valiendo la pena.
