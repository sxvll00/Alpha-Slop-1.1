# JuegoLanzamiento v0.7 (Slop ALPHA 1.1): pulido para el lanzamiento

Versión preparada para abrir el juego al público (9 a 16 años): música por zonas, guía de inicio, premio diario,
códigos, extra por jugar con amigos, islas que multiplican el entrenamiento y varios arreglos.

## Cómo instalarla en el place
1. En Studio, botón derecho en Workspace > **Insert from File** > `ActualizacionV07.rbxmx`.
2. Dentro de la carpeta `ActualizacionV07` hay tres carpetas con los scripts nuevos o cambiados:
   - `ReplicatedStorage`: **Config** y **Formulas** (sustituyen a los que hay).
   - `ServerScriptService`: **DataManager** y **GameServer** (sustituyen a los que hay).
   - `StarterPlayerScripts`: **ClientUI** y **Efectos** (sustituyen a los que hay) y **Musica** y **Tutorial** (nuevos).
   Arrastra cada script a su servicio (en StarterPlayerScripts, dentro de StarterPlayer) y borra el viejo.
3. Borra la carpeta `ActualizacionV07` vacía.
4. Antes de publicar, repasa `vault/4 - Negocio y futuro/33 Lista para publicar.md`.

Los datos guardados de la v0.6 siguen valiendo: se completan solos con los campos nuevos.

## Contenido
- `codigo/` todos los scripts de la v0.7 por servicio.
- `ActualizacionV07.rbxmx` solo los 8 scripts nuevos o cambiados, para importar.
- `vault/` notas de diseño (nuevas: 33 Lista para publicar, 48 Música ambiental, 49 Guía, premio diario, códigos y amigos).
- `versiones-anteriores/v0.6/` la versión anterior completa (zip, modelo de Studio y su LEEME).
