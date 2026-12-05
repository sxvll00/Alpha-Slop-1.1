---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 01 Visión y bucle de juego
↑ [[00 Índice Lanzamiento]]

## La idea en una frase
Lanzas un objeto hacia arriba. Cuanto **más lejos llega** y **más fuerte se rompe**, más probable es que suelte una **mascota rara**. Para lanzar más fuerte tienes que **farmear stats**.

## Pilares
1. **Un botón que siempre apetece pulsar.** El lanzamiento tiene que sentirse bien: sube, cae, explota y aparece la mascota.
2. **Progreso visible.** Cada stat, cada mascota y cada rebirth suben un número que ves en pantalla.
3. **El siguiente bioma siempre está a la vista.** El candado muestra la altura que te falta.
4. **Colección.** Cada bioma tiene su tabla de mascotas y completar la colección es un objetivo por sí mismo.

## Bucle principal
```mermaid
flowchart LR
  A[Entrenar stats] --> B[Lanzar objeto]
  B --> C{Altura × Rotura}
  C --> D[Suerte]
  D --> E[Mascota]
  E --> F[Equipar mascotas]
  F -->|más mult. de entreno| A
  B --> G[Récord de altura]
  G -->|desbloquea| H[Siguiente bioma]
  H -->|mascotas mejores| E
  A -->|stats suficientes| I[Rebirth]
  I -->|+50% entreno permanente| A
```

1. **Entrenar** → [[02 Stats]]
2. **Lanzar** → [[03 Lanzamiento y rotura]]
3. **Recibir mascota** → [[05 Suerte y rarezas]]
4. **Equipar** → [[06 Mascotas]]
5. **Subir de bioma / Rebirth** → [[07 Rebirth y progresión]], [[10 Biomas (índice)]]

## Bucles por escala de tiempo
| Escala | Qué hace el jugador | Recompensa |
|---|---|---|
| Segundos | Clic en entrenar, lanzar | +stat, una mascota |
| Minutos | Equipar mejores mascotas, cambiar de bioma | Multiplicador más alto |
| Horas | Rebirth, completar biomas | +50 % permanente, colección |
| Días | Secreto de Cosmos, leaderboard | Prestigio |

## Género y referencias
Es un simulador de entrenar, conseguir mascotas y hacer rebirth, como tantos de Roblox. Lo que lo diferencia es el **lanzamiento físico** y que la **altura decide la rareza**.
