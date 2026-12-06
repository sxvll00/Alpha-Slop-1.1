---
tags: [juego-lanzamiento, sistema]
estado: programado v0.7
---
# 49 Guía, premio diario, códigos y amigos
↑ [[00 Índice]] · Código: `StarterPlayerScripts/Tutorial`, `GameServer` (ClaimDaily, FinishTutorial, RedeemCode), `ClientUI`

## 🧭 Guía de los primeros pasos (Tutorial)
Para quien entra por primera vez. Un panel arriba dice qué hacer y una **flecha de luz** lleva hasta el sitio:
1. Ir a la Zona de Entrenamiento.
2. Entrenar 15 veces (`Config.Tutorial.TrainGoal`).
3. Pulsar 🚀 LANZAR.
4. Abrir 🐾 Mascotas y equipar la mascota.

Cada paso se completa solo. Al terminar: **+500 monedas** (`Config.Tutorial.RewardCoins`, lo que cuesta la Caja) y un cartel con el siguiente objetivo (300 m → Desierto). Se puede saltar. Los jugadores que ya habían lanzado antes de la v0.7 no la ven.

## 🎁 Premio diario
- 7 días seguidos (`Config.DailyRewards`). Si te saltas un día, la racha vuelve al día 1. Se renueva a las 00:00 UTC.
- Cada premio da monedas fijas **más lo que ganarías en N lanzamientos** con tu poder actual, así sirve igual al principio que al final.
- Día 7: **Huevo Quimera gratis** (con su animación).
- La ventana se abre sola al entrar si hay premio, y "Más" lleva un punto rojo.

## 🎟️ Códigos
- Menú Más → Códigos. Se definen en `Config.Codigos` (monedas y/o huevo, caducidad opcional con `expires`).
- Cada jugador puede usar cada código una vez. El texto solo lo compara el servidor: nadie más lo ve, así que no hace falta el filtro de chat.
- Códigos de lanzamiento: `LANZAMIENTO` (1.000 monedas), `SLOP` (500), `QUIMERA` (Huevo Quimera).

## 👥 Jugar con amigos
- +10 % al entrenamiento por cada amigo en el servidor, hasta +30 % (`Config.FriendBoost`). Sale en la barra de info (👥 +20 %).
