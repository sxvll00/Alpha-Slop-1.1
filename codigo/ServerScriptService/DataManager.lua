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
local saving = {}          -- [player] = true mientras se guarda (evita dos guardados a la vez)
local lastBoardValue = {}  -- [player] = último récord enviado al leaderboard (no gastar cuota si no cambia)

local function defaultData()
	return {
		Fuerza = 0,
		Agilidad = 0,
		Dureza = 0,
		Rebirths = 0,
		BestHeight = 0,
		TotalThrows = 0,
		Biome = "Pradera",
		Pets = {},      -- { { id = "abc", name = "Conejo", stage = 1, lvl = 1, xp = 0 }, ... }
		Equipped = {},  -- { "abc", ... }
		FarmLevel = 0,  -- nivel de la granja de mascotas (aforo = Config.PetFarm); mejoras desactivadas de momento
		Coins = 0,
		ThrowableLevel = 1, -- índice en Config.Throwables del mejor objeto comprado (siempre usas el mejor)
		Settings = { cinematic = "Raras", lowFx = false }, -- ajustes del jugador (ventana ⚙️)
	}
end

-- Rellena campos nuevos si actualizas el juego y los datos viejos no los tienen.
local function reconcile(data)
	for k, v in pairs(defaultData()) do
		if data[k] == nil then
			data[k] = v
		end
	end
	-- v0.6: la fusión pasa a ser evolución. Las Doradas (golden) son ahora fase 2, nivel 10.
	for _, owned in ipairs(data.Pets) do
		if owned.golden then
			owned.stage = math.max(owned.stage or 1, 2)
			owned.lvl = math.max(owned.lvl or 1, 10)
			owned.golden = nil
		end
		owned.stage = owned.stage or 1
		owned.lvl = owned.lvl or 1
		owned.xp = owned.xp or 0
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
	local ok, data = false, nil
	if store then
		ok, data = retry(function()
			return store:GetAsync(key)
		end)
	end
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
	-- Si se fue mientras cargaba, no registramos nada (si no, quedaría un perfil huérfano sin guardar).
	if not player.Parent then
		return nil
	end
	data = reconcile(data or defaultData())
	DataManager.Profiles[player] = data
	return data
end

function DataManager.Save(player: Player)
	local data = DataManager.Profiles[player]
	if not data or DataManager.NoSave[player] or not store then
		return
	end
	-- Si ya hay un guardado en curso, esperamos a que acabe y guardamos otra vez (con los datos más nuevos).
	while saving[player] do
		task.wait(0.2)
	end
	saving[player] = true
	local key = "u_" .. player.UserId
	retry(function()
		store:UpdateAsync(key, function()
			return data
		end)
	end)
	-- Leaderboard global (OrderedDataStore solo admite enteros). Solo si el récord ha cambiado.
	local best = math.floor(data.BestHeight)
	if leaderboardStore and lastBoardValue[player] ~= best then
		local ok = pcall(function()
			leaderboardStore:SetAsync(key, best)
		end)
		if ok then
			lastBoardValue[player] = best
		end
	end
	saving[player] = nil
end

DataManager.LeaderboardStore = leaderboardStore

function DataManager.Get(player: Player)
	return DataManager.Profiles[player]
end

function DataManager.Release(player: Player)
	DataManager.Save(player)
	DataManager.Profiles[player] = nil
	DataManager.NoSave[player] = nil
	lastBoardValue[player] = nil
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
