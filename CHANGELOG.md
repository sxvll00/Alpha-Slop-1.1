# Registro de actualizaciones

Cada actualización del juego aparece aquí, la más reciente arriba.

## ALPHA 1.4 · 19 de diciembre de 2026

Índice de criaturas para ver todo lo que te falta y una tienda de huevos renovada, con compras de hasta 50 huevos a la vez.

**Novedades**
- 📖 **Índice** (menú del costado > Mascotas > Índice): todas las criaturas por zona, con su modelo 3D, rareza y número. Las que no has tenido salen en silueta y con «???».
- Pestañas con contador: Especies, Gold, Diamante, Shiny y Festiva. Barra de progreso y siguiente premio por completar una zona (los premios son los mismos de antes).
- El juego empieza a apuntar qué variantes has tenido; la primera vez cuenta las que tengas en el inventario.
- 🛒 **Tienda+ renovada**: los huevos son la portada. Cada huevo enseña sus 6 criaturas más raras en 3D, con su probabilidad y lo que ganan, y un botón con la lista completa.
- Huevo destacado con cuenta atrás, compra de 1, 3, 10 o 50 huevos a la vez y apertura múltiple.
- Si al abrir varios no caben todas las criaturas, la tienda avisa antes; se guardan las que más ganan y se venden las demás.
- 🎁 Regalar huevos a otro jugador del servidor (con monedas).

**Cambios**
- Los huevos se pueden comprar desde la tienda sin ir a la incubadora (`Config.Tienda.HuevosSoloEnIncubadora = true` lo deja como antes).
- El puesto de monedas de la plaza abre ahora la tienda de huevos.

**Eliminado**
- Apartado «Objetos» (lanzables): ventana, botón del menú y compra en el servidor. Quien ya había comprado alguno conserva su bonus.

**Probado**
- En Studio con un jugador: índice, pestañas, compra de 1, 10 y 50 huevos, inventario lleno, abrir huevos regalados e intentos de compra no válidos.
- Pendiente: regalar entre dos jugadores reales, y verlo en móvil.

**Archivos tocados** (en `codigo/`)
- Nuevos: `ServerScriptService/Misiones`, `ServerScriptService/Tienda`, `StarterPlayerScripts/IndiceCliente`.
- Modificados: `Config`, `GameServer`, `ZonasLobby`, `ClientUI`, `ExtrasCliente`, `MenuSLOP`, `PopupsProximidad`, `TiendaCliente`.

![Índice](capturas/1.4/01_indice.jpg)
![Índice, pestaña Gold](capturas/1.4/02_indice_gold.jpg)
![Tienda de huevos](capturas/1.4/03_tienda_huevos.jpg)
![Probabilidades de un huevo](capturas/1.4/04_probabilidades.jpg)
![Abrir 50 huevos](capturas/1.4/05_abrir_50.jpg)
![Huevos regalados](capturas/1.4/06_huevos_regalados.jpg)
![Menú con el Índice](capturas/1.4/07_menu_indice.jpg)

## ALPHA 1.3.1 · 19 de diciembre de 2026

Interfaz sin cosas encima de otras al abrir huevos y al entrar al juego.

**Interfaz**
- 🥚 **Apertura de huevos limpia**: el menú del costado (Tienda, Mascotas, Estilo, Mejoras y Stats) se esconde mientras se abre un huevo y vuelve al terminar. También se esconden las ventanas de premios y códigos y el panel de bailes.
- 🎁 **El premio diario de monedas ya no se abre solo al entrar.** Se recoge en Tienda > Regalo diario, y el punto rojo avisa cuando está disponible.

**Archivos tocados**
- Modificados: `StarterPlayerScripts/TiendaCliente`, `StarterPlayerScripts/ExtrasCliente` (en `codigo/`).

![Entrada sin la ventana del premio](capturas/1.3.1/01_entrada_sin_ventana.jpg)
![Huevo sin el menú del costado](capturas/1.3.1/02_huevo_sin_menu.jpg)

## ALPHA 1.3 · 19 de diciembre de 2026

Murallas con relieve, biomas que cada jugador elige para su propio mapa y un terreno más amplio.

**Mapa**
- 🧱 **Murallas con relieve en tres capas** (fondo, sillares y pilastras con cornisas, arcos y torres de esquina). Conservan forma, colores, nieve, pinos y torres. Son adornos sin colisión.
- 🏁 **Pasillo de la carrera con el mismo relieve** en las zonas 2 a 23. El ancho de paso no cambia.
- 🗺️ **Terreno más grande**: de 300 x 360 a 380 x 400 studs. Las parcelas miden lo mismo y quedan más separadas; el paseo entre las dos filas es más ancho.
- ⛲ **Fuente de la entrada eliminada**: paso libre de la plaza al lanzador.
- Las colinas ya no asoman dentro del recinto.

**Carrera**
- Fuera el arco de META, el cartel del final, la barra de progreso con bandera y los metros máximos del panel de Fuerza. El límite interno, la puntuación y los premios no cambian.

**Interfaz**
- 📢 **Anuncios de eventos con prioridad y cola**: esperan durante la carrera y con tiendas, menús o ventanas abiertas; salen de uno en uno y los caducados se descartan. Son más pequeños y casi no sacuden la pantalla.
- 🪧 **Una sola tarjeta por interacción**: desaparece el recuadro gris de Roblox. La tarjeta queda por encima de JUGAR y se esconde si hay una ventana abierta.
- El aviso de zona ya no queda detrás de JUGAR y la cuenta atrás del evento ya no tapa los contadores.

**Biomas visuales por jugador**
- 🌌 Elegir un bioma en la ventana «Biomas» cambia, solo para ese jugador, muros, suelo, vegetación, adornos, luz y clima. Hay 23 aspectos.
- El botón «Quitar» devuelve el mapa normal.

**Limitaciones conocidas**
- La primera zona del pasillo (la academia) no cambia con el bioma.
- El bioma elegido no se recuerda al volver a entrar.

**Archivos tocados**
- Nuevos: `ReplicatedStorage/PrioridadUI`, `ReplicatedStorage/BiomasVisuales`, `StarterPlayerScripts/BiomasCliente`, `ServerScriptService/RelieveMuros`.
- Modificados: `Config`, `GameServer`, `MapBuilder`, `AmbienteMapa`, `Pasillo`, `ZonasLobby`, `Navidad`, `Remodelacion`, `Ambiente`, `CarreraMontura`, `Celebraciones`, `ClientUI`, `EmotesCliente`, `EventosCliente`, `ExtrasCliente`, `FichaMascota`, `HUDExtra`, `MenuSLOP`, `PopupsProximidad`, `RuletaCliente`, `TiendaCliente`.
- Los 25 scripts están en `codigo/` (por servicio). La copia anterior de `codigo/` queda en `versiones-anteriores/v0.7/codigo/`.

![Muro con relieve en una esquina](capturas/1.3/c01_muro_esquina.jpg)
![Mapa desde el aire](capturas/1.3/c02_mapa_aereo.jpg)
![Entrada sin la fuente](capturas/1.3/c03_entrada_sin_fuente.jpg)
![Pasillo con relieve](capturas/1.3/c04_pasillo_relieve.jpg)
![Bioma galaxia](capturas/1.3/c05_bioma_galaxia.jpg)
![Bioma robots](capturas/1.3/c06_bioma_robots.jpg)
![Bioma volcán en el pasillo](capturas/1.3/c07_bioma_volcan_pasillo.jpg)
![Bioma dulces](capturas/1.3/c08_bioma_dulces.jpg)
![Tarjeta de interacción](capturas/1.3/c09_tarjeta_interaccion.jpg)
![Anuncio de evento](capturas/1.3/c10_anuncio_evento.jpg)

## v0.8 (Slop ALPHA 1.2) · 18 de diciembre de 2026

Rediseño completo del pasillo de la carrera: ahora es un dojo japonés con energía maldita, con modelos propios hechos en Blender.

**Novedades**
- ⛩️ **Entrada**: gran puerta de madera con tejado, dos columnas, cuerda sagrada, faroles cálidos y el emblema de SLOP.
- 🥋 **Preparación**: carteles de «PREPÁRATE», soporte de armas, postes de golpeo y sellos en el suelo.
- 🏯 **Pasillo principal**: paredes de madera y papel, columnas talladas, pergaminos, talismanes y techo con claraboya. El público y las gradas siguen ahí.
- 🌀 **Transición**: arcos de energía que se iluminan hacia la pista y el cartel «A CORRER».
- ✨ **Ambiente**: faroles y talismanes que se mecen, sellos que giran y laten, motas de energía, humo bajo y pequeñas descargas violetas. En móvil hay la mitad de partículas.

**Arreglos**
- La puerta nueva del lobby tapaba la cámara al montar y en la cuenta atrás. Ahora se vuelve casi transparente en ese momento, solo en tu pantalla.

**Cambios que se notan al jugar**
- El decorado de bloques del primer tramo ya no está y las gradas acaban un poco antes, para dejar sitio a la transición.

**Archivos tocados**
- Nuevos: `ServerScriptService/PasilloDojo` (con `Distribucion`), `StarterPlayerScripts/PasilloDojoFX`, `ServerStorage/PasilloKit`.
- Cambiado: `GameServer` (solo una llamada nueva).
- Código, modelos y scripts de Blender: `slop-alpha-1.2/pasillo-v0.8/`.

![Entrada](capturas/v0.8/1-entrada.jpg)
![Preparación](capturas/v0.8/2-preparacion.jpg)
![Pasillo principal](capturas/v0.8/3-pasillo-de-dia.jpg)
![Transición](capturas/v0.8/4-transicion.jpg)
![En carrera](capturas/v0.8/5-en-carrera.jpg)
![Transición de noche](capturas/v0.8/6-transicion-de-noche.jpg)

## v0.7 (Slop ALPHA 1.1) · 6 de diciembre de 2026

Pulido para el lanzamiento público. El juego ahora suena, enseña a jugar a quien entra por primera vez y da motivos para volver cada día.

**Novedades**
- 🎵 **Música ambiental por zona**: cada parte de la granja (lobby, mercado, entrenamiento, granjas) y cada isla (Desierto, Tundra, Volcán, Cosmos) tiene su canción, y de noche la granja cambia a una más tranquila. Al cambiar de zona, la música pasa de una a otra con un fundido suave. Las canciones se cambian en `Config.Musica`.
- 🧭 **Guía de los primeros pasos**: 4 pasos con una flecha de luz (ir a entrenar, entrenar, lanzar y equipar la mascota). Al acabarla te dan **+500 monedas** y te dice el siguiente objetivo. Se puede saltar.
- 🎁 **Premio diario**: 7 días seguidos, cada vez mejor, y el día 7 trae un **Huevo Quimera gratis**. Se abre solo al entrar.
- 🎟️ **Códigos**: menú Más → Códigos. Para empezar: `LANZAMIENTO`, `SLOP` y `QUIMERA`.
- 👥 **Jugar con amigos**: +10 % de entrenamiento por cada amigo en el servidor (hasta +30 %).
- 🏝️ **Las islas entrenan más**: cada clic en las zonas de una isla vale ×3 (Desierto), ×15 (Tundra), ×80 (Volcán) y ×400 (Cosmos). Antes, desde la Tundra subir costaba horas.
- ⚙️ **Ajustes**: interruptores para la música y los efectos de sonido (se guardan).
- 📱 **Móvil**: la interfaz ya no se queda tan pequeña en teléfonos, para que los botones se toquen bien.

**Arreglos**
- Ya no se pierde progreso si sales y entras en otro servidor muy rápido (bloqueo de sesión en el guardado).
- Los sonidos de victoria y récord se cortaban a los 1,5 s la primera vez que sonaban.
- Los ajustes nuevos se añaden solos a los datos guardados de la v0.6.
- Pequeña fuga de memoria del auto-entrenar al salir jugadores.

**Normas de Roblox para menores**: los huevos solo se compran con monedas del juego (nunca con Robux) y enseñan sus probabilidades, no hay texto libre que vean otros jugadores y las compras usan la ventana oficial de Roblox. Lo que falta hacer en el Creator Hub está en `vault/4 - Negocio y futuro/33 Lista para publicar.md`.

**Archivos tocados**
- Cambiados: `Config`, `Formulas`, `DataManager`, `GameServer`, `ClientUI`, `Efectos`.
- Nuevos: `StarterPlayerScripts/Musica`, `StarterPlayerScripts/Tutorial`.
- Modelo para importar: `ActualizacionV07.rbxmx` (los 8 scripts). Cómo instalarlo: `LEEME.md`.
- Vault: notas nuevas 33, 48 y 49; actualizadas 00 Índice y 40 Zonas de entrenamiento.
- La v0.6 completa pasa a `versiones-anteriores/v0.6/` y sus capturas a `capturas/v0.6/`.

**Capturas**: esta vez no hay. Los cambios se hicieron fuera de Roblox Studio y no se pudo abrir el juego para sacarlas. Se añadirán en `capturas/v0.7/` al probarlo en Studio.

## v0.6 (Slop ALPHA 1.1) · 5 de diciembre de 2026

Primera versión subida a GitHub. Instala el código de "Experiencia sin título" en Slop ALPHA 1.1, con el mapa por zonas y las islas de los biomas rehechas.

**Novedades**
- Mapa dividido en zonas: lobby, granjas de mascotas, mercado y zona de entrenamiento.
- Cuatro islas rehechas: Desierto, Tundra, Volcán y Cosmos.
- Scripts nuevos o cambiados: Config, DataManager, MapBuilder, MapaZonas, PetFarms, BiomeBuilder, GameServer, ClientUI y MascotasGranja (incluidos en `ActualizacionZonas.rbxmx`).

**Capturas**

| Vista general | Granjas | Lobby |
|---|---|---|
| ![](capturas/v0.6/1-vista-general.jpg) | ![](capturas/v0.6/2-granjas.jpg) | ![](capturas/v0.6/3-lobby.jpg) |

| Mercado | Entrenamiento |
|---|---|
| ![](capturas/v0.6/4-mercado.jpg) | ![](capturas/v0.6/5-entrenamiento.jpg) |

| Desierto | Tundra | Volcán | Cosmos |
|---|---|---|---|
| ![](capturas/v0.6/6-isla-desierto.jpg) | ![](capturas/v0.6/7-isla-tundra.jpg) | ![](capturas/v0.6/8-isla-volcan.jpg) | ![](capturas/v0.6/9-isla-cosmos.jpg) |
