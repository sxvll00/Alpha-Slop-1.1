---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 03 Lanzamiento y rotura
↑ [[00 Índice Lanzamiento]]

## Qué pasa al pulsar LANZAR
1. **Cliente**: comprueba su propio cooldown y llama a `Remotes.Throw` (RemoteFunction).
2. **Servidor** ([[24 GameServer (código)]]):
   1. Rechaza la petición si no ha pasado el cooldown (que depende de la [[02 Stats#🏃 Agilidad|Agilidad]]).
   2. `altura = Altura(Fuerza, Agilidad) × aleatorio(0,85 – 1,15)`
   3. `rotura = FactorRotura(Dureza)`
   4. `puntuación = altura × rotura`
   5. `suerte = √(puntuación / reqAltura del bioma)`, limitada a [0,3 – 4]
   6. Tira la tabla de mascotas del bioma con esa suerte → [[05 Suerte y rarezas]]
   7. Si hay sitio en el inventario (100), añade la mascota.
   8. Si la altura supera el récord, lo actualiza y comprueba si se desbloquea algún bioma.
   9. Devuelve el resultado y manda el estado nuevo al cliente.
3. **Cliente** ([[25 ClientUI (código)]]): anima el lanzamiento y enseña el popup.

## Animación (cliente)
- Aparece una bola delante del personaje.
- **Subida:** tween con `Quad Out`. Dura `0,4 + min(altura/150, 1,2)` s.
- **Bajada:** `Quad In`, dura el 70 % de la subida.
- **Rotura:** `Explosion` solo visual (BlastPressure 0, no mata), con radio según la rotura.
- **Popup:** "1,23K m · Unicornio (Legendario)", más "¡NUEVO RÉCORD!" o "¡Bioma desbloqueado!" si toca.
- La altura visual tiene un tope de **400 studs** (`Config.Throw.VisualMaxStuds`). La altura "real" puede ser millones y solo se muestra como número.

## Por qué el servidor calcula todo
Si el cliente decidiera la altura o la mascota, un exploiter podría pedir un Mítico. El cliente solo dice "quiero lanzar" y el servidor decide todo lo demás.

## Mejoras pendientes
- [ ] Sustituir la bola por un modelo de verdad (huevo, cofre, caja) según el bioma.
- [ ] Cámara que siga al objeto en lanzamientos altos.
- [ ] Partículas y sonido distintos según la rareza que sale (brillo dorado en Legendario, etc.).
- [ ] Barra de "carga" opcional: mantener pulsado para lanzar más fuerte, como minijuego de timing.
