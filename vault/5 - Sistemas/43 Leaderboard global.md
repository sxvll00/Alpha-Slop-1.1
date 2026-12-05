---
tags: [juego-lanzamiento, sistema]
estado: programado v0.2
---
# 43 Leaderboard global
↑ [[00 Índice]] · [[07 Rebirth y progresión#Récord de altura]]

- Es un **cartel físico** ("🏆 TOP ALTURA") que el servidor crea en `Config.Leaderboard.Pos` (por defecto `0, 10, -40`).
- Muestra el **top 10** de récord de altura de **todos los servidores**, usando un OrderedDataStore (`BestHeight_v1`).
- Se actualiza cada 60 s.
- El récord se sube al leaderboard cada vez que se guardan tus datos: cada 2 min, al salir y al cerrar el servidor ([[23 DataManager (código)]]).

## Notas
- OrderedDataStore solo guarda enteros, así que la altura se redondea hacia abajo.
- En Studio necesita API Services activado, como el DataStore normal.
- Los nombres se buscan con `GetNameFromUserIdAsync` y se guardan en caché.

## Ideas
- [ ] Más leaderboards: rebirths, mascotas Míticas, monedas.
- [ ] Leaderboard "sin gamepasses" (ver [[30 Monetización#Principios]]).
- [ ] Recompensa semanal para el top 3.
