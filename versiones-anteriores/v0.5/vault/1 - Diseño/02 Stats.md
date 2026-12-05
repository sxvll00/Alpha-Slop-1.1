---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 02 Stats
↑ [[00 Índice]] · Ver también [[04 Fórmulas]]

Hay tres stats que se farmean **haciendo clic dentro de su zona de la granja**. Cada clic suma `+1 × multiplicador de entreno` (ver [[06 Mascotas]] y [[07 Rebirth y progresión]]), o ×1,3 usando un aparato. Fuera de las zonas no se gana nada (ver [[40 Zonas de entrenamiento]]).

## 💪 Fuerza
- **Qué hace:** es el motor principal de la **altura** del lanzamiento.
- **Fórmula:** `10 · (1 + Fuerza)^0.6`
- **Sensación:** "lanzo más alto".
- Sale en el leaderboard.

## 🏃 Agilidad
- **Qué hace:**
  1. **Altura extra**, hasta ×2, con rendimiento decreciente: `1 + Agi / (Agi + 500)`.
     - Con 500 de Agilidad ya tienes ×1,5, y con 5.000 tienes ×1,91.
  2. **Lanzas más seguido**: el cooldown baja de 3 s hasta un mínimo de 0,6 s.
     - `cooldown = 3 / (1 + √Agi / 10)`
- **Sensación:** "lanzo más veces por minuto". Cuantos más lanzamientos, más tiradas de mascota.

## 🛡️ Dureza
- **Qué hace:** el **factor de rotura**. Multiplica la altura para calcular la puntuación que decide la suerte.
- **Fórmula:** `1 + √Dureza / 20`
  - Con 100 de Dureza es ×1,5, con 10.000 es ×6 y con 1.000.000 es ×51.
- **Visual:** la explosión al romperse es más grande (radio `4 × rotura`, máximo 30).
- **Sensación:** "se rompe más fuerte, salen mejores mascotas". No te sube el récord, pero sí la suerte.

## ¿Por qué tres stats?
| Stat | Afecta al récord (desbloqueos) | Afecta a la suerte | Afecta a la velocidad |
|---|---|---|---|
| Fuerza | ✅ mucho | ✅ | ❌ |
| Agilidad | ✅ hasta ×2 | ✅ | ✅ |
| Dureza | ❌ | ✅ mucho | ❌ |

Así nunca hay una única stat que lo haga todo. Para avanzar de bioma hace falta Fuerza, y para sacar mascotas raras dentro del bioma interesa la Dureza.

## Anti-autoclicker
El servidor solo acepta un clic de entreno cada **0,15 s** (`Config.TrainCooldown`). Eso da como máximo unos 6 clics por segundo.

## Multiplicadores de entreno
- [[40 Zonas de entrenamiento]]: fuera de zona ×0, dentro ×1, en un aparato ×1,3.
- [[44 Auto-entrenar y auto-lanzar]]: entreno automático cada 0,5 s (gamepass).
