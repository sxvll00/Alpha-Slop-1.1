---
tags: [juego-lanzamiento, código]
tipo: Script
ubicacion: ServerScriptService
---
# 24 GameServer (código)
↑ [[00 Índice Lanzamiento]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `Script` |
| **Dónde va** | `ServerScriptService` |
| **Nombre exacto** | `GameServer` |

El cerebro del juego. Crea los Remotes y los leaderstats, y gestiona entrenar, lanzar, rebirth, equipar mascotas y cambiar de bioma. Todo se valida y se calcula aquí.

Relacionado: [[03 Lanzamiento y rotura]] · [[07 Rebirth y progresión]] · [[06 Mascotas]]

## Código (copia todo el bloque)
```lua
-- Script (normal, de servidor): ServerScriptService/GameServer
-- Lógica autoritativa: entrenar, lanzar, rebirth, equipar mascotas, cambiar de bioma.
-- El cliente solo pide acciones; TODO el cálculo de altura y drops se hace aquí (anti-exploit).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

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

local TrainEvent   = makeRemote("RemoteEvent", "Train")
local DataUpdated  = makeRemote("RemoteEvent", "DataUpdated")
local ThrowFunc    = makeRemote("RemoteFunction", "Throw")
local RebirthFunc  = makeRemote("RemoteFunction", "Rebirth")
local EquipFunc    = makeRemote("RemoteFunction", "EquipPet")
local SetBiomeFunc = makeRemote("RemoteFunction", "SetBiome")
local GetDataFunc  = makeRemote("RemoteFunction", "GetData")

remotes.Parent = ReplicatedStorage

-- ===================== HELPERS =====================
local lastTrain = {}  -- [player] = os.clock()
local lastThrow = {}

local function equippedMults(data)
	local mults = {}
	local equippedSet = {}
	for _, id in ipairs(data.Equipped) do
		equippedSet[id] = true
	end
	for _, owned in ipairs(data.Pets) do
		if equippedSet[owned.id] then
			local pet = Formulas.FindPet(owned.name)
			if pet then
				table.insert(mults, pet.mult)
			end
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

-- Lo que el cliente necesita para pintar la UI.
local function snapshot(player)
	local data = DataManager.Get(player)
	if not data then
		return nil
	end
	local height = Formulas.Height(data.Fuerza, data.Agilidad)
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
		-- Derivados
		Height = height,
		BreakFactor = breakFactor,
		Luck = Formulas.Luck(score, biome.reqAltura),
		Cooldown = Formulas.ThrowCooldown(data.Agilidad),
		TrainMult = Formulas.TrainMultiplier(data.Rebirths, equippedMults(data)),
		RebirthCost = Formulas.RebirthCost(data.Rebirths),
		Unlocked = unlockedBiomes(data),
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

	push(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do -- por si alguien entró antes de que corriera el script
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	lastTrain[player] = nil
	lastThrow[player] = nil
end)

GetDataFunc.OnServerInvoke = function(player)
	return snapshot(player)
end

-- ===================== ENTRENAR =====================
TrainEvent.OnServerEvent:Connect(function(player, statName)
	local data = DataManager.Get(player)
	if not data or typeof(statName) ~= "string" or not Config.Stats[statName] then
		return
	end
	local now = os.clock()
	if lastTrain[player] and now - lastTrain[player] < Config.TrainCooldown then
		return
	end
	lastTrain[player] = now

	local mult = Formulas.TrainMultiplier(data.Rebirths, equippedMults(data))
	data[statName] += Config.Stats[statName].base * mult
	push(player)
end)

-- ===================== LANZAR =====================
ThrowFunc.OnServerInvoke = function(player)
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

	local biome = Formulas.GetBiome(data.Biome)
	local variance = rng:NextNumber(0.85, 1.15) -- cada lanzamiento es un poco distinto
	local height = Formulas.Height(data.Fuerza, data.Agilidad) * variance
	local breakFactor = Formulas.BreakFactor(data.Dureza)
	local score = Formulas.ThrowScore(height, breakFactor)
	local luck = Formulas.Luck(score, biome.reqAltura)
	local pet = Formulas.RollPet(biome, luck, rng)

	data.TotalThrows += 1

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
		table.insert(data.Pets, { id = HttpService:GenerateGUID(false), name = pet.name })
		added = true
	end

	push(player)

	return {
		ok = true,
		height = height,
		breakFactor = breakFactor,
		score = score,
		luck = luck,
		pet = { name = pet.name, rarity = pet.rarity, mult = pet.mult },
		added = added,
		newRecord = newRecord,
		newUnlocks = newUnlocks,
		cooldown = cd,
	}
end

-- ===================== REBIRTH =====================
RebirthFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data then
		return false, "Sin datos"
	end
	local total = data.Fuerza + data.Agilidad + data.Dureza
	local cost = Formulas.RebirthCost(data.Rebirths)
	if total < cost then
		return false, "Necesitas " .. Formulas.Abbrev(cost) .. " stats totales"
	end
	data.Fuerza, data.Agilidad, data.Dureza = 0, 0, 0
	data.Rebirths += 1
	-- Mantiene mascotas, récord y biomas desbloqueados.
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
```
