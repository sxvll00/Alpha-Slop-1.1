---
tags: [juego-lanzamiento, código]
tipo: ModuleScript
ubicacion: ServerScriptService
---
# 23 DataManager (código)
↑ [[00 Índice]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `ModuleScript` |
| **Dónde va** | `ServerScriptService` |
| **Nombre exacto** | `DataManager` |

Carga y guarda los datos de cada jugador en DataStore. 3 reintentos, autosave cada 2 min, guardado al salir y en `BindToClose`. Si la carga falla, echa al jugador para no perder datos. En Studio sin DataStore, en cambio, juega con datos temporales que no se guardan. También sube el récord al [[43 Leaderboard global]].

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

-- pcall: en un sitio sin publicar GetDataStore puede fallar; entonces store queda nil y Load usa datos temporales.
local okStore, store = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
if not okStore then
	store = nil
end
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local okBoard, leaderboardStore = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, Config.Leaderboard.StoreName)
if not okBoard then
	leaderboardStore = nil
end

local DataManager = {}
DataManager.Profiles = {} -- [player] = data
DataManager.NoSave = {}   -- [player] = true si jugamos sin DataStore (solo en Studio)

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
		Coins = 0,
		ThrowableLevel = 1, -- índice en Config.Throwables del mejor objeto comprado (siempre usas el mejor)
		FarmPets = {},  -- ids de las mascotas que viven en tu granja (máximo = aforo, ver Config.PetFarm)
		FarmLevel = 0,  -- mejoras de aforo de la granja (de momento siempre 0)
		FarmInit = false, -- la primera vez se rellena la granja con tus mejores mascotas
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
	local attempts = RunService:IsStudio() and 1 or 3
	for attempt = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn("[DataManager] intento " .. attempt .. " falló: " .. tostring(result))
		if attempt < attempts then
			task.wait(attempt)
		end
	end
	return false
end

function DataManager.Load(player: Player)
	local key = "u_" .. player.UserId
	local ok, data = retry(function()
		return store:GetAsync(key)
	end)
	if not ok then
		if RunService:IsStudio() then
			-- En Studio sin publicar / sin API Services: jugamos con datos nuevos y NO guardamos.
			warn("[DataManager] DataStore no disponible en Studio: datos temporales (no se guardarán). " ..
				"Publica el juego y activa Game Settings > Security > Enable Studio Access to API Services.")
			DataManager.NoSave[player] = true
			data = nil
		else
			-- En el juego real, si no se pudo leer, no dejamos jugar para no sobrescribir datos buenos con vacíos.
			player:Kick("No se pudieron cargar tus datos. Vuelve a entrar en un momento.")
			return nil
		end
	end
	data = reconcile(data or defaultData())
	DataManager.Profiles[player] = data
	return data
end

function DataManager.Save(player: Player)
	local data = DataManager.Profiles[player]
	if not data or DataManager.NoSave[player] then
		return
	end
	local key = "u_" .. player.UserId
	retry(function()
		store:UpdateAsync(key, function()
			return data
		end)
	end)
	-- Leaderboard global (OrderedDataStore solo admite enteros)
	pcall(function()
		leaderboardStore:SetAsync(key, math.floor(data.BestHeight))
	end)
end

DataManager.LeaderboardStore = leaderboardStore

function DataManager.Get(player: Player)
	return DataManager.Profiles[player]
end

function DataManager.Release(player: Player)
	DataManager.Save(player)
	DataManager.Profiles[player] = nil
	DataManager.NoSave[player] = nil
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
