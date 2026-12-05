---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 03 Lanzamiento y rotura
↑ [[00 Índice]]

## Qué pasa al pulsar LANZAR
1. **Cliente**: comprueba su propio cooldown y llama a `Remotes.Throw` (RemoteFunction).
2. **Servidor** ([[24 GameServer (código)]]):
   1. Rechaza la petición si no ha pasado el cooldown (que depende de la [[02 Stats#🏃 Agilidad|Agilidad]]).
   2. `altura = Altura(Fuerza, Agilidad) × altura del objeto × aleatorio(0,85 – 1,15)`. Ver [[42 Objetos lanzables y monedas]].
   3. `rotura = FactorRotura(Dureza)`
   4. `puntuación = altura × rotura`
   5. `suerte = √(puntuación / reqAltura del bioma)`, limitada a [0,3 – 4] y **luego** multiplicada por la suerte del objeto
   6. Suma monedas: `max(1, floor(√puntuación))`
   7. Tira la tabla de mascotas del bioma con esa suerte → [[05 Suerte y rarezas]]
   8. Si hay sitio en el inventario (100), añade la mascota.
   9. Si la altura supera el récord, lo actualiza y comprueba si se desbloquea algún bioma.
   10. Devuelve el resultado y manda el estado nuevo al cliente.
3. **Cliente** ([[25 ClientUI (código)]]): anima el lanzamiento y enseña el popup.

## Animación (cliente)
> ⚠️ Desde la v0.4 el lanzamiento manual usa la [[46 Cinemática de lanzamiento]]. Lo que se describe aquí abajo es ahora la versión rápida, la que se usa con Auto-Lanzar.

- Aparece una bola delante del personaje.
- **Subida:** tween con `Quad Out`. Dura `0,4 + min(altura/150, 1,2)` s.
- **Bajada:** `Quad In`, dura el 70 % de la subida.
- **Rotura:** `Explosion` solo visual (BlastPressure 0, no mata), con radio según la rotura.
- **Popup:** "1,23K m · Unicornio (Legendario)", más "¡NUEVO RÉCORD!" o "¡Bioma desbloqueado!" si toca.
- La altura visual tiene un tope de **400 studs** (`Config.Throw.VisualMaxStuds`). La altura "real" puede ser millones y solo se muestra como número.

## Por qué el servidor calcula todo
Si el cliente decidiera la altura o la mascota, un exploiter podría pedir un Mítico. El cliente solo dice "quiero lanzar" y el servidor decide todo lo demás.

## Mejoras pendientes
- [x] Objetos distintos (Huevo, Caja, Cofre…) → [[42 Objetos lanzables y monedas]]. De momento solo cambia el color.
- [ ] Sustituir la bola por un modelo de verdad para cada objeto.
- [x] Auto-lanzar → [[44 Auto-entrenar y auto-lanzar]]
- [ ] Cámara que siga al objeto en lanzamientos altos.
- [ ] Partículas y sonido distintos según la rareza que sale (brillo dorado en Legendario, etc.).
- [ ] Barra de "carga" opcional: mantener pulsado para lanzar más fuerte, como minijuego de timing.
