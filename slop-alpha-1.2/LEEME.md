# Slop ALPHA 1.2: extras de la v0.7

El place **Slop ALPHA 1.2** es una evolución distinta de la 1.1 (pasillo de lanzamiento con montura, ruleta,
tienda, eventos temáticos...), así que la v0.7 no se puede meter tal cual. Aquí están las novedades de la v0.7
adaptadas a la 1.2 como **scripts nuevos que se suman**, sin modificar ninguno de los que ya hay:

| Script | Dónde | Qué hace |
|---|---|---|
| `ExtrasConfig` (ModuleScript) | ReplicatedStorage | Canciones, premios diarios, códigos y guía. Todo lo ajustable. |
| `Extras` (Script) | ServerScriptService | Premio diario, códigos y guía (servidor). Guarda en `data.Extras` usando el mismo DataManager. |
| `Musica` (LocalScript) | StarterPlayerScripts | Música por zona del mapa y por zona del pasillo, con fundidos. |
| `ExtrasCliente` (LocalScript) | StarterPlayerScripts | Botones 🎁 🎟️ 🎵, ventanas del premio diario y de códigos y la guía de inicio con flecha de luz. |

Lo que de la v0.7 ya tenía la 1.2 (bloqueo de sesión del guardado, efectos de sonido) no se ha tocado.
Lo que necesitaría cambiar scripts existentes (extra por jugar con amigos, multiplicador de las islas) se ha dejado fuera.

`Instalar_en_Studio.lua` es el comando que crea los 4 scripts (no sobrescribe nada si ya existen).
