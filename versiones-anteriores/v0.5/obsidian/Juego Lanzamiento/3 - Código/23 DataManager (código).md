---
tags: [juego-lanzamiento, código]
tipo: ModuleScript
ubicacion: ServerScriptService
---
# 23 DataManager (código)
↑ [[00 Índice Lanzamiento]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `ModuleScript` |
| **Dónde va** | `ServerScriptService` |
| **Nombre exacto** | `DataManager` |

Carga y guarda los datos de cada jugador en DataStore. 3 reintentos, autosave cada 2 min, guardado al salir y en `BindToClose`. Si la carga falla, echa al jugador para no perder datos.

Relacionado: [[20 Arquitectura del código#Datos guardados por jugador]]

## Código (copia todo el bloque)
```lua
-- ModuleScript: ServerScriptService/DataManager
-- Carga/guarda los datos de cada jugador en DataStore. Autosave cada 2 min y al salir/cerrar.
-- NOTA: en Studio activa Game Settings > Security > "Enable Studio Access to API Services".

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local STORE_NAME = "PlayerData_v1" -- cambia la versión si quieres resetear a todos
local AUTOSAVE_INTERVAL = 120

local store = DataStoreService:GetDataStore(STORE_NAME)

local DataManager = {}
DataManager.Profiles = {} -- [player] = data

local function defaultData()
	return {
		Fuerza = 0,
		Agilidad = 0,
		Dureza = 0,
		Rebirths = 0,
		BestHeight = 0,
		TotalThrows = 0,
		Biome = "Pradera",
		Pets = {},      -- { { id = "abc", name = "Conejo" }, ... }
		Equipped = {},  -- { "abc", ... }
	}
end

-- Rellena campos nuevos si actualizas el juego y los datos viejos no los tienen.
local function reconcile(data)
	for k, v in pairs(defaultData()) do
		if data[k] == nil then
			data[k] = v
		end
	end
	return data
end

local function retry(fn)
	for attempt = 1, 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn("[DataManager] intento " .. attempt .. " falló: " .. tostring(result))
		task.wait(attempt)
	end
	return false
end

function DataManager.Load(player: Player)
	local key = "u_" .. player.UserId
	local ok, data = retry(function()
		return store:GetAsync(key)
	end)
	if not ok then
		-- Si no se pudo leer, no dejamos jugar para no sobrescribir datos buenos con vacíos.
		player:Kick("No se pudieron cargar tus datos. Vuelve a entrar en un momento.")
		return nil
	end
	data = reconcile(data or defaultData())
	DataManager.Profiles[player] = data
	return data
end

function DataManager.Save(player: Player)
	local data = DataManager.Profiles[player]
	if not data then
		return
	end
	local key = "u_" .. player.UserId
	retry(function()
		store:UpdateAsync(key, function()
			return data
		end)
	end)
end

function DataManager.Get(player: Player)
	return DataManager.Profiles[player]
end

function DataManager.Release(player: Player)
	DataManager.Save(player)
	DataManager.Profiles[player] = nil
end

-- Autosave
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for player in pairs(DataManager.Profiles) do
			task.spawn(DataManager.Save, player)
		end
	end
end)

-- Guardar todo al cerrar el servidor
game:BindToClose(function()
	if RunService:IsStudio() then
		task.wait(1)
	end
	local pending = 0
	for player in pairs(DataManager.Profiles) do
		pending += 1
		task.spawn(function()
			DataManager.Save(player)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.1)
	end
end)

Players.PlayerRemoving:Connect(DataManager.Release)

return DataManager
```
