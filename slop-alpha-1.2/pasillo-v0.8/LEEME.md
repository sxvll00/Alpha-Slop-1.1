# Pasillo de la carrera (v0.8)

Rediseño del primer tramo del pasillo: entrada, preparación, pasillo principal y transición hacia la carrera.

## Qué hay aquí
- `ServerScriptService/PasilloDojo.lua` y su hijo `Distribucion.lua`: colocan los modelos al arrancar el servidor. Solo cambian lo visual.
- `StarterPlayerScripts/PasilloDojoFX.lua`: animaciones, partículas y luces (solo en el cliente, se apagan al alejarse).
- `modelos/`: las 31 piezas en FBX. `blender/`: los scripts de Blender que generan piezas, texturas y distribución.
- `ids.json`: los identificadores de los modelos y texturas ya subidos a Roblox.

## Lo que necesita el juego
- `ServerStorage.PasilloKit`: las 31 piezas ya montadas. Está guardado en el place. Si falta, se queda el pasillo anterior.
- Esta llamada en `GameServer`, después de la de `Remodelacion`:

```lua
local okD, errD = pcall(function()
	require(script.Parent:WaitForChild("PasilloDojo")).Aplicar(mapModel)
end)
if not okD then
	warn("[GameServer] PasilloDojo: " .. tostring(errD))
end
```

Para volver al pasillo de antes basta con quitar esa llamada.
