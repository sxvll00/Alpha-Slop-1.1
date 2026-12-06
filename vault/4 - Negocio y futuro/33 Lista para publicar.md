---
tags: [juego-lanzamiento, negocio]
estado: v0.7
---
# 33 Lista para publicar (público de 9 a 16 años)
↑ [[00 Índice]]

Lo que hay que hacer **en Studio y en el Creator Hub** antes de abrir el juego al público. El código ya está preparado para todo esto.

## Normas de Roblox para menores
- [ ] **Cuestionario de clasificación de contenido** (Creator Hub > el juego > Audience > Content Maturity). El juego no tiene sangre, sustos, romance, apuestas ni chat propio: debería salir *Minimal* o *Mild*.
- [ ] **Roblox Select (9 a 15 años)**: para que lo vean jugadores de esa edad, Roblox pide cuenta con verificación de edad/ID y 2 pasos activados, el cuestionario, y pasar la evaluación (primero solo lo ven mayores de 16 hasta 100 jugadores únicos). Seguir en Creator Hub > Publish Settings > Manage Audience.
- [x] **Sin objetos aleatorios de pago**: los huevos se compran con monedas del juego, nunca con Robux, y la tienda enseña la probabilidad de cada mascota.
- [x] **Sin texto libre que vean otros**: el único cuadro de texto es el de códigos y nadie más lo ve. Los nombres del ranking y de los anuncios son los de Roblox (ya filtrados).
- [x] **Compras claras**: los gamepasses solo se ofrecen al pulsar Auto, con la ventana oficial de Roblox, que enseña el precio.
- [x] **Sin presión**: el premio diario no caduca en el día (solo se reinicia la racha) y no hay ofertas con cuenta atrás.

## Ajustes del place
- [ ] Game Settings > Security: **Enable Studio Access to API Services** (para probar el guardado) y publicar.
- [ ] Players > **Max Players = 4** (`Config.PetFarm.Plots`): así cada jugador tiene su granja.
- [ ] Crear los gamepasses Auto-Entrenar y Auto-Lanzar y poner sus ids en `Config.GamePasses` (con 0 son gratis).
- [ ] Escuchar las 9 canciones de `Config.Musica` y cambiar las que no suenen ([[48 Música ambiental]]).
- [ ] Cambiar los sonidos `rbxasset://` de `Config.Sonidos` por audios del Creator Store si alguno no suena en el juego publicado.
- [ ] Icono, miniaturas y descripción (ahí van los códigos).

## Prueba rápida antes de abrir
- [ ] Cuenta nueva: la guía sale, la flecha lleva a entrenar, al acabar dan 500 monedas.
- [ ] Premio diario: se recoge una vez; al volver a entrar sale ✅.
- [ ] Código `LANZAMIENTO`: funciona una vez; la segunda dice "Ya has usado este código".
- [ ] Ir a cada isla: cambia la música y el clic en sus zonas vale ×3 / ×15 / ×80 / ×400.
- [ ] Móvil (emulador de Studio): botones grandes, Más → Diario/Códigos caben en pantalla.
- [ ] Salir y entrar en otro servidor enseguida: no se pierde progreso (bloqueo de sesión).
