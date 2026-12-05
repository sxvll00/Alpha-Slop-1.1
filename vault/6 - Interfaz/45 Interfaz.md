---
tags: [juego-lanzamiento, interfaz]
estado: programado v0.3
---
# 45 Interfaz
↑ [[00 Índice]] · Código: [[25 ClientUI (código)]]

## Público y tono
- Público: **9 a 16 años**.
- Debe ser **colorida y con iconos** que se entiendan sin leer, pero **no infantil**: nada de colores pastel ni de dibujos de bebé.
- Referencia de estilo: los simuladores populares de Roblox, con paneles oscuros, acentos de color vivos y texto blanco con contorno negro.

## Reglas de estilo
| Elemento | Decisión |
|---|---|
| Fuente de títulos y números | **FredokaOne**: redondeada y con personalidad |
| Fuente de textos secundarios | **GothamBold** |
| Paneles | Azul noche `#16182E`, un poco transparentes |
| Botones | **Degradado** de 2 colores vivos, contorno negro de 3 px y esquinas redondeadas |
| Texto | Blanco con contorno oscuro, para que se lea sobre cualquier fondo |
| Animación | Los botones crecen al pasar el ratón y se aplastan al pulsar. Las ventanas y la tarjeta de mascota aparecen con rebote (`Back`) |
| Sonido | Un "ping" corto al pulsar |
| Escala | Todo se adapta a la pantalla (`UIScale`, base 1280×720, entre 0,55 y 1,25). Funciona en móvil y en PC |

## Colores por función
Cada sistema tiene **su color**, así el jugador aprende dónde está cada cosa sin leer.

| Función | Icono | Degradado |
|---|---|---|
| Fuerza | 💪 | rojo → naranja |
| Agilidad | ⚡ | verde → azul |
| Dureza | 🛡️ | morado → azul |
| Mascotas | 🐾 | rosa → morado |
| Biomas | 🗺️ | celeste → azul |
| Tienda | 🛒 | amarillo → naranja |
| Rebirth | 🔄 | morado |
| Auto | 🤖 | verde menta |
| LANZAR | 🚀 | naranja → rosa |
| Monedas | 💰 | dorado |

Las rarezas usan su color de `Config.Rarities` en las tarjetas de mascota. El **Secreto** lleva un degradado arcoíris.

## Distribución en pantalla
- **Arriba, en el centro:** tres "píldoras" con 💰 monedas, 🏆 récord y 🔄 rebirths.
- **Izquierda:** el bioma actual y **3 tarjetas de stat**. Se toca la tarjeta para entrenar. Son grandes para que funcionen bien en móvil.
- **Derecha:** **menú de 5 botones cuadrados** (Mascotas, Biomas, Tienda, Rebirth, Auto). Sale un **punto rojo "!"** cuando hay algo que hacer: rebirth disponible, puedes comprar en la tienda o hay un bioma nuevo desbloqueado.
- **Abajo, en el centro:**
  - aviso de [[40 Zonas de entrenamiento|zona]], que solo aparece cuando estás dentro de una (o en un aparato, con su ×1,3);
  - botón **🚪 Salir** (o Espacio), que solo aparece mientras usas un aparato;
  - un **+1 flotante** del color de la stat donde haces clic.
  - chips con 📏 altura, 🍀 suerte y 💥 rotura;
  - el botón **🚀 LANZAR**, el elemento más grande de la pantalla. Tiene una capa oscura que se vacía mientras dura la espera. También se lanza con la tecla **F** (la **E** es para usar los aparatos).

## Ventanas
Solo puede haber una abierta a la vez. Llevan una cabecera con el color de su sección y un botón ✕.
- **Mascotas:** cuadrícula de tarjetas con el color de su rareza, un icono, el multiplicador y la rareza. Las equipadas llevan ✓ verde y las doradas ★ y borde dorado. El botón Modo Equipar/Fusionar está en la cabecera ([[41 Fusión de mascotas]]).
- **Biomas:** una fila por bioma con su icono, una barra de progreso hacia el récord que necesitas y los botones "Ir ➜", "📍 Aquí" o 🔒.
- **Tienda:** la lista de [[42 Objetos lanzables y monedas|objetos]] marcados como "Superado", "En uso" o con su precio. El siguiente se ilumina si te llega el dinero.
- **Rebirth:** el multiplicador actual frente al siguiente, una barra de progreso de stats y un aviso de qué pierdes y qué conservas.
- **Auto:** elegir la stat de auto-entreno y activar o desactivar el auto-lanzar ([[44 Auto-entrenar y auto-lanzar]]).

## Recompensa visual al lanzar
1. El objeto sube **brillando con el color de la rareza que va a salir**. Es una pequeña pista que genera emoción.
2. Explota al caer.
3. Aparece una **tarjeta de mascota** con rebote, con el color de la rareza, el icono, el nombre, el multiplicador, la altura y las monedas.
   - Legendario o mejor: el título pasa a ser "✨ ¡LEGENDARIO! ✨" y la tarjeta dura más.
   - Secreto: fondo arcoíris.

## Iconos
- Ahora son **emojis**, como provisionales. Cada mascota, bioma y objeto tiene su campo `icon` en [[21 Config (código)]].
- Cuando tengas dibujos propios, sube las imágenes a Roblox y pon `icon = "rbxassetid://123456"`. La interfaz mostrará la imagen automáticamente, sin tocar código.

## Pendiente
- [ ] Iconos dibujados (estilo cartoon con contorno, coherente con la UI)
- [ ] Sonidos propios por rareza
- [ ] Efecto de partículas o confeti en pantalla para Mítico y Secreto
- [ ] Probar en móvil pequeño (que el menú derecho y las tarjetas no se pisen)
