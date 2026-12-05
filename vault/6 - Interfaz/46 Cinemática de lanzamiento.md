---
tags: [juego-lanzamiento, interfaz]
estado: programado v0.4
---
# 46 Cinemática de lanzamiento
↑ [[00 Índice]] · Código: [[27 ThrowCinematic (código)]] · Antes: [[03 Lanzamiento y rotura]]

Sustituye al lanzamiento simple. La idea es la emoción de una tirada gacha, al estilo de Genshin Impact: **antes de ver la mascota, la luz ya te dice si es buena**.

## Secuencia (unos 5-6 s, se puede saltar)
1. **Fundido a negro**. La interfaz se oculta y aparece el botón **⏩ Saltar**.
2. **Escena del vacío** (solo en tu pantalla): es de noche, con niebla morada, rocas flotantes y un acantilado frente a un **agujero negro con un anillo mágico violeta**.
3. **Plano 1:** una copia de tu personaje con tu avatar **coge impulso** (brazo hacia atrás por encima de la cabeza) con el objeto en la mano.
4. **Plano 2:** **lanza**. El objeto vuela en arco, dejando estela, mientras la cámara sube para mirar el agujero desde arriba. El objeto **se hunde en el vacío** y desaparece.
5. **Silencio** de medio segundo.
6. **Parpadeos:** el agujero se ilumina y se apaga varias veces.
   - El 1.º destello es **blanco** (suspense) y los siguientes ya son del **color de la rareza**.
   - Número de parpadeos: Común 1 · Raro 2 · Épico 2 · Legendario 3 · Mítico 3 · Secreto 4.
7. **Explosión de luz:** sale una **columna de luz** del color de la rareza, más ancha cuanto más rara, y partículas hacia arriba. El Secreto es arcoíris.
8. **Anuncio de la mascota** a pantalla completa:
   - rayos girando detrás, con el color de la rareza;
   - título "¡NUEVA MASCOTA!", o "✨ ¡INCREÍBLE! ✨" si es Legendario o mejor;
   - **estrellas** según la rareza (★ Común … ★★★★★★ Secreto);
   - icono, nombre y una **píldora con la rareza** en su color;
   - **🎲 Probabilidad: 1 entre X (Y%)**. Es la probabilidad real que tenía esa mascota en ese lanzamiento, según tu suerte y el bioma. La calcula el servidor;
   - multiplicador, altura, monedas y "¡RÉCORD!" si toca;
   - se cierra al tocar o a los 6 s.
9. Vuelves al mapa con la cámara y la iluminación normales.

## Reglas
- Con **Auto-Lanzar** no hay cinemática. Sale la versión rápida (bola + tarjeta pequeña), para que no se repita sin parar.
- Si algo falla dentro de la cinemática, se recupera sola: vuelve la cámara y se muestra la tarjeta pequeña.
- La escena se construye **una vez**, lejos del mapa (`0, 900, 4000`), y solo existe en el cliente.

## Colores de luz por rareza
Común gris · Raro azul · Épico morado · Legendario dorado · Mítico rojo · Secreto blanco con partículas arcoíris.

## Pendiente
- [ ] Animación de lanzar de verdad (Animation de Roblox) en lugar de mover el hombro por código
- [ ] Sonidos: viento, caída, "ding" por parpadeo y fanfarria según rareza
- [ ] Un escenario distinto por bioma (desierto, hielo, lava, espacio)
- [ ] Opción en ajustes para acortar la cinemática
