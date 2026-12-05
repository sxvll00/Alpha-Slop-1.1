---
tags: [juego-lanzamiento, código]
tipo: Script
ubicacion: ServerScriptService
---
# 24 GameServer (código)
↑ [[00 Índice]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `Script` |
| **Dónde va** | `ServerScriptService` |
| **Nombre exacto** | `GameServer` |

El cerebro del juego. Crea los Remotes y los leaderstats, y gestiona entrenar, lanzar, rebirth, equipar mascotas y cambiar de bioma. Todo se valida y se calcula aquí. Desde la v0.2 también gestiona las [[40 Zonas de entrenamiento]], la [[41 Fusión de mascotas]], los [[42 Objetos lanzables y monedas]], el [[43 Leaderboard global]] y el [[44 Auto-entrenar y auto-lanzar]].

Relacionado: [[03 Lanzamiento y rotura]] · [[07 Rebirth y progresión]] · [[06 Mascotas]]

## Código (copia todo el bloque)
```lua
-- Script (normal, de servidor): ServerScriptService/GameServer
-- Lógica autoritativa: entrenar (con zonas), lanzar, monedas y objetos lanzables, rebirth,
-- mascotas (equipar, fusionar y granja), biomas, viajes por el mapa, leaderboard global y auto-entrenar / auto-lanzar.
-- El cliente solo pide acciones; TODO el cálculo de altura y drops se hace aquí (anti-exploit).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local rng = Random.new()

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
local FuseFunc         = makeRemote("RemoteFunction", "FusePet")
local SetBiomeFunc     = makeRemote("RemoteFunction", "SetBiome")
local BuyThrowableFunc = makeRemote("RemoteFunction", "BuyThrowable")
local SetAutoFunc      = makeRemote("RemoteFunction", "SetAuto")
local GetDataFunc      = makeRemote("RemoteFunction", "GetData")
local FarmPetFunc      = makeRemote("RemoteFunction", "ToggleFarmPet")
local UpgradeFarmFunc  = makeRemote("RemoteFunction", "UpgradeFarm")
local NotifyEvent      = makeRemote("RemoteEvent", "Notify") -- avisos del servidor (toast en el cliente)

remotes.Parent = ReplicatedStorage

-- ===================== ESTADO EN MEMORIA =====================
local lastTrain = {}     -- [player] = os.clock()
local lastThrow = {}
local autoTrain = {}     -- [player] = "Fuerza" | "Agilidad" | "Dureza" | nil
local autoThrow = {}     -- [player] = true | nil
local passCache = {}     -- [player] = { [passKey] = bool }

-- ===================== HELPERS =====================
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

-- ===================== GRANJA DE MASCOTAS (datos) =====================
local PetFarms = require(script.Parent:WaitForChild("PetFarms"))

-- Quita de la granja ids que ya no existen y lo que sobre del aforo.
local function sanitizeFarm(data)
	local owned = {}
	for _, p in ipairs(data.Pets) do
		owned[p.id] = true
	end
	local cap = PetFarms.Capacity(data)
	local clean, seen = {}, {}
	for _, id in ipairs(data.FarmPets) do
		if owned[id] and not seen[id] and #clean < cap then
			seen[id] = true
			table.insert(clean, id)
		end
	end
	data.FarmPets = clean
end

-- Mete una mascota en la granja si hay hueco (para AutoPlace).
local function autoPlace(data, petId)
	if Config.PetFarm.AutoPlace and #data.FarmPets < PetFarms.Capacity(data) then
		table.insert(data.FarmPets, petId)
	end
end

-- La primera vez (o con datos viejos), llena la granja con tus mejores mascotas.
local function initFarm(data)
	if data.FarmInit then
		sanitizeFarm(data)
		return
	end
	local sorted = table.clone(data.Pets)
	table.sort(sorted, function(a, b)
		return Formulas.OwnedPetMult(a) > Formulas.OwnedPetMult(b)
	end)
	data.FarmPets = {}
	for i = 1, math.min(#sorted, PetFarms.Capacity(data)) do
		table.insert(data.FarmPets, sorted[i].id)
	end
	data.FarmInit = true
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
-- Todo el mapa (lobby, mercado, zona de entrenamiento con sus aparatos y granjas) lo construye MapBuilder al arrancar.
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local equipmentFolder, mapModel = MapBuilder.Build()
PetFarms.Init(mapModel)

local LeaveActivityEvent = makeRemote("RemoteEvent", "LeaveActivity")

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

-- ===================== VIAJES (piedras de viaje del mapa) =====================
local function teleport(player, destination)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local cf
	if destination == "Granja" then
		cf = PetFarms.Entrance(player)
		if not cf then
			NotifyEvent:FireClient(player, "🐾 En este servidor no te ha tocado granja (están todas ocupadas)")
			return
		end
	else
		local pos = Config.Map.Teleports[destination]
		if not pos then
			return
		end
		cf = CFrame.new(pos)
	end
	stopActivity(player, false)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = cf + Vector3.new(0, 3.5, 0)
end

for _, stone in ipairs(mapModel:WaitForChild("Teleports"):GetChildren()) do
	local destination = stone:GetAttribute("Teleport")
	for _, p in ipairs(stone:GetDescendants()) do
		if p:IsA("ProximityPrompt") then
			p.Triggered:Connect(function(player)
				teleport(player, destination)
			end)
		end
	end
end

local function hookCharacter(player)
	player.CharacterAdded:Connect(function(char)
		stopActivity(player, false) -- respawn: suelta el aparato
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
	if Formulas.ZoneAt(root.Position) == statName then
		return 1
	end
	return 0
end

-- ===================== SNAPSHOT =====================
local function snapshot(player)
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
	return {
		Fuerza = data.Fuerza,
		Agilidad = data.Agilidad,
		Dureza = data.Dureza,
		Rebirths = data.Rebirths,
		BestHeight = data.BestHeight,
		Biome = data.Biome,
		Pets = data.Pets,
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
		TrainMult = Formulas.TrainMultiplier(data.Rebirths, equippedMults(data)),
		RebirthCost = Formulas.RebirthCost(data.Rebirths),
		Unlocked = unlockedBiomes(data),
		-- Granja
		FarmPets = data.FarmPets,
		FarmCapacity = PetFarms.Capacity(data),
		FarmLevel = data.FarmLevel,
		FarmPlot = player:GetAttribute("FarmPlot"),
	}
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

local function push(player)
	updateLeaderstats(player)
	local data = DataManager.Get(player)
	if data then
		PetFarms.Refresh(player, data)
	end
	DataUpdated:FireClient(player, snapshot(player))
end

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

	initFarm(data)
	local plot = PetFarms.Assign(player)
	push(player)
	if plot then
		NotifyEvent:FireClient(player, "🐾 Tu granja es la parcela " .. plot .. " (abajo del mapa)")
	else
		NotifyEvent:FireClient(player, "🐾 Las granjas de este servidor están llenas: tus mascotas te esperan a salvo")
	end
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
	stopActivity(player, false)
	activity[player] = nil
end)

GetDataFunc.OnServerInvoke = function(player)
	return snapshot(player)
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
	local gain = Config.Training.ClickGain * Config.Stats[statName].base * mult * bonus
	data[statName] += gain
	push(player)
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

	local added = false
	if #data.Pets < Config.MaxInventory then
		local id = HttpService:GenerateGUID(false)
		table.insert(data.Pets, { id = id, name = pet.name })
		autoPlace(data, id)
		added = true
	end

	push(player)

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
	push(player)
	return true
end

-- Fusiona 5 mascotas iguales NO doradas y NO equipadas en 1 Dorada.
FuseFunc.OnServerInvoke = function(player, petName)
	local data = DataManager.Get(player)
	if not data or typeof(petName) ~= "string" or not Formulas.FindPet(petName) then
		return false, "Mascota no válida"
	end
	local equippedSet = {}
	for _, id in ipairs(data.Equipped) do
		equippedSet[id] = true
	end
	local candidates = {}
	for i, p in ipairs(data.Pets) do
		if p.name == petName and not p.golden and not equippedSet[p.id] then
			table.insert(candidates, i)
			if #candidates == Config.Fusion.Amount then
				break
			end
		end
	end
	if #candidates < Config.Fusion.Amount then
		return false, string.format("Necesitas %d %s sin equipar", Config.Fusion.Amount, petName)
	end
	for i = #candidates, 1, -1 do -- borrar de atrás hacia delante para no mover índices
		table.remove(data.Pets, candidates[i])
	end
	local goldenId = HttpService:GenerateGUID(false)
	table.insert(data.Pets, { id = goldenId, name = petName, golden = true })
	sanitizeFarm(data) -- las 5 fusionadas salen de la granja...
	autoPlace(data, goldenId) -- ...y entra la dorada si hay hueco
	push(player)
	return true, "¡" .. petName .. " Dorado!"
end

-- Mete o saca (toggle) una mascota de tu granja.
FarmPetFunc.OnServerInvoke = function(player, petId)
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return false
	end
	for i, id in ipairs(data.FarmPets) do
		if id == petId then
			table.remove(data.FarmPets, i)
			push(player)
			return true, "Ha salido de la granja"
		end
	end
	local owns = false
	for _, p in ipairs(data.Pets) do
		if p.id == petId then
			owns = true
			break
		end
	end
	if not owns then
		return false, "Mascota no válida"
	end
	local cap = PetFarms.Capacity(data)
	if #data.FarmPets >= cap then
		return false, "Tu granja está llena (" .. cap .. "/" .. cap .. ")"
	end
	table.insert(data.FarmPets, petId)
	push(player)
	return true, "¡A la granja!"
end

-- Mejora de aforo (preparada para el futuro: con Config.PetFarm.MaxLevel = 0 está desactivada).
UpgradeFarmFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data then
		return false, "Sin datos"
	end
	local level = data.FarmLevel or 0
	if level >= Config.PetFarm.MaxLevel then
		return false, "¡Próximamente!"
	end
	local cost = Config.PetFarm.UpgradeCosts[level + 1]
	if not cost then
		return false, "¡Próximamente!"
	end
	if data.Coins < cost then
		return false, "Te faltan " .. Formulas.Abbrev(cost - data.Coins) .. " monedas"
	end
	data.Coins -= cost
	data.FarmLevel = level + 1
	push(player)
	return true, "Aforo de la granja: " .. PetFarms.Capacity(data)
end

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
	-- Aquí puedes teletransportar al jugador a la zona del bioma:
	-- local spawn = workspace.Biomes:FindFirstChild(biomeId) ...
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
boardPart.CFrame = CFrame.lookAt(Config.Leaderboard.Pos, Config.Leaderboard.LookAt) -- en el Mercado
boardPart.Color = Color3.fromRGB(25, 25, 35)
boardPart.Parent = workspace

local surface = Instance.new("SurfaceGui")
surface.Face = Enum.NormalId.Front -- mira hacia Config.Leaderboard.LookAt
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
```
