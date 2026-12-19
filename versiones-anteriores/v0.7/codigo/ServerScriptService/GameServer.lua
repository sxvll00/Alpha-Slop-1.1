-- Script (normal, de servidor): ServerScriptService/GameServer
-- Lógica autoritativa: entrenar (con zonas), lanzar, monedas y objetos lanzables, rebirth,
-- mascotas (equipar, evolucionar, alimentar y vender), biomas, leaderboard global y auto-entrenar / auto-lanzar.
-- El cliente solo pide acciones; TODO el cálculo de altura y drops se hace aquí (anti-exploit).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local rng = Random.new()
local dailyReady, nextDailyIndex -- premio diario (se definen más abajo)

-- ===================== REMOTES =====================
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"

local function makeRemote(className, name)
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end

local TrainEvent       = makeRemote("RemoteEvent", "Train")
local DataUpdated      = makeRemote("RemoteEvent", "DataUpdated")
local ThrowResultEvent = makeRemote("RemoteEvent", "ThrowResult") -- resultados de auto-lanzar
local ThrowFunc        = makeRemote("RemoteFunction", "Throw")
local RebirthFunc      = makeRemote("RemoteFunction", "Rebirth")
local EquipFunc        = makeRemote("RemoteFunction", "EquipPet")
local EvolveFunc       = makeRemote("RemoteFunction", "EvolvePet")
local FeedFunc         = makeRemote("RemoteFunction", "FeedPet")
local SetBiomeFunc     = makeRemote("RemoteFunction", "SetBiome")
local BuyThrowableFunc = makeRemote("RemoteFunction", "BuyThrowable")
local SetAutoFunc      = makeRemote("RemoteFunction", "SetAuto")
local GetDataFunc      = makeRemote("RemoteFunction", "GetData")
local SellPetFunc      = makeRemote("RemoteFunction", "SellPet")

remotes.Parent = ReplicatedStorage

-- ===================== ESTADO EN MEMORIA =====================
local lastTrain = {}     -- [player] = os.clock()
local lastThrow = {}
local autoTrain = {}     -- [player] = "Fuerza" | "Agilidad" | "Dureza" | nil
local autoThrow = {}     -- [player] = true | nil
local passCache = {}     -- [player] = { [passKey] = bool }
local petsVersion = {}   -- [player] = nº que sube cada vez que cambia la lista de mascotas
local sentPetsVersion = {} -- [player] = última versión enviada al cliente (para no reenviar 100 mascotas en cada clic)
local dirty = {}         -- [player] = true si hay cambios pendientes de enviar

-- ===================== HELPERS =====================
local equippedXP
local function equippedMults(data)
	local mults = {}
	local equippedSet = {}
	for _, id in ipairs(data.Equipped) do
		equippedSet[id] = true
	end
	for _, owned in ipairs(data.Pets) do
		if equippedSet[owned.id] then
			table.insert(mults, Formulas.OwnedPetMult(owned))
		end
	end
	return mults
end

local function unlockedBiomes(data)
	local list = {}
	for _, biome in ipairs(Config.Biomes) do
		if data.BestHeight >= biome.unlock then
			table.insert(list, biome.id)
		end
	end
	return list
end

local function totalStats(data)
	return data.Fuerza + data.Agilidad + data.Dureza
end

-- { [id] = { lvl, xp } } de las mascotas equipadas
equippedXP = function(data)
	local set = {}
	for _, id in ipairs(data.Equipped) do
		set[id] = true
	end
	local out = {}
	for _, owned in ipairs(data.Pets) do
		if set[owned.id] then
			out[owned.id] = { owned.lvl or 1, owned.xp or 0 }
		end
	end
	return out
end

-- Da XP a las mascotas equipadas. Devuelve la lista de las que subieron de nivel { {name, lvl, canEvolve} }.
local function giveEquippedXP(data, amount)
	local set = {}
	for _, id in ipairs(data.Equipped) do
		set[id] = true
	end
	local ups = {}
	for _, owned in ipairs(data.Pets) do
		if set[owned.id] and Formulas.AddXP(owned, amount) > 0 then
			table.insert(ups, { id = owned.id, name = Formulas.DisplayName(owned), lvl = owned.lvl, canEvolve = Formulas.CanEvolve(owned) })
		end
	end
	return ups
end

-- ===================== GAMEPASSES =====================
local function ownsPass(player, passKey)
	local id = Config.GamePasses[passKey]
	if not id or id == 0 then
		return true -- 0 = gratis (modo pruebas)
	end
	passCache[player] = passCache[player] or {}
	if passCache[player][passKey] == nil then
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		passCache[player][passKey] = ok and owns or false
	end
	return passCache[player][passKey]
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then
		return
	end
	for key, id in pairs(Config.GamePasses) do
		if id == passId then
			passCache[player] = passCache[player] or {}
			passCache[player][key] = true
		end
	end
end)

-- ===================== MAPA, ZONAS Y APARATOS =====================
-- La granja (lobby, mercado, entrenamiento con sus aparatos y granjas) la construye MapBuilder al arrancar.
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local equipmentFolder, mapModel = MapBuilder.Build()

-- Granjas de mascotas: una parcela por jugador (ver PetFarms y Config.PetFarm)
local PetFarms = require(script.Parent:WaitForChild("PetFarms"))
PetFarms.Init(mapModel)

-- Las islas de cada bioma (escenario, zonas y portales) las construye BiomeBuilder.
local BiomeBuilder = require(script.Parent:WaitForChild("BiomeBuilder"))
local travel -- se define tras stopActivity

local LeaveActivityEvent = makeRemote("RemoteEvent", "LeaveActivity")
local LevelUpEvent = makeRemote("RemoteEvent", "PetLevelUp") -- { {id, name, lvl, canEvolve} }
-- Anuncio a TODO el servidor cuando alguien saca algo muy raro: { player, pet, rarity, chance }
local AnnounceEvent = makeRemote("RemoteEvent", "Announce")
local function announce(player, pet, chance)
	AnnounceEvent:FireAllClients({ player = player.DisplayName ~= "" and player.DisplayName or player.Name,
		pet = pet.name, rarity = pet.rarity, chance = chance })
end

-- Ajustes del jugador (cinemática y efectos): se guardan con sus datos. Se valida todo lo que llega.
local SaveSettingsEvent = makeRemote("RemoteEvent", "SaveSettings")
local VALID_CINE = { Raras = true, Siempre = true, Nunca = true }
SaveSettingsEvent.OnServerEvent:Connect(function(player, newSettings)
	local data = DataManager.Get(player)
	if not data or typeof(newSettings) ~= "table" then
		return
	end
	if VALID_CINE[newSettings.cinematic] then
		data.Settings.cinematic = newSettings.cinematic
	end
	if typeof(newSettings.lowFx) == "boolean" then
		data.Settings.lowFx = newSettings.lowFx
	end
	if typeof(newSettings.music) == "boolean" then
		data.Settings.music = newSettings.music
	end
	if typeof(newSettings.sfx) == "boolean" then
		data.Settings.sfx = newSettings.sfx
	end
end)

local activity = {} -- [player] = model del aparato que está usando
local occupied = {} -- [model] = player

local function setPromptsEnabled(model, enabled)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			d.Enabled = enabled
		end
	end
end

local function stopActivity(player, placeBeside)
	local model = activity[player]
	if not model then
		return
	end
	activity[player] = nil
	if occupied[model] == player then
		occupied[model] = nil
	end
	setPromptsEnabled(model, true)
	player:SetAttribute("Activity", nil)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root then
		root.Anchored = false
		if placeBeside then
			local spot = model:FindFirstChild("Spot")
			if spot then
				-- de pie, a un lado del aparato, mirando en la misma dirección
				local p = (spot.CFrame * CFrame.new(4, 0, 0)).Position
				local look = spot.CFrame.LookVector
				look = Vector3.new(look.X, 0, look.Z)
				if look.Magnitude < 0.1 then
					look = Vector3.new(0, 0, -1)
				end
				local pos = Vector3.new(p.X, math.max(p.Y, 0) + 3.5, p.Z)
				root.CFrame = CFrame.lookAt(pos, pos + look.Unit)
			end
		end
	end
	if hum then
		hum.PlatformStand = false
		hum.Sit = false
	end
end

local function startActivity(player, model)
	if occupied[model] and occupied[model] ~= player then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local spot = model:FindFirstChild("Spot")
	if not (root and hum and hum.Health > 0 and spot) then
		return
	end
	if activity[player] then
		stopActivity(player, false)
	end
	activity[player] = model
	occupied[model] = player
	setPromptsEnabled(model, false)
	hum.Sit = false
	root.Anchored = true
	root.CFrame = spot.CFrame
	player:SetAttribute("Activity", model.Name)
end

for _, model in ipairs(equipmentFolder:GetChildren()) do
	for _, prompt in ipairs(model:GetDescendants()) do
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player)
				startActivity(player, model)
			end)
		end
	end
end

LeaveActivityEvent.OnServerEvent:Connect(function(player)
	stopActivity(player, true)
end)

-- Viajar: lleva el personaje al spawn de ese mundo ("Pradera" = la granja).
-- El atributo "Mundo" dice dónde está el jugador (nil = granja); al reaparecer vuelve allí.
local lastTravel = {}
function travel(player, mundoId)
	local now = os.clock()
	if lastTravel[player] and now - lastTravel[player] < 1.5 then
		return
	end
	lastTravel[player] = now
	stopActivity(player, false)
	local here = Config.Mundos[mundoId] and mundoId or nil
	player:SetAttribute("Mundo", here)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and not root.Anchored then
		root.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(BiomeBuilder.SpawnCFrame(here or "Pradera"))
	end
end
Players.PlayerRemoving:Connect(function(player)
	lastTravel[player] = nil
end)
BiomeBuilder.Build(function(player)
	travel(player, "Pradera") -- portal de vuelta: a la granja, sin cambiar el bioma elegido
end)

-- ===================== PIEDRAS DE VIAJE (workspace.Map.Teleports) =====================
-- Cada piedra lleva el atributo Teleport: "Lobby", "Mercado", "Entrenamiento" (Config.Map.Teleports) o "Granja"
-- (la entrada de TU parcela).
local NotifyEvent = makeRemote("RemoteEvent", "Notify") -- texto corto que el cliente enseña como aviso
local function teleportTo(player, destination)
	local now = os.clock()
	if lastTravel[player] and now - lastTravel[player] < 1 then
		return
	end
	local cf
	if destination == "Granja" then
		cf = PetFarms.Entrance(player)
		if not cf then
			NotifyEvent:FireClient(player, "🐾 Todas las granjas están ocupadas")
			return
		end
	else
		local pos = Config.Map.Teleports[destination]
		if not pos then
			return
		end
		cf = CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
	end
	lastTravel[player] = now
	stopActivity(player, false)
	player:SetAttribute("Mundo", nil)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and not root.Anchored then
		root.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(cf + Vector3.new(0, 3.5, 0))
	end
end
for _, stone in ipairs(mapModel:WaitForChild("Teleports"):GetChildren()) do
	local destination = stone:GetAttribute("Teleport")
	local prompt = stone:FindFirstChildWhichIsA("ProximityPrompt", true)
	if destination and prompt then
		prompt.Triggered:Connect(function(player)
			teleportTo(player, destination)
		end)
	end
end

local function hookCharacter(player)
	player.CharacterAdded:Connect(function(char)
		stopActivity(player, false) -- respawn: suelta el aparato
		local mundo = player:GetAttribute("Mundo")
		if mundo and Config.Mundos[mundo] then
			task.defer(function()
				local root = char:WaitForChild("HumanoidRootPart", 5)
				if root then
					task.wait(0.1)
					char:PivotTo(BiomeBuilder.SpawnCFrame(mundo))
				end
			end)
		end
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then
			hum.Died:Connect(function()
				stopActivity(player, false)
			end)
		end
	end)
end

-- ¿Cuánto gana este clic? Regla de la granja:
--   · usando un aparato de esa stat  -> ClickGain x mult x 1.3
--   · de pie dentro de la zona        -> ClickGain x mult
--   · fuera de la zona                -> 0
-- (mult = rebirths x mascotas equipadas)
local function trainingBonus(player, statName)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return 0
	end
	local model = activity[player]
	if model and model:GetAttribute("Stat") == statName then
		local spot = model:FindFirstChild("Spot")
		if spot and (root.Position - spot.Position).Magnitude <= Config.Training.EquipmentRange then
			return Config.Training.EquipmentMult
		end
	end
	local zoneStat, _, zoneMult = Formulas.ZoneAt(root.Position)
	if zoneStat == statName then
		return zoneMult or 1 -- en las islas cada zona multiplica (Config.Mundos[x].trainMult)
	end
	return 0
end

-- ===================== AMIGOS EN EL SERVIDOR (v0.7) =====================
-- +Config.FriendBoost.PerFriend al entrenamiento por cada amigo conectado (hasta Max). Se publica en el
-- atributo "AmigosBoost" del jugador (0.2 = +20 %) para que la interfaz lo enseñe.
local friendCache = {} -- [player] = { [otherUserId] = bool }
local function isFriend(a, b)
	friendCache[a] = friendCache[a] or {}
	local cached = friendCache[a][b.UserId]
	if cached == nil then
		local ok, res = pcall(a.IsFriendsWith, a, b.UserId)
		cached = ok and res == true
		friendCache[a][b.UserId] = cached
	end
	return cached
end
local function refreshFriendBoosts()
	local all = Players:GetPlayers()
	for _, p in ipairs(all) do
		local n = 0
		for _, other in ipairs(all) do
			if other ~= p and isFriend(p, other) then
				n += 1
			end
		end
		local boost = math.min(n * Config.FriendBoost.PerFriend, Config.FriendBoost.Max)
		if p:GetAttribute("AmigosBoost") ~= boost then
			p:SetAttribute("AmigosBoost", boost)
		end
	end
end
Players.PlayerAdded:Connect(function()
	task.spawn(refreshFriendBoosts)
end)
Players.PlayerRemoving:Connect(function(player)
	friendCache[player] = nil
	task.defer(refreshFriendBoosts)
end)

local function friendMult(player)
	return 1 + (player:GetAttribute("AmigosBoost") or 0)
end

-- ===================== PREMIO DIARIO: ayudas (v0.7) =====================
local function today()
	return math.floor(os.time() / 86400) -- días desde 1970 (UTC)
end
dailyReady = function(data)
	return data.Daily.day < today()
end
-- Qué día de la racha (1..7) toca reclamar ahora
nextDailyIndex = function(data)
	local streak = data.Daily.streak or 0
	if data.Daily.day < today() - 1 then
		streak = 0 -- se saltó un día: vuelve a empezar
	end
	if data.Daily.day >= today() then
		streak -= 1 -- ya reclamado hoy: enseñamos el de hoy
	end
	return (math.max(streak, 0) % #Config.DailyRewards) + 1
end

-- ===================== SNAPSHOT =====================
local function petsChanged(player)
	petsVersion[player] = (petsVersion[player] or 0) + 1
end

-- full = true: incluye siempre la lista de mascotas (GetData). Si no, solo cuando ha cambiado.
local function snapshot(player, full)
	local data = DataManager.Get(player)
	if not data then
		return nil
	end
	local throwable = Config.Throwables[data.ThrowableLevel]
	local nextThrowable = Config.Throwables[data.ThrowableLevel + 1]
	local height = Formulas.Height(data.Fuerza, data.Agilidad) * throwable.height
	local breakFactor = Formulas.BreakFactor(data.Dureza)
	local score = Formulas.ThrowScore(height, breakFactor)
	local biome = Formulas.GetBiome(data.Biome)
	local snap = {
		Fuerza = data.Fuerza,
		Agilidad = data.Agilidad,
		Dureza = data.Dureza,
		Rebirths = data.Rebirths,
		BestHeight = data.BestHeight,
		Biome = data.Biome,
		PetsVersion = petsVersion[player] or 0, -- Pets solo se incluye si ha cambiado (ver abajo)
		Equipped = data.Equipped,
		Coins = data.Coins,
		Throwable = throwable.id,
		NextThrowable = nextThrowable and { id = nextThrowable.id, cost = nextThrowable.cost } or nil,
		AutoTrain = autoTrain[player],
		AutoThrow = autoThrow[player] == true,
		-- Derivados
		Height = height,
		BreakFactor = breakFactor,
		Luck = Formulas.Luck(score, biome.reqAltura) * throwable.luck,
		Cooldown = Formulas.ThrowCooldown(data.Agilidad),
		TrainMult = Formulas.TrainMultiplier(data.Rebirths, equippedMults(data)) * friendMult(player), -- con amigos (v0.7)
		RebirthCost = Formulas.RebirthCost(data.Rebirths),
		Unlocked = unlockedBiomes(data),
		Settings = data.Settings,
		EquippedXP = equippedXP(data), -- nivel y XP de las equipadas (cambia en cada clic, por eso va aparte)
		-- v0.7
		TotalThrows = data.TotalThrows,
		TutorialDone = data.TutorialDone,
		DailyReady = dailyReady(data),
		DailyStreak = data.Daily.streak,
		DailyNext = nextDailyIndex(data),
		FriendBoost = player:GetAttribute("AmigosBoost") or 0,
	}
	local version = petsVersion[player] or 0
	if full or sentPetsVersion[player] ~= version then
		snap.Pets = data.Pets
		sentPetsVersion[player] = version
	end
	return snap
end

local function updateLeaderstats(player)
	local data = DataManager.Get(player)
	local ls = player:FindFirstChild("leaderstats")
	if not (data and ls) then
		return
	end
	ls.Fuerza.Value = math.floor(data.Fuerza)
	ls["Récord"].Value = math.floor(data.BestHeight)
	ls.Rebirths.Value = data.Rebirths
end

-- Publica las mascotas equipadas en un atributo del jugador para que todos los clientes las dibujen
-- (MascotasSeguidoras). Formato: "Zorro|1;Unicornio|3" (|n = fase de evolución).
local function publishEquippedPets(player)
	local data = DataManager.Get(player)
	if not data then
		return
	end
	local byId = {}
	for _, owned in ipairs(data.Pets) do
		byId[owned.id] = owned
	end
	local list = {}
	for _, id in ipairs(data.Equipped) do
		local owned = byId[id]
		if owned then
			table.insert(list, owned.name .. "|" .. Formulas.Stage(owned))
		end
	end
	local value = table.concat(list, ";")
	if player:GetAttribute("MascotasEquipadas") ~= value then
		player:SetAttribute("MascotasEquipadas", value)
	end
end

-- Envío inmediato (acciones: lanzar, equipar, comprar...).
local farmKey = {} -- [player] = lo último publicado en su granja (para no recalcularla en cada clic)
local function refreshFarm(player)
	local data = DataManager.Get(player)
	if not data then
		return
	end
	local key = tostring(petsVersion[player] or 0) .. "|" .. table.concat(data.Equipped, ",") .. "|" .. tostring(data.FarmLevel or 0)
	if farmKey[player] ~= key then
		farmKey[player] = key
		PetFarms.Refresh(player, data)
	end
end

local function push(player)
	dirty[player] = nil
	updateLeaderstats(player)
	publishEquippedPets(player)
	refreshFarm(player)
	local snap = snapshot(player)
	if snap then
		DataUpdated:FireClient(player, snap)
	end
end

-- Envío agrupado (entrenar): se manda como mucho cada Config.SyncInterval segundos.
local function markDirty(player)
	dirty[player] = true
end

task.spawn(function()
	while true do
		task.wait(Config.SyncInterval)
		for player in pairs(dirty) do
			if player.Parent then
				push(player)
			else
				dirty[player] = nil
			end
		end
	end
end)

-- ===================== JUGADORES =====================
local function onPlayerAdded(player)
	local data = DataManager.Load(player)
	if not data then
		return
	end

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in ipairs({ "Fuerza", "Récord" }) do
		local v = Instance.new("NumberValue")
		v.Name = name
		v.Parent = ls
	end
	local rb = Instance.new("IntValue")
	rb.Name = "Rebirths"
	rb.Parent = ls
	ls.Parent = player

	PetFarms.Assign(player) -- su parcela en las granjas (si queda alguna libre)
	player:GetAttributeChangedSignal("AmigosBoost"):Connect(function()
		markDirty(player) -- un amigo ha entrado o salido: la interfaz enseña el multiplicador nuevo
	end)
	push(player)
end

Players.PlayerAdded:Connect(function(p)
	hookCharacter(p)
	onPlayerAdded(p)
end)
for _, p in ipairs(Players:GetPlayers()) do -- por si alguien entró antes de que corriera el script
	hookCharacter(p)
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	lastTrain[player] = nil
	lastThrow[player] = nil
	autoTrain[player] = nil
	autoThrow[player] = nil
	passCache[player] = nil
	petsVersion[player] = nil
	sentPetsVersion[player] = nil
	dirty[player] = nil
	farmKey[player] = nil
	stopActivity(player, false)
	activity[player] = nil
end)

GetDataFunc.OnServerInvoke = function(player)
	return snapshot(player, true)
end

-- ===================== ENTRENAR =====================
local function train(player, statName)
	local data = DataManager.Get(player)
	if not data then
		return 0
	end
	local bonus = trainingBonus(player, statName)
	if bonus <= 0 then
		return 0 -- fuera de la zona no se farmea nada
	end
	local mult = Formulas.TrainMultiplier(data.Rebirths, equippedMults(data))
	local gain = Config.Training.ClickGain * Config.Stats[statName].base * mult * bonus * friendMult(player)
	data[statName] += gain
	-- Las mascotas equipadas ganan XP con cada clic que cuenta. Solo si alguna sube de nivel se reenvía la lista.
	local ups = giveEquippedXP(data, Config.Evolution.XPPerTrain)
	if #ups > 0 then
		petsChanged(player)
		LevelUpEvent:FireClient(player, ups)
	end
	markDirty(player) -- antes: push en cada clic (≈6 envíos/s con todo el inventario dentro)
	-- Repetición en un aparato: el contador se replica y TODOS los clientes animan el ejercicio de este jugador
	if activity[player] then
		player:SetAttribute("Reps", (player:GetAttribute("Reps") or 0) + 1)
	end
	return gain
end

TrainEvent.OnServerEvent:Connect(function(player, statName)
	if typeof(statName) ~= "string" or not Config.Stats[statName] then
		return
	end
	local now = os.clock()
	if lastTrain[player] and now - lastTrain[player] < Config.TrainCooldown then
		return
	end
	lastTrain[player] = now
	train(player, statName)
end)

-- ===================== INVENTARIO =====================
-- Añade una mascota. Con el inventario lleno nunca se pierde nada:
--   · si la nueva es mejor que tu peor mascota libre (sin equipar, fase 1 y nivel < 5), la sustituye y la peor se vende
--   · si no, se vende la nueva
local function addPet(data, petName)
	local newOwned = { id = HttpService:GenerateGUID(false), name = petName, stage = 1, lvl = 1, xp = 0 }
	if #data.Pets < Config.MaxInventory then
		table.insert(data.Pets, newOwned)
		return true, nil, nil
	end
	local equippedSet = {}
	for _, id in ipairs(data.Equipped) do
		equippedSet[id] = true
	end
	local worstIndex, worstMult = nil, math.huge
	for i, owned in ipairs(data.Pets) do
		if Formulas.Stage(owned) == 1 and Formulas.Level(owned) < 5 and not equippedSet[owned.id] then
			local m = Formulas.OwnedPetMult(owned)
			if m < worstMult then
				worstIndex, worstMult = i, m
			end
		end
	end
	if worstIndex and worstMult < Formulas.OwnedPetMult(newOwned) then
		local worst = table.remove(data.Pets, worstIndex)
		table.insert(data.Pets, newOwned)
		return true, nil, { name = worst.name, coins = Formulas.SellValue(worst) }
	end
	return false, { name = petName, coins = Formulas.SellValue(newOwned) }, nil
end

-- ===================== LANZAR =====================
local function doThrow(player)
	local data = DataManager.Get(player)
	if not data then
		return nil
	end
	local now = os.clock()
	local cd = Formulas.ThrowCooldown(data.Agilidad)
	if lastThrow[player] and now - lastThrow[player] < cd - 0.05 then
		return { ok = false, reason = "cooldown" }
	end
	lastThrow[player] = now

	local throwable = Config.Throwables[data.ThrowableLevel]
	local biome = Formulas.GetBiome(data.Biome)
	local variance = rng:NextNumber(0.85, 1.15) -- cada lanzamiento es un poco distinto
	local height = Formulas.Height(data.Fuerza, data.Agilidad) * throwable.height * variance
	local breakFactor = Formulas.BreakFactor(data.Dureza)
	local score = Formulas.ThrowScore(height, breakFactor)
	-- El bonus del objeto lanzable se aplica DESPUÉS del tope de suerte.
	local luck = Formulas.Luck(score, biome.reqAltura) * throwable.luck
	local pet = Formulas.RollPet(biome, luck, rng)
	local coins = Formulas.Coins(score)
	-- Probabilidad que tenía ESTA mascota en ESTE lanzamiento (para el anuncio)
	local chance = 0
	local chances = Formulas.PetChances(biome, luck)
	for i, p in ipairs(biome.pets) do
		if p == pet then
			chance = chances[i]
		end
	end

	data.TotalThrows += 1
	data.Coins += coins

	local before = unlockedBiomes(data)
	local newRecord = height > data.BestHeight
	if newRecord then
		data.BestHeight = height
	end
	local after = unlockedBiomes(data)
	local newUnlocks = {}
	for i = #before + 1, #after do
		table.insert(newUnlocks, after[i])
	end

	local levelUps = giveEquippedXP(data, Config.Evolution.XPPerThrow)
	local added, sold, replaced = addPet(data, pet.name)
	if sold then
		data.Coins += sold.coins
	end
	if replaced then
		data.Coins += replaced.coins
	end
	petsChanged(player)

	push(player)
	if #levelUps > 0 then
		LevelUpEvent:FireClient(player, levelUps)
	end
	if Config.Rarities[pet.rarity].tier >= 4 then
		announce(player, pet, chance)
	end

	return {
		ok = true,
		height = height,
		breakFactor = breakFactor,
		score = score,
		luck = luck,
		coins = coins,
		throwable = throwable.id,
		pet = { name = pet.name, rarity = pet.rarity, mult = pet.mult },
		chance = chance,
		biome = biome.id,
		added = added,
		sold = sold,         -- inventario lleno y la nueva era la peor: se vendió ella
		replaced = replaced, -- inventario lleno: la nueva sustituyó a tu peor mascota (vendida)
		newRecord = newRecord,
		newUnlocks = newUnlocks,
		cooldown = cd,
	}
end

ThrowFunc.OnServerInvoke = doThrow

-- ===================== OBJETOS LANZABLES =====================
-- Compra el siguiente objeto de la lista (siempre se usa el mejor comprado).
BuyThrowableFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data then
		return false, "Sin datos"
	end
	local nextT = Config.Throwables[data.ThrowableLevel + 1]
	if not nextT then
		return false, "Ya tienes el mejor objeto"
	end
	if data.Coins < nextT.cost then
		return false, "Te faltan " .. Formulas.Abbrev(nextT.cost - data.Coins) .. " monedas"
	end
	data.Coins -= nextT.cost
	data.ThrowableLevel += 1
	push(player)
	return true, "¡Ahora lanzas: " .. nextT.id .. "!"
end

-- ===================== HUEVOS DE LA TIENDA =====================
-- Compra y abre un huevo (Config.Eggs). La mascota se elige por peso; la suerte no cuenta.
-- Devuelve { ok, egg, pet, chance, fusion, added, sold, replaced } o { ok = false, msg }.
local OpenEggFunc = makeRemote("RemoteFunction", "OpenEgg")
local giveEgg -- se define justo debajo
local lastEggOpen = {} -- [player] = os.clock() de la última apertura

OpenEggFunc.OnServerInvoke = function(player, eggId)
	if typeof(eggId) ~= "string" then
		return { ok = false, msg = "Huevo no válido" }
	end
	local egg = Config.Eggs[eggId]
	local data = DataManager.Get(player)
	if not (egg and data) then
		return { ok = false, msg = "Huevo no válido" }
	end
	if os.clock() - (lastEggOpen[player] or 0) < Config.EggCooldown then
		return { ok = false, msg = "Espera un momento" }
	end
	if data.Coins < egg.cost then
		return { ok = false, msg = "Te faltan " .. Formulas.Abbrev(egg.cost - data.Coins) .. " monedas" }
	end
	lastEggOpen[player] = os.clock()
	data.Coins -= egg.cost
	return giveEgg(player, data, egg)
end

-- Abre un huevo gratis o ya pagado (tienda, premio diario, códigos). Devuelve el resultado para el cliente.
giveEgg = function(player, data, egg)
	local pet, chance = Formulas.RollEgg(egg, rng)
	local added, sold, replaced = addPet(data, pet.name)
	if sold then
		data.Coins += sold.coins
	end
	if replaced then
		data.Coins += replaced.coins
	end
	petsChanged(player)
	push(player)
	if chance < 0.05 then -- en los huevos solo se anuncia lo que sale menos de 1 de cada 20 veces
		announce(player, pet, chance)
	end
	return {
		ok = true,
		egg = egg.id,
		pet = { name = pet.name, rarity = pet.rarity, mult = pet.mult },
		chance = chance,
		fusion = pet.fusion,
		added = added,
		sold = sold,
		replaced = replaced,
	}
end

Players.PlayerRemoving:Connect(function(player)
	lastEggOpen[player] = nil
end)

-- ===================== PREMIO DIARIO (v0.7) =====================
-- ClaimDaily() -> { ok, day, coins, egg = resultado del huevo o nil } o { ok = false, msg }
local ClaimDailyFunc = makeRemote("RemoteFunction", "ClaimDaily")
local claimBusy = {}
ClaimDailyFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data then
		return { ok = false, msg = "Sin datos" }
	end
	if claimBusy[player] or not dailyReady(data) then
		return { ok = false, msg = "Ya has recogido el premio de hoy. ¡Vuelve mañana!" }
	end
	claimBusy[player] = true
	local index = nextDailyIndex(data)
	local reward = Config.DailyRewards[index]
	-- Monedas: fijas + lo que darían N lanzamientos con tu poder actual
	local throwable = Config.Throwables[data.ThrowableLevel]
	local height = Formulas.Height(data.Fuerza, data.Agilidad) * throwable.height
	local perThrow = Formulas.Coins(Formulas.ThrowScore(height, Formulas.BreakFactor(data.Dureza)))
	local coins = (reward.coins or 0) + (reward.throws or 0) * perThrow
	data.Coins += coins
	data.Daily.day = today()
	data.Daily.streak = index
	local eggResult = nil
	if reward.egg and Config.Eggs[reward.egg] then
		eggResult = giveEgg(player, data, Config.Eggs[reward.egg])
	end
	push(player)
	claimBusy[player] = nil
	return { ok = true, day = index, coins = coins, egg = eggResult }
end

-- ===================== TUTORIAL (v0.7) =====================
-- FinishTutorial() marca la guía como hecha. Da el premio solo si de verdad ha lanzado alguna vez.
local FinishTutorialFunc = makeRemote("RemoteFunction", "FinishTutorial")
FinishTutorialFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data or data.TutorialDone then
		return { ok = false }
	end
	data.TutorialDone = true
	local coins = 0
	if data.TotalThrows > 0 then
		coins = Config.Tutorial.RewardCoins
		data.Coins += coins
	end
	push(player)
	return { ok = true, coins = coins }
end

-- ===================== CÓDIGOS (v0.7) =====================
-- RedeemCode(texto) -> { ok, msg, egg = resultado del huevo o nil }. El texto no se enseña a nadie más
-- (solo se compara con Config.Codigos), así que no hace falta pasarlo por el filtro de chat.
local RedeemCodeFunc = makeRemote("RemoteFunction", "RedeemCode")
local lastCode = {}
RedeemCodeFunc.OnServerInvoke = function(player, code)
	local data = DataManager.Get(player)
	if not data or typeof(code) ~= "string" or #code > 40 then
		return { ok = false, msg = "Código no válido" }
	end
	if os.clock() - (lastCode[player] or 0) < 2 then
		return { ok = false, msg = "Espera un momento" }
	end
	lastCode[player] = os.clock()
	code = string.upper((string.gsub(code, "%s", "")))
	local def = Config.Codigos[code]
	if not def or (def.expires and os.time() > def.expires) then
		return { ok = false, msg = "Ese código no existe o ha caducado" }
	end
	if data.CodesUsed[code] then
		return { ok = false, msg = "Ya has usado este código" }
	end
	data.CodesUsed[code] = true
	local parts = {}
	if def.coins then
		data.Coins += def.coins
		table.insert(parts, "+" .. Formulas.Abbrev(def.coins) .. " monedas")
	end
	local eggResult = nil
	if def.egg and Config.Eggs[def.egg] then
		eggResult = giveEgg(player, data, Config.Eggs[def.egg])
		table.insert(parts, Config.Eggs[def.egg].label .. " gratis")
	end
	push(player)
	return { ok = true, msg = "¡Código canjeado! " .. table.concat(parts, " y "), egg = eggResult }
end

Players.PlayerRemoving:Connect(function(player)
	claimBusy[player] = nil
	lastCode[player] = nil
end)

-- ===================== REBIRTH =====================
RebirthFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data then
		return false, "Sin datos"
	end
	local cost = Formulas.RebirthCost(data.Rebirths)
	if totalStats(data) < cost then
		return false, "Necesitas " .. Formulas.Abbrev(cost) .. " stats totales"
	end
	data.Fuerza, data.Agilidad, data.Dureza = 0, 0, 0
	data.Rebirths += 1
	-- Mantiene mascotas, récord, biomas, monedas y objeto lanzable.
	push(player)
	return true
end

-- ===================== MASCOTAS =====================
-- Equipa o desequipa (toggle) una mascota por id.
EquipFunc.OnServerInvoke = function(player, petId)
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return false
	end
	for i, id in ipairs(data.Equipped) do
		if id == petId then
			table.remove(data.Equipped, i)
			petsChanged(player)
			push(player)
			return true
		end
	end
	local owns = false
	for _, p in ipairs(data.Pets) do
		if p.id == petId then
			owns = true
			break
		end
	end
	if not owns or #data.Equipped >= Config.MaxEquippedPets then
		return false
	end
	table.insert(data.Equipped, petId)
	petsChanged(player)
	push(player)
	return true
end

-- Vende una mascota (no equipada) por monedas.
SellPetFunc.OnServerInvoke = function(player, petId)
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return false, "Mascota no válida"
	end
	for _, id in ipairs(data.Equipped) do
		if id == petId then
			return false, "Desequípala antes de venderla"
		end
	end
	for i, owned in ipairs(data.Pets) do
		if owned.id == petId then
			local coins = Formulas.SellValue(owned)
			table.remove(data.Pets, i)
			data.Coins += coins
			petsChanged(player)
			push(player)
			return true, string.format("Vendido %s: +%s monedas", Formulas.DisplayName(owned), Formulas.Abbrev(coins))
		end
	end
	return false, "No tienes esa mascota"
end

-- Evoluciona una mascota a la siguiente fase (nivel suficiente + monedas). Se queda con su id, así que
-- si estaba equipada sigue equipada. Devuelve { ok, msg, from, to, stage, name }.
local lastEvolve = {}
EvolveFunc.OnServerInvoke = function(player, petId)
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return { ok = false, msg = "Mascota no válida" }
	end
	if os.clock() - (lastEvolve[player] or 0) < 1 then
		return { ok = false, msg = "Espera un momento" }
	end
	local owned
	for _, p in ipairs(data.Pets) do
		if p.id == petId then
			owned = p
			break
		end
	end
	if not owned or not Formulas.FindPet(owned.name) then
		return { ok = false, msg = "No tienes esa mascota" }
	end
	local stage = Formulas.Stage(owned)
	if stage >= Config.Evolution.MaxStage then
		return { ok = false, msg = "Ya está en su última fase" }
	end
	if not Formulas.CanEvolve(owned) then
		return { ok = false, msg = string.format("Necesita nivel %d", Config.Evolution.EvolveAt[stage]) }
	end
	local cost = Formulas.EvolveCost(owned)
	if data.Coins < cost then
		return { ok = false, msg = "Te faltan " .. Formulas.Abbrev(cost - data.Coins) .. " monedas" }
	end
	lastEvolve[player] = os.clock()
	local fromName = Formulas.DisplayName(owned)
	data.Coins -= cost
	owned.stage = stage + 1
	owned.xp = 0
	owned.golden = nil
	petsChanged(player)
	push(player)
	return { ok = true, from = fromName, to = Formulas.DisplayName(owned), name = owned.name, stage = owned.stage,
		mult = Formulas.OwnedPetMult(owned) }
end

-- Alimenta una mascota con un duplicado de su especie (sin equipar, el más flojo). Da mucha XP.
FeedFunc.OnServerInvoke = function(player, petId)
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return { ok = false, msg = "Mascota no válida" }
	end
	local equippedSet = {}
	for _, id in ipairs(data.Equipped) do
		equippedSet[id] = true
	end
	local target
	for _, p in ipairs(data.Pets) do
		if p.id == petId then
			target = p
			break
		end
	end
	if not target then
		return { ok = false, msg = "No tienes esa mascota" }
	end
	if Formulas.Level(target) >= Formulas.LevelCap(Formulas.Stage(target)) then
		return { ok = false, msg = Formulas.CanEvolve(target) and "¡Ya puede evolucionar!" or "Ya está al nivel máximo" }
	end
	local foodIndex, foodScore = nil, math.huge
	for i, p in ipairs(data.Pets) do
		if p.id ~= target.id and p.name == target.name and not equippedSet[p.id] then
			local sc = Formulas.Stage(p) * 1000 + Formulas.Level(p)
			if sc < foodScore then
				foodIndex, foodScore = i, sc
			end
		end
	end
	if not foodIndex then
		return { ok = false, msg = "Necesitas otro " .. target.name .. " sin equipar" }
	end
	local food = table.remove(data.Pets, foodIndex)
	local before = Formulas.Level(target)
	Formulas.AddXP(target, Formulas.FeedXP(food))
	petsChanged(player)
	push(player)
	return { ok = true, lvl = target.lvl, ups = target.lvl - before, canEvolve = Formulas.CanEvolve(target),
		msg = string.format("%s sube a nivel %d", Formulas.DisplayName(target), target.lvl) }
end

Players.PlayerRemoving:Connect(function(player)
	lastEvolve[player] = nil
end)

-- ===================== BIOMAS =====================
SetBiomeFunc.OnServerInvoke = function(player, biomeId)
	local data = DataManager.Get(player)
	if not data or typeof(biomeId) ~= "string" then
		return false
	end
	local biome = Formulas.GetBiome(biomeId)
	if not biome or data.BestHeight < biome.unlock then
		return false
	end
	data.Biome = biomeId
	push(player)
	travel(player, biomeId)
	return true
end

-- ===================== AUTO (GAMEPASS) =====================
-- SetAuto("Train", "Fuerza"|"Agilidad"|"Dureza"|nil)  ·  SetAuto("Throw", true|false)
SetAutoFunc.OnServerInvoke = function(player, kind, value)
	if kind == "Train" then
		if value ~= nil and (typeof(value) ~= "string" or not Config.Stats[value]) then
			return false
		end
		if value and not ownsPass(player, "AutoTrain") then
			MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.AutoTrain)
			return false, "Necesitas el gamepass Auto-Entrenar"
		end
		autoTrain[player] = value
	elseif kind == "Throw" then
		if value and not ownsPass(player, "AutoThrow") then
			MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.AutoThrow)
			return false, "Necesitas el gamepass Auto-Lanzar"
		end
		autoThrow[player] = value and true or nil
	else
		return false
	end
	push(player)
	return true
end

local lastAutoTrain = {}
Players.PlayerRemoving:Connect(function(player)
	lastAutoTrain[player] = nil
end)
task.spawn(function()
	while true do
		task.wait(0.1)
		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local stat = autoTrain[player]
			if stat and now - (lastAutoTrain[player] or 0) >= Config.AutoTrainInterval then
				lastAutoTrain[player] = now
				train(player, stat)
			end
			if autoThrow[player] then
				local result = doThrow(player)
				if result and result.ok then
					result.auto = true -- el cliente muestra la versión rápida, sin cinemática
					ThrowResultEvent:FireClient(player, result)
				end
			end
		end
	end
end)

-- ===================== LEADERBOARD GLOBAL =====================
local boardPart = Instance.new("Part")
boardPart.Name = "LeaderboardGlobal"
boardPart.Anchored = true
boardPart.Size = Vector3.new(14, 18, 1)
boardPart.CFrame = Config.Leaderboard.LookAt and CFrame.lookAt(Config.Leaderboard.Pos, Config.Leaderboard.LookAt)
	or CFrame.new(Config.Leaderboard.Pos)
boardPart.Color = Color3.fromRGB(25, 25, 35)
boardPart.Parent = workspace

local surface = Instance.new("SurfaceGui")
surface.Face = Enum.NormalId.Front -- mira hacia la plaza (-Z)
surface.CanvasSize = Vector2.new(400, 520)
surface.Parent = boardPart
local boardLabel = Instance.new("TextLabel")
boardLabel.Size = UDim2.fromScale(1, 1)
boardLabel.BackgroundTransparency = 1
boardLabel.TextColor3 = Color3.new(1, 1, 1)
boardLabel.Font = Enum.Font.GothamBold
boardLabel.TextSize = 26
boardLabel.TextYAlignment = Enum.TextYAlignment.Top
boardLabel.RichText = true
boardLabel.Text = "🏆 TOP ALTURA\n\nCargando..."
boardLabel.Parent = surface

local nameCache = {}
local function nameFor(userId)
	if not nameCache[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		nameCache[userId] = ok and name or ("#" .. userId)
	end
	return nameCache[userId]
end

task.spawn(function()
	while true do
		local ok, pages = pcall(function()
			return DataManager.LeaderboardStore:GetSortedAsync(false, Config.Leaderboard.Top)
		end)
		if ok then
			local lines = { "<b>🏆 TOP ALTURA</b>", "" }
			for rank, entry in ipairs(pages:GetCurrentPage()) do
				local userId = tonumber(string.sub(entry.key, 3)) -- clave "u_123"
				table.insert(lines, string.format("%d. %s  %s m", rank, nameFor(userId), Formulas.Abbrev(entry.value)))
			end
			boardLabel.Text = table.concat(lines, "\n")
		end
		task.wait(Config.Leaderboard.Refresh)
	end
end)
