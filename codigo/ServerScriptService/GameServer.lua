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
local Progresion = require(script.Parent:WaitForChild("Progresion")) -- nivel, combo, eventos, ruleta y celebraciones
local Fisico = require(script.Parent:WaitForChild("Fisico"))         -- músculos y velocidad según tus stats
local Misiones = require(script.Parent:WaitForChild("Misiones"))     -- fase L: misiones diarias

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
local LanzadoEvent = makeRemote("RemoteEvent", "LanzamientoPasillo") -- vuelo por el pasillo (lo pinta PasilloCliente)
local MontarEvent      = makeRemote("RemoteEvent", "MontarPasillo")       -- te montas en tu criatura (PasilloCliente)
local CancelarEvent    = makeRemote("RemoteEvent", "CancelarPasillo")     -- no paraste la barra a tiempo
local PowerStartFunc   = makeRemote("RemoteFunction", "PowerStart")       -- empieza a contar la barra de potencia
local PowerStopEvent   = makeRemote("RemoteEvent", "PowerStop")           -- has parado la barra
local BonusCarreraEvent = makeRemote("RemoteEvent", "BonusCarrera")      -- estrellas cogidas y golpes en la carrera montada
local SellPetFunc      = makeRemote("RemoteFunction", "SellPet")         -- vender una criatura por monedas
local IrAGranjaEvent   = makeRemote("RemoteEvent", "IrAGranja")          -- fase H: botón 🏡 del HUD (la piedra de viaje ya no existe)

remotes.Parent = ReplicatedStorage

-- ===================== ESTADO EN MEMORIA =====================
local lastTrain = {}     -- [player] = os.clock()
local lastThrow = {}
local throwInfo = {} -- [player] = datos del último lanzamiento (para la caída en la carrera por falta de Dureza)
local autoTrain = {}     -- [player] = "Fuerza" | "Agilidad" | "Dureza" | nil
local autoThrow = {}     -- [player] = true | nil
local passCache = {}     -- [player] = { [passKey] = bool }
local launching = {}     -- [player] = "montando" | "volando" (Fase A: declarado aquí para que el auto-lanzar lo vea)

-- Fase A (S4): límite de ritmo por jugador y remoto. Cada llamada reenvía datos al cliente: sin límite se podía
-- saturar la red del servidor pulsando muy rápido o con un script.
local lastCall = {} -- [player] = { [clave] = os.clock() }
local function tooFast(player, key, gap)
	local t = lastCall[player]
	if not t then
		t = {}
		lastCall[player] = t
	end
	local now = os.clock()
	if t[key] and now - t[key] < gap then
		return true
	end
	t[key] = now
	return false
end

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
		-- 0 = gratis solo para probar en Studio. Publicado, sin ID real no se regala (lo aprendido en la 1.1).
		return game:GetService("RunService"):IsStudio()
	end
	passCache[player] = passCache[player] or {}
	if passCache[player][passKey] == nil then
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		passCache[player][passKey] = ok and owns or false
	end
	return passCache[player][passKey]
end

for key, id in pairs(Config.GamePasses) do
	if id == 0 then
		warn("[GameServer] Config.GamePasses." .. key .. " = 0: pon el ID real antes de publicar (en Studio es gratis para probar).")
	end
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
-- Pasillo de lanzamiento con las 5 zonas, muros del mapa, borde de lanzamiento y barrera invisible
local Pasillo = require(script.Parent:WaitForChild("Pasillo"))
local launchPad = Pasillo.Build(mapModel)
-- Fases C-E: salón de mascotas, incubadoras y demás edificios del lobby (si falla, el juego sigue sin ellos)
do
	local okZ, errZ = pcall(function()
		require(script.Parent:WaitForChild("ZonasLobby")).Build(mapModel)
	end)
	if not okZ then
		warn("[GameServer] ZonasLobby: " .. tostring(errZ))
	end
	-- 🎄 ALPHA 1.4: remodelación navideña (murallas de hielo, parcelas, ambiente). Si falla, el juego sigue igual.
	local okN, errN = pcall(function()
		require(script.Parent:WaitForChild("Navidad")).Build(mapModel)
	end)
	if not okN then
		warn("[GameServer] Navidad: " .. tostring(errN))
	end
	-- Remodelación total (nota 82): plaza mayor, pórticos, edificios de Blender. Solo decorado; si falla, sigue igual.
	local okR, errR = pcall(function()
		require(script.Parent:WaitForChild("Remodelacion")).Build(mapModel)
	end)
	if not okR then
		warn("[GameServer] Remodelacion: " .. tostring(errR))
	end
	-- Rediseño del pasillo de la carrera (modelos de Blender). Va el último. Si falla, el juego sigue igual.
	local okD, errD = pcall(function()
		require(script.Parent:WaitForChild("PasilloDojo")).Aplicar(mapModel)
	end)
	if not okD then
		warn("[GameServer] PasilloDojo: " .. tostring(errD))
	end
	-- ALPHA 1.3: relieve de los muros del pasillo y puntos donde cada cliente pone la decoración de su bioma.
	local okV, errV = pcall(function()
		require(script.Parent:WaitForChild("RelieveMuros")).Aplicar(mapModel)
	end)
	if not okV then
		warn("[GameServer] RelieveMuros: " .. tostring(errV))
	end
end
-- Fase J (rendimiento): el pasillo tiene ~7.400 piezas. Los 2.351 cuadros de los muros van pegados a un muro que ya
-- choca, así que no necesitan colisión, consultas, toques ni sombra. El resto del pasillo deja de generar eventos
-- de toque (solo se escucha la plataforma de lanzamiento); la carrera usa consultas, que no se tocan.
do
	local pas = mapModel:FindFirstChild("Pasillo")
	if pas then
		local muros = pas:FindFirstChild("Muros")
		local n = 0
		for _, d in ipairs(pas:GetDescendants()) do
			if d:IsA("BasePart") and d ~= launchPad and not d:FindFirstChildOfClass("TouchTransmitter") then
				d.CanTouch = false
				if d.Parent == muros and d.Size.Y < 59 then
					d.CanCollide, d.CanQuery, d.CastShadow = false, false, false
					n += 1
				end
			end
		end
		pas:SetAttribute("CuadrosSinFisica", n)
	end
	-- Apartado 19: lo mismo para el resto del mapa (lobby, granjas, zonas...). En todo el juego solo se escuchan
	-- toques en la plataforma de lanzamiento y en los huevos/objetos de evento, que van fuera de Map.
	local m = 0
	for _, d in ipairs(mapModel:GetDescendants()) do
		if d:IsA("BasePart") and d.CanTouch and d ~= launchPad and not d:FindFirstChildOfClass("TouchTransmitter") then
			d.CanTouch = false
			m += 1
		end
	end
	mapModel:SetAttribute("PiezasSinToque", m)
	-- Apartado 19 (segunda pasada): las piezas pequeñas (menos de 1,5 studs) apenas se notan en la sombra y
	-- suman mucho (unas 2.000). Sin sombra. Y los adornos pequeños (flores, ojos, pomos...) dejan de chocar:
	-- no sirven de suelo y hacían tropezar. No se tocan los aparatos (Equipment), los teletransportes, las presas
	-- de escalada de Agilidad ni las piezas con botón o aviso de tecla.
	local NO_TOCAR = { Equipment = true, Teleports = true, ZonaAgilidad = true }
	local NOMBRES_FUNCIONALES = { Base = true, Boton = true, Presa = true }
	local sinSombra, sinChoque = 0, 0
	for _, top in ipairs(mapModel:GetChildren()) do
		local libreDeChoque = not NO_TOCAR[top.Name]
		for _, d in ipairs(top:GetDescendants()) do
			if d:IsA("BasePart") and math.max(d.Size.X, d.Size.Y, d.Size.Z) < 1.5 then
				if d.CastShadow then
					d.CastShadow = false
					sinSombra += 1
				end
				if libreDeChoque and d.CanCollide and not NOMBRES_FUNCIONALES[d.Name]
					and not d:FindFirstChildWhichIsA("ProximityPrompt") and not d:FindFirstChildWhichIsA("ClickDetector") then
					d.CanCollide = false
					sinChoque += 1
				end
			end
		end
	end
	mapModel:SetAttribute("PiezasPequenasSinSombra", sinSombra)
	mapModel:SetAttribute("AdornosSinChoque", sinChoque)
end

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

-- Fase H: SlopLimpieza quitó la piedra de viaje a la granja, así que solo se llegaba andando. El botón 🏡 del
-- HUD (ExtrasCliente) pide viajar a tu parcela. Mismo camino que la piedra; no se puede en mitad de una carrera.
IrAGranjaEvent.OnServerEvent:Connect(function(player)
	if tooFast(player, "IrAGranja", 3) or launching[player] then
		return
	end
	teleport(player, "Granja")
end)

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
		Fisico.OnCharacter(player, char, DataManager.Get)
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
			-- ⛏️ el rango de mineral de tus máquinas de esta stat multiplica lo que ganas en el aparato
			local data = DataManager.Get(player)
			local rango = data and data.Maquinas and data.Maquinas[statName] or 1
			return Config.Training.EquipmentMult * Config.MaquinaMult(rango)
		end
	end
	if Formulas.ZoneAt(root.Position) == statName then
		return 1
	end
	return 0
end

-- ===================== DINERO DE LAS CRIATURAS =====================
-- Monedas por segundo que dan las criaturas que viven en tu granja (rareza × zona × variante).
local function farmIncome(data)
	local byId = {}
	for _, owned in ipairs(data.Pets) do
		byId[owned.id] = owned
	end
	local total = 0
	for _, id in ipairs(data.FarmPets) do
		if byId[id] then
			total += Formulas.PetIncome(byId[id])
		end
	end
	return total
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
		RideSpeed = Formulas.RideSpeed(data.Agilidad),
		MaxHits = Formulas.MaxHits(data.Dureza),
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
		-- Progresión (nivel, combo, ruleta, ajustes) y multiplicadores activos
		TrainBoost = Progresion.TrainMult(player),
		LuckBoost = Progresion.LuckMult(player),
		Income = 0, -- se rellena abajo (monedas/s de las criaturas de tu granja)
	}
end
local baseSnapshot = snapshot
snapshot = function(player)
	local snap = baseSnapshot(player)
	local data = DataManager.Get(player)
	if snap and data then
		Progresion.Snapshot(player, data, snap)
		snap.Income = farmIncome(data) * Progresion.CoinMult(player)
		snap.FichasEvento = data.FichasEvento or 0
		snap.Maquinas = data.Maquinas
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

-- Lo aprendido en la 1.1 (lag al entrenar): la lista de criaturas solo viaja cuando cambia.
-- Si no ha cambiado, el snapshot va sin Pets y el cliente conserva la que ya tenía.
local petsSent = {} -- [player] = firma de la última lista enviada

-- ===================== EVOLUCIÓN: XP de las equipadas =====================
-- { [id] = { lvl, xp } } de las equipadas (lo único que cambia en cada clic)
local function equippedXP(data)
	local set = {}
	for _, id in ipairs(data.Equipped) do
		set[id] = true
	end
	local out = {}
	for _, p in ipairs(data.Pets) do
		if set[p.id] then
			out[p.id] = { Formulas.Level(p), p.xp or 0 }
		end
	end
	return out
end

local PetLevelUpEvent = makeRemote("RemoteEvent", "PetLevelUp") -- { {id, name, lvl, canEvolve} }
-- Da XP a las equipadas. Si alguna sube de nivel, avisa al cliente.
local function giveEquippedXP(player, data, amount)
	local set = {}
	for _, id in ipairs(data.Equipped) do
		set[id] = true
	end
	local ups = {}
	for _, p in ipairs(data.Pets) do
		if set[p.id] and Formulas.AddXP(p, amount) > 0 then
			table.insert(ups, { id = p.id, name = Formulas.DisplayName(p), lvl = p.lvl, canEvolve = Formulas.CanEvolve(p) })
		end
	end
	if #ups > 0 then
		PetLevelUpEvent:FireClient(player, ups)
	end
	return ups
end

local function equippedKey(data)
	local byId = {}
	for _, owned in ipairs(data.Pets) do
		byId[owned.id] = owned
	end
	local list = {}
	for _, id in ipairs(data.Equipped) do
		local owned = byId[id]
		if owned then
			table.insert(list, owned.name .. "|" .. Formulas.OwnedVariant(owned).id .. "|" .. Formulas.Stage(owned))
		end
	end
	return table.concat(list, ";")
end

local lastSnap = {} -- apartado 16: último snapshot pedido por GetData (se borra en cada push para no dar datos viejos)
local function push(player)
	lastSnap[player] = nil
	updateLeaderstats(player)
	local data = DataManager.Get(player)
	if data then
		Misiones.Check(player, data) -- fase M: logros (paga dentro de data antes del snapshot)
		PetFarms.Refresh(player, data)
		Fisico.Update(player, data)
		-- Las criaturas equipadas te siguen en 3D (las dibuja cada cliente: MascotasSeguidoras)
		player:SetAttribute("MascotasEquipadas", equippedKey(data))
		-- Rango de mineral de cada máquina (lo usan el HUD y el color de las máquinas en el cliente)
		for _, st in ipairs({ "Fuerza", "Agilidad", "Dureza" }) do
			local r = data.Maquinas and data.Maquinas[st] or 1
			if player:GetAttribute("Maquina" .. st) ~= r then
				player:SetAttribute("Maquina" .. st, r)
			end
		end
	end
	local snap = snapshot(player)
	if snap and data then
		-- La XP cambia en cada clic: va aparte (EquippedXP) y no cuenta en la firma de la lista
		local parts = { #data.Pets }
		for _, p in ipairs(data.Pets) do
			table.insert(parts, p.id .. p.name .. tostring(p.variant) .. tostring(p.golden) .. (p.stage or 1) .. "/" .. (p.lvl or 1))
		end
		local sig = table.concat(parts, ";")
		snap.EquippedXP = equippedXP(data)
		if petsSent[player] == sig then
			snap.Pets = nil
		else
			petsSent[player] = sig
		end
	end
	DataUpdated:FireClient(player, snap)
end

-- Entrenar ya no envía los datos en cada clic: se agrupan y salen como mucho cada Config.SyncInterval s.
local pendingPush = {}
local function pushSoon(player)
	pendingPush[player] = true
end
Misiones.Init({ push = push, makeRemote = makeRemote, notify = function(p, msg)
	NotifyEvent:FireClient(p, msg)
end })
task.spawn(function()
	while true do
		task.wait(Config.SyncInterval or 0.25)
		for player in pairs(pendingPush) do
			pendingPush[player] = nil
			if player.Parent then
				push(player)
			end
		end
	end
end)

-- ===================== PROGRESIÓN (nivel, combo, eventos, ruleta) =====================
Progresion.Init({
	DataManager = DataManager,
	push = push,
	equippedMults = equippedMults,
	autoPlace = autoPlace,
	makeRemote = makeRemote,
	notify = function(player, msg)
		NotifyEvent:FireClient(player, msg)
	end,
	notifyAll = function(msg)
		NotifyEvent:FireAllClients(msg)
	end,
})

-- ===================== 🛒 TIENDA, HUEVOS, TRADES Y ROBUX (fase 3) =====================
local Tienda = require(script.Parent:WaitForChild("Tienda"))
Tienda.Init({
	DataManager = DataManager,
	push = push,
	autoPlace = autoPlace,
	sanitizeFarm = sanitizeFarm,
	makeRemote = makeRemote,
	Progresion = Progresion,
	farmIncome = farmIncome,
	unlockedBiomes = unlockedBiomes,
	notify = function(player, msg)
		NotifyEvent:FireClient(player, msg)
	end,
	notifyAll = function(msg)
		NotifyEvent:FireAllClients(msg)
	end,
})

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

	-- Datos antiguos: fuera criaturas que ya no existen y bioma válido
	local valid, validIds = {}, {}
	for _, owned in ipairs(data.Pets) do
		if Formulas.FindPet(owned.name) then
			table.insert(valid, owned)
			validIds[owned.id] = true
		end
	end
	data.Pets = valid
	local eq = {}
	for _, id in ipairs(data.Equipped) do
		if validIds[id] then
			table.insert(eq, id)
		end
	end
	data.Equipped = eq
	if not Formulas.GetBiome(data.Biome) then
		data.Biome = Config.Biomes[1].id
	end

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

-- Fase K: solo hay Config.PetFarm.Plots parcelas. Cuando alguien se va, su parcela pasa al primero que se quedó sin
-- ella (antes se quedaba libre hasta que entrara alguien nuevo). Se espera un poco para que PetFarms.Release la suelte.
Players.PlayerRemoving:Connect(function(leaving)
	task.wait(1)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= leaving and p.Parent and not p:GetAttribute("FarmPlot") and DataManager.Get(p) then
			local plot = PetFarms.Assign(p)
			if not plot then
				break
			end
			push(p)
			NotifyEvent:FireClient(p, "🐾 ¡Se ha quedado libre una granja! Ahora la parcela " .. plot .. " es tuya (botón 🏡)")
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastTrain[player] = nil
	lastThrow[player] = nil
	petsSent[player] = nil
	pendingPush[player] = nil
	autoTrain[player] = nil
	autoThrow[player] = nil
	passCache[player] = nil
	lastCall[player] = nil
	stopActivity(player, false)
	activity[player] = nil
	Progresion.Remove(player)
	Fisico.Remove(player)
end)

-- Apartado 16: el snapshot es grande (lista de criaturas). Si un cliente lo pide muchas veces seguidas se le
-- devuelve el último durante 0,25 s en vez de rehacerlo cada vez.
Players.PlayerRemoving:Connect(function(p)
	lastSnap[p] = nil
end)
GetDataFunc.OnServerInvoke = function(player)
	local c = lastSnap[player]
	if c and os.clock() - c.t < 0.25 then
		return c.s
	end
	local s = snapshot(player)
	lastSnap[player] = { t = os.clock(), s = s }
	return s
end

-- ===================== 🥚 HUEVO DE ENTRENAMIENTO (x2 stats 8 s) =====================
local HuevoEntreno = require(script.Parent:WaitForChild("HuevoEntreno"))
HuevoEntreno.Init({ makeRemote = makeRemote })

-- ===================== ENTRENAR =====================
local function train(player, statName, isAuto)
	local data = DataManager.Get(player)
	if not data then
		return 0
	end
	local bonus = trainingBonus(player, statName)
	if bonus <= 0 then
		return 0 -- fuera de la zona no se farmea nada
	end
	-- El combo solo cuenta clicando a mano (el auto-entrenar no lo sube)
	local mult = Formulas.TrainMultiplier(data.Rebirths, equippedMults(data)) * Progresion.TrainMult(player, isAuto)
	local gain = Config.Training.ClickGain * Config.Stats[statName].base * mult * bonus
	data[statName] += gain
	Progresion.OnTrain(player, data, gain, isAuto)
	if not isAuto then
		HuevoEntreno.OnTrain(player)
		Misiones.Add(player, "Entrenar", 1)
	end
	giveEquippedXP(player, data, Config.Evolution.XPPerTrain)
	pushSoon(player)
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
local MAX_POWER_MULT = 1
for _, lv in ipairs(Config.Power.Levels) do
	if typeof(lv.mult) == "number" and lv.mult > MAX_POWER_MULT then
		MAX_POWER_MULT = lv.mult
	end
end
local function doThrow(player, corridor, powerMult)
	-- 9A: nunca infinito, NaN ni por encima del mejor nivel de la barra
	if typeof(powerMult) ~= "number" or powerMult ~= powerMult then
		powerMult = 1
	end
	powerMult = math.clamp(powerMult, 0, MAX_POWER_MULT)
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
	local variance = rng:NextNumber(0.85, 1.15) -- cada lanzamiento es un poco distinto
	local height = Formulas.Height(data.Fuerza, data.Agilidad) * throwable.height * variance * (powerMult or 1)
	-- La distancia decide en qué zona del pasillo aterrizas y de qué zona es la criatura
	local biome, zoneIndex = Formulas.ZoneForDistance(height)
	data.Biome = biome.id
	local breakFactor = Formulas.BreakFactor(data.Dureza)
	local score = Formulas.ThrowScore(height, breakFactor)
	-- El bonus del objeto lanzable se aplica DESPUÉS del tope de suerte.
	local luck = Formulas.Luck(score, biome.reqAltura) * throwable.luck * Progresion.LuckMult(player)
	local pet = Formulas.RollPet(biome, luck, rng)
	-- Garantía (pity, de la revisión de la 1.1): tras Config.Pity.Lanzamientos sin Súper Raro o mejor, el siguiente lo es
	local pityHit = false
	if Config.Rarities[pet.rarity].tier >= 3 then
		data.SinSuperRaro = 0
	else
		data.SinSuperRaro = (data.SinSuperRaro or 0) + 1
		if data.SinSuperRaro >= Config.Pity.Lanzamientos then
			for _, p in ipairs(biome.pets) do
				if p.rarity == "SuperRaro" then
					pet = p
					pityHit = true
					break
				end
			end
			data.SinSuperRaro = 0
		end
	end
	local coins = math.floor(Formulas.Coins(score) * Progresion.CoinMult(player))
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
	local prevBest = data.BestHeight
	local newRecord = height > data.BestHeight
	if newRecord then
		data.BestHeight = height
	end
	local after = unlockedBiomes(data)
	local newUnlocks = {}
	for i = #before + 1, #after do
		table.insert(newUnlocks, after[i])
	end

	local variant = Formulas.RollVariant(rng)
	local owned = { id = HttpService:GenerateGUID(false), name = pet.name, variant = variant.id }
	local added = false
	local sold = nil
	if #data.Pets < Config.MaxInventory then
		table.insert(data.Pets, owned)
		autoPlace(data, owned.id)
		added = true
	else
		-- Inventario lleno: ya no se pierde, se vende sola por monedas
		sold = Formulas.SellValue(owned)
		data.Coins += sold
	end

	local result = {
		ok = true,
		height = height,
		breakFactor = breakFactor,
		score = score,
		luck = luck,
		coins = coins,
		throwable = throwable.id,
		pet = { name = pet.name, rarity = pet.rarity, mult = pet.mult, icon = pet.icon },
		chance = chance,
		biome = biome.id,
		zoneIndex = zoneIndex,
		variant = { id = variant.id, label = variant.label, icono = variant.icono, color = variant.color,
			chance = variant.peso / 100 },
		income = Formulas.PetIncome(owned),
		landingStuds = Formulas.LandingStuds(height),
		corridor = corridor == true,
		added = added,
		sold = sold,
		newRecord = newRecord,
		newUnlocks = newUnlocks,
		cooldown = cd,
		pity = pityHit,
		pityLeft = Config.Pity.Lanzamientos - (data.SinSuperRaro or 0),
	}
	throwInfo[player] = { ownedId = added and owned.id or nil, prevBest = prevBest, height = height, score = score, zoneIndex = zoneIndex,
		luckMult = throwable.luck * Progresion.LuckMult(player), variant = variant.id, rarity = pet.rarity }
	Progresion.OnThrow(player, data, result)
	giveEquippedXP(player, data, Config.Evolution.XPPerThrow)
	push(player)
	return result
end

ThrowFunc.OnServerInvoke = function(player)
	-- Fase A (S3): solo se lanza por el pasillo (botón JUGAR o pisando el borde), con carrera y barra de potencia.
	-- Ningún cliente usa ya este remoto (el botón LANZAR de ClientUI está oculto); se deja para no romper nada,
	-- pero ya no da criaturas ni monedas sin hacer la carrera.
	return { ok = false, reason = "pasillo" }
end

-- ===================== OBJETOS LANZABLES =====================
-- Compra el siguiente objeto de la lista (siempre se usa el mejor comprado).
-- ⛏️ Mejorar el rango de mineral de las máquinas de una stat (Hierro → Bronce → ... → Diamante)
local MejorarMaquinaFunc = makeRemote("RemoteFunction", "MejorarMaquina")
MejorarMaquinaFunc.OnServerInvoke = function(player, statName)
	if tooFast(player, "maquina", 0.3) then
		return false, "Espera un momento"
	end
	local data = DataManager.Get(player)
	if not data or typeof(statName) ~= "string" or not Config.Stats[statName] then
		return false, "Sin datos"
	end
	data.Maquinas = data.Maquinas or {}
	local rango = data.Maquinas[statName] or 1
	local siguiente = Config.Maquinas.Rangos[rango + 1]
	if not siguiente then
		return false, "Ya tienes el rango máximo"
	end
	local coste = Config.MaquinaCoste(rango + 1)
	if data.Coins < coste then
		return false, "Te faltan " .. Formulas.Abbrev(coste - data.Coins) .. " monedas"
	end
	data.Coins -= coste
	data.Maquinas[statName] = rango + 1
	player:SetAttribute("Maquina" .. statName, rango + 1)
	push(player)
	return true, siguiente.nombre
end

BuyThrowableFunc.OnServerInvoke = function(player)
	if tooFast(player, "lanzable", 0.3) then
		return false, "Espera un momento"
	end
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
	if tooFast(player, "rebirth", 0.5) then
		return false, "Espera un momento"
	end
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
	Progresion.OnRebirth(player, data)
	push(player)
	return true
end

-- ===================== MASCOTAS =====================
-- Equipa o desequipa (toggle) una mascota por id.
EquipFunc.OnServerInvoke = function(player, petId)
	if tooFast(player, "equipar", 0.15) then
		return false
	end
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
	if tooFast(player, "fusionar", 0.3) then
		return false, "Espera un momento"
	end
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
		if p.name == petName and Formulas.OwnedVariant(p).id == "Normal" and Formulas.Stage(p) == 1 and not equippedSet[p.id] then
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
	table.insert(data.Pets, { id = goldenId, name = petName, golden = true, variant = "Gold" })
	sanitizeFarm(data) -- las 5 fusionadas salen de la granja...
	autoPlace(data, goldenId) -- ...y entra la dorada si hay hueco
	push(player)
	return true, "¡" .. petName .. " Gold!"
end

-- ===================== EVOLUCIONAR Y ALIMENTAR =====================
local EvolveFunc = makeRemote("RemoteFunction", "EvolvePet")
local FeedFunc = makeRemote("RemoteFunction", "FeedPet")
local lastEvolve = {}

local function findOwned(data, petId)
	for i, p in ipairs(data.Pets) do
		if p.id == petId then
			return p, i
		end
	end
	return nil
end

-- Evoluciona a la fase siguiente (nivel suficiente + monedas). Conserva su id, así que sigue equipada o en la granja.
EvolveFunc.OnServerInvoke = function(player, petId)
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return { ok = false, msg = "Mascota no válida" }
	end
	if os.clock() - (lastEvolve[player] or 0) < 1 then
		return { ok = false, msg = "Espera un momento" }
	end
	local owned = findOwned(data, petId)
	if not owned then
		return { ok = false, msg = "Mascota no válida" }
	end
	local stage = Formulas.Stage(owned)
	if stage >= Config.Evolution.MaxStage then
		return { ok = false, msg = "Ya está en su fase final" }
	end
	if not Formulas.CanEvolve(owned) then
		return { ok = false, msg = string.format("Necesita nivel %d", Config.Evolution.EvolveAt[stage]) }
	end
	local cost = Formulas.EvolveCost(owned)
	if not cost or data.Coins < cost then
		return { ok = false, msg = "Te faltan monedas" }
	end
	lastEvolve[player] = os.clock()
	local before = { name = Formulas.DisplayName(owned), mult = Formulas.OwnedPetMult(owned), income = Formulas.PetIncome(owned) }
	data.Coins -= cost
	owned.stage = stage + 1
	owned.lvl, owned.xp = owned.lvl or 1, 0
	push(player)
	return { ok = true, id = owned.id, species = owned.name, variant = Formulas.OwnedVariant(owned).id, from = stage, to = owned.stage,
		name = Formulas.DisplayName(owned), before = before, mult = Formulas.OwnedPetMult(owned), income = Formulas.PetIncome(owned), cost = cost }
end

-- Alimenta una criatura con un duplicado de su especie (sin equipar, fuera de la granja, el más flojo). Da mucha XP.
FeedFunc.OnServerInvoke = function(player, petId)
	if tooFast(player, "alimentar", 0.3) then
		return { ok = false, msg = "Espera un momento" }
	end
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return { ok = false, msg = "Mascota no válida" }
	end
	local target = findOwned(data, petId)
	if not target then
		return { ok = false, msg = "Mascota no válida" }
	end
	if Formulas.Level(target) >= Formulas.LevelCap(Formulas.Stage(target)) then
		return { ok = false, msg = Formulas.CanEvolve(target) and "¡Ya puede evolucionar!" or "Ya está al nivel máximo" }
	end
	local busy = {}
	for _, id in ipairs(data.Equipped) do
		busy[id] = true
	end
	for _, id in ipairs(data.FarmPets) do
		busy[id] = true
	end
	local food, foodIdx, best
	for i, p in ipairs(data.Pets) do
		if p.id ~= target.id and p.name == target.name and not busy[p.id] then
			local sc = Formulas.Stage(p) * 1000 + Formulas.Level(p) + Formulas.OwnedVariant(p).stats * 100000
			if not best or sc < best then
				food, foodIdx, best = p, i, sc
			end
		end
	end
	if not food then
		return { ok = false, msg = "Necesitas un " .. target.name .. " repetido sin equipar y fuera de la granja" }
	end
	local beforeLvl = Formulas.Level(target)
	table.remove(data.Pets, foodIdx)
	Formulas.AddXP(target, Formulas.FeedXP(food))
	Misiones.Add(player, "Alimentar", 1)
	push(player)
	return { ok = true, lvl = target.lvl, ups = target.lvl - beforeLvl, canEvolve = Formulas.CanEvolve(target),
		food = Formulas.DisplayName(food) }
end

Players.PlayerRemoving:Connect(function(player)
	lastEvolve[player] = nil
end)

-- Mete o saca (toggle) una mascota de tu granja.
FarmPetFunc.OnServerInvoke = function(player, petId)
	if tooFast(player, "granja", 0.15) then
		return false, "Espera un momento"
	end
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
	Misiones.Add(player, "Granja", 1)
	push(player)
	return true, "¡A la granja!"
end

-- Mejora de aforo (preparada para el futuro: con Config.PetFarm.MaxLevel = 0 está desactivada).
local function upgradeFarm(player)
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
UpgradeFarmFunc.OnServerInvoke = upgradeFarm

-- F6: cartel de la parcela → "Mejorar granja". Solo el dueño de esa parcela; el resto recibe un aviso.
local lastFarmPrompt = {}
for _, plot in ipairs(mapModel:WaitForChild("Granjas"):GetChildren()) do
	for _, p in ipairs(plot:GetDescendants()) do
		if p:IsA("ProximityPrompt") and p:GetAttribute("MejorarGranja") then
			p.Triggered:Connect(function(player)
				if lastFarmPrompt[player] and os.clock() - lastFarmPrompt[player] < 0.8 then
					return
				end
				lastFarmPrompt[player] = os.clock()
				if player:GetAttribute("FarmPlot") ~= p:GetAttribute("MejorarGranja") then
					NotifyEvent:FireClient(player, "🐾 Esta no es tu granja")
					return
				end
				local data = DataManager.Get(player)
				local level = data and data.FarmLevel or 0
				local cost = Config.PetFarm.UpgradeCosts[level + 1]
				local ok, msg = upgradeFarm(player)
				if ok then
					NotifyEvent:FireClient(player, "⬆️ ¡Granja mejorada! " .. msg)
				elseif cost and level < Config.PetFarm.MaxLevel then
					NotifyEvent:FireClient(player, "⬆️ Mejora (" .. Formulas.Abbrev(cost) .. " 💰): " .. msg)
				else
					NotifyEvent:FireClient(player, "⬆️ Tu granja ya tiene el aforo máximo")
				end
			end)
		end
	end
end
Players.PlayerRemoving:Connect(function(player)
	lastFarmPrompt[player] = nil
end)

-- ===================== BIOMAS =====================
SetBiomeFunc.OnServerInvoke = function(player, biomeId)
	if tooFast(player, "bioma", 0.3) then
		return false
	end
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
	if tooFast(player, "auto", 0.3) then
		return false, "Espera un momento"
	end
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
				train(player, stat, true)
			end
			if autoThrow[player] and not launching[player] and not ((player:GetAttribute("AbriendoHuevoHasta") or 0) > workspace:GetServerTimeNow()) then -- Fase A: no lanza encima de una carrera en curso
				local result = doThrow(player)
				if result and result.ok then
					result.auto = true -- el cliente muestra la versión rápida, sin cinemática
					ThrowResultEvent:FireClient(player, result)
				end
			end
		end
	end
end)

-- ===================== PASILLO: montura + barra de potencia + vuelo =====================
-- 1) Pisas el borde → el servidor elige tu montura (tu mejor criatura) y avisa al cliente (MontarPasillo).
-- 2) El cliente hace la animación de montarte y saca la barra (PowerBar): PowerStart / PowerStop.
-- 3) Con el tiempo medido aquí se saca el nivel de potencia, que multiplica la distancia del lanzamiento.
-- 4) Vuelas montado hasta la zona que te toca (LanzamientoPasillo) y a los TiempoEnZona s vuelves al lobby.
-- (launching, [player] = "montando" | "volando", está declarado arriba, en ESTADO EN MEMORIA)
local bonusPending = {} -- [player] = { coins, max, until_, level, mountId } (un solo bonus por carrera)
local mountIdOf = {}    -- [player] = id de la criatura que montas en este lanzamiento
local MonturaXPEvent = makeRemote("RemoteEvent", "MonturaXP") -- XP que gana tu montura en la carrera

-- La criatura que montas gana XP en cada carrera: base + por estrella + sin choques + por potencia de la barra.
local function giveMountXP(player, data, b, stars, hits)
	if not b.mountId then
		return -- montura de prueba (pollito): no es tuya
	end
	local owned
	for _, p in ipairs(data.Pets) do
		if p.id == b.mountId then
			owned = p
			break
		end
	end
	if not owned then
		return
	end
	local X = Config.Evolution.XPMontura
	local gained = X.base + X.porEstrella * stars + ((hits <= 0) and X.sinChoques or 0) + X.porPotencia * (b.level or 1)
	local fromLvl = Formulas.Level(owned)
	local fromFrac = (owned.xp or 0) / Formulas.XPToNext(fromLvl)
	local cap = Formulas.LevelCap(Formulas.Stage(owned))
	local ups = Formulas.AddXP(owned, gained)
	local toLvl = Formulas.Level(owned)
	MonturaXPEvent:FireClient(player, {
		id = owned.id,
		name = Formulas.StageName(owned.name, Formulas.Stage(owned)),
		icon = (Formulas.FindPet(owned.name) or {}).icon,
		fromLvl = fromLvl,
		toLvl = toLvl,
		fromFrac = math.clamp(fromFrac, 0, 1),
		toFrac = toLvl >= cap and 1 or math.clamp((owned.xp or 0) / Formulas.XPToNext(toLvl), 0, 1),
		gained = gained,
		ups = ups,
		maxed = toLvl >= cap,
		canEvolve = Formulas.CanEvolve(owned),
		stars = stars,
		clean = hits <= 0,
	})
	if ups > 0 then
		PetLevelUpEvent:FireClient(player, { { id = owned.id, name = owned.name, lvl = toLvl, canEvolve = Formulas.CanEvolve(owned) } })
	end
end

-- Bonus de la carrera: +4% de las monedas del lanzamiento por estrella y +25% si no te has chocado.
-- Solo una vez por lanzamiento y con un máximo de estrellas que decide el servidor.
BonusCarreraEvent.OnServerEvent:Connect(function(player, stars, hits)
	local b = bonusPending[player]
	bonusPending[player] = nil
	if not b or os.clock() > b.until_ or typeof(stars) ~= "number" or typeof(hits) ~= "number" then
		return
	end
	local data = DataManager.Get(player)
	if not data then
		return
	end
	stars = math.clamp(math.floor(stars), 0, b.max)
	hits = math.max(0, math.floor(hits))
	-- 9A: el servidor sabe si te caíste (CaidaCarrera) y cuánto dura la carrera como mínimo
	if throwInfo[player] and throwInfo[player].crashed then
		hits = math.max(hits, 1)
	end
	if b.from_ and os.clock() < b.from_ then
		-- Fase A (S2): demasiado pronto para haber recorrido la carrera: sin estrellas ni "sin choques".
		-- (El tope de estrellas es el número real de estrellas del recorrido: como mucho se iguala una carrera perfecta.)
		stars = 0
		hits = math.max(hits, 1)
	end
	local okXP, errXP = pcall(giveMountXP, player, data, b, stars, hits)
	if not okXP then
		warn("[GameServer] XP montura: " .. tostring(errXP))
	end
	push(player)
	local k = 0.04 * stars + ((hits <= 0) and 0.25 or 0)
	local bonus = math.floor(b.coins * k)
	if bonus > 0 then
		data.Coins += bonus
		push(player)
		NotifyEvent:FireClient(player, string.format("⭐ Bonus de carrera: +%s monedas%s", Formulas.Abbrev(bonus),
			hits <= 0 and " (¡sin choques!)" or ""))
	end
end)
local powerStart = {}  -- [player] = os.clock() del PowerStart
local launchToken = {}
local lastPadMsg = {}

local function returnToLobby(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(Config.Pasillo.Retorno + Vector3.new(0, 3.5, 0),
			Config.Pasillo.Retorno + Vector3.new(0, 3.5, 30))
	end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
		hum.Sit = false
	end
end

local function endLaunch(player)
	launching[player] = nil
	powerStart[player] = nil
	launchToken[player] = nil
end

-- Montura: tu mejor criatura equipada; si no tienes equipadas, la mejor que tengas; si no, el pollito.
local function mountFor(data)
	local equipped = {}
	for _, id in ipairs(data.Equipped) do
		equipped[id] = true
	end
	local best, bestMult, bestEq = nil, -1, false
	for _, owned in ipairs(data.Pets) do
		local pet = Formulas.FindPet(owned.name)
		if pet then
			local m = Formulas.OwnedPetMult(owned)
			local eq = equipped[owned.id] == true
			if (eq and not bestEq) or (eq == bestEq and m > bestMult) then
				best, bestMult, bestEq = owned, m, eq
			end
		end
	end
	if not best then
		return table.clone(Config.MonturaInicial)
	end
	local pet = Formulas.FindPet(best.name)
	return { id = best.id, name = best.name, icon = pet.icon, rarity = pet.rarity, variant = Formulas.OwnedVariant(best).id, stage = Formulas.Stage(best),
		lvl = Formulas.Level(best) }
end

local function abriendoHuevo(player)
	return (player:GetAttribute("AbriendoHuevoHasta") or 0) > workspace:GetServerTimeNow()
end
local function startMount(player)
	if launching[player] then
		return
	end
	-- 🥚 No se puede salir a la carrera mientras se abre un huevo
	if abriendoHuevo(player) then
		if os.clock() - (lastPadMsg[player] or 0) > 1.5 then
			lastPadMsg[player] = os.clock()
			NotifyEvent:FireClient(player, "🥚 Espera a que termine de abrirse el huevo")
		end
		return
	end
	local data = DataManager.Get(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (data and hum and hum.Health > 0) then
		return
	end
	local cd = Formulas.ThrowCooldown(data.Agilidad)
	if lastThrow[player] and os.clock() - lastThrow[player] < cd then
		if os.clock() - (lastPadMsg[player] or 0) > 1.5 then
			lastPadMsg[player] = os.clock()
			NotifyEvent:FireClient(player, "⏳ Aún no puedes lanzarte, espera un momento")
		end
		return
	end
	launching[player] = "montando"
	local token = {}
	launchToken[player] = token
	stopActivity(player, false)
	local mount = mountFor(data)
	mountIdOf[player] = mount.id
	MontarEvent:FireClient(player, { mount = mount, period = Config.Power.Period })
	-- Por si el cliente no responde: te devolvemos al lobby
	task.delay(Config.Power.Timeout + 10, function()
		if launchToken[player] == token and launching[player] == "montando" then
			returnToLobby(player)
			endLaunch(player)
		end
	end)
end

PowerStartFunc.OnServerInvoke = function(player)
	if launching[player] ~= "montando" then
		return nil
	end
	powerStart[player] = os.clock()
	return { period = Config.Power.Period }
end

-- "montando": no cargaste a tiempo. "volando": el cliente ha terminado la carrera y el revelado y vuelve al lobby.
CancelarEvent.OnServerEvent:Connect(function(player)
	if launching[player] == "montando" or launching[player] == "volando" then
		returnToLobby(player)
		endLaunch(player)
	end
end)

-- 🛡️ CAÍDA: te quedaste sin golpes (Dureza) antes de llegar. La criatura pasa a ser de la zona donde caíste.
local CaidaFunc = makeRemote("RemoteFunction", "CaidaCarrera")
CaidaFunc.OnServerInvoke = function(player, zi, frac)
	local info = throwInfo[player]
	local b = bonusPending[player]
	if not (info and b) or info.crashed or typeof(zi) ~= "number" or typeof(frac) ~= "number" then
		return nil
	end
	info.crashed = true
	zi = math.floor(zi)
	if zi < 1 or zi >= info.zoneIndex then
		return nil -- caíste ya en la zona que te tocaba: nada cambia
	end
	local data = DataManager.Get(player)
	if not data then
		return nil
	end
	local biome = Config.Biomes[zi]
	local metros = math.max(1, info.height * math.clamp(frac, 0, 1))
	metros = math.max(biome.unlock, math.min(metros, (Config.Biomes[zi + 1] and Config.Biomes[zi + 1].unlock or metros) - 1))
	data.BestHeight = math.max(info.prevBest or 0, metros)
	data.Biome = biome.id
	local luck = Formulas.Luck(info.score, biome.reqAltura) * info.luckMult
	-- Fase A (S1): caerse ya no vuelve a tirar la criatura (se podía usar para repetir tiradas a propósito).
	-- Se conserva la rareza que salió en el lanzamiento con una criatura de esa rareza de la zona donde caíste;
	-- si esa zona no tiene, la mejor rareza inferior que tenga.
	local wantTier = (Config.Rarities[info.rarity or ""] or {}).tier or 0
	local pool, bestTier = {}, -1
	for _, p in ipairs(biome.pets) do
		local t = (Config.Rarities[p.rarity] or {}).tier or 0
		if t <= wantTier then
			if t > bestTier then
				pool, bestTier = { p }, t
			elseif t == bestTier then
				table.insert(pool, p)
			end
		end
	end
	local pet = #pool > 0 and pool[rng:NextInteger(1, #pool)] or biome.pets[1]
	local chance = 0
	for i, p in ipairs(biome.pets) do
		if p == pet then
			chance = Formulas.PetChances(biome, luck)[i]
		end
	end
	local owned
	for _, o in ipairs(data.Pets) do
		if o.id == info.ownedId then
			owned = o
		end
	end
	local out = { pet = { name = pet.name, rarity = pet.rarity, mult = pet.mult, icon = pet.icon }, biome = biome.id, zoneIndex = zi,
		chance = chance, height = metros, luck = luck, landingStuds = Formulas.LandingStuds(metros) }
	if owned then
		owned.name = pet.name
		out.income = Formulas.PetIncome(owned)
	end
	push(player)
	return out
end

PowerStopEvent.OnServerEvent:Connect(function(player)
	local t0 = powerStart[player]
	if launching[player] ~= "montando" or not t0 then
		return
	end
	powerStart[player] = nil
	local e = os.clock() - t0
	if e > Config.Power.Timeout + 0.5 then
		returnToLobby(player)
		endLaunch(player)
		return
	end
	local level = Formulas.PowerLevelAt(Formulas.PowerPosition(e, Config.Power.Period))
	local lv = Config.Power.Levels[level]
	launching[player] = "volando"
	local result = doThrow(player, true, lv.mult)
	if not (result and result.ok) then
		LanzadoEvent:FireClient(player, { ok = false })
		returnToLobby(player)
		endLaunch(player)
		return
	end
	local P = Config.Pasillo
	local data = DataManager.Get(player)
	-- Carrera montada: tú controlas la criatura esquivando obstáculos (PasilloCliente / CarreraMontura)
	-- ⚡ Agilidad = velocidad de la montura (tardas menos en recorrer lo mismo); 🛡️ Dureza = golpes que aguantas
	local speed = Formulas.RideSpeed(data and data.Agilidad or 0)
	local flight = math.max(2.5, math.clamp(4 + result.landingStuds / 110, 5, 14) / speed)
	result.speed = speed
	result.maxHits = Formulas.MaxHits(data and data.Dureza or 0)
	local maxStars = math.floor(result.landingStuds / 35) + 2
	result.maxStars = maxStars
	-- VFX 2.0 Fase 7: cuenta atrás 3-2-1-GO antes de salir (solo visual). Se suma a la ventana del bonus para no recortar la carrera.
	local PRE = 0
	pcall(function()
		PRE = require(game:GetService("ReplicatedStorage").Modules.VFXConfig).PreCarrera.cuentaTotal or 0
	end)
	result.inicio = workspace:GetServerTimeNow() + PRE -- hora del servidor del GO
	bonusPending[player] = { coins = result.coins, max = maxStars, until_ = os.clock() + PRE + flight * 1.6 + 8, from_ = os.clock() + PRE + flight * 0.6, level = level, mountId = mountIdOf[player] }
	result.landing = Vector3.new(P.CentroX, 0, P.InicioZ - result.landingStuds)
	result.flightTime = flight
	result.stay = P.TiempoEnZona
	result.powerLevel = level
	result.powerName = lv.name
	result.powerMult = lv.mult
	LanzadoEvent:FireClient(player, result)
	Misiones.Add(player, "Carreras", 1)
	-- Fase B: marcador del estadio (última carrera y récord del servidor)
	local okM, errM = pcall(function()
		local b = Formulas.GetBiome(result.biome) or {}
		Pasillo.Marcador({ nombre = player.DisplayName, criatura = result.pet.name, icono = result.pet.icon,
			metros = result.height, zona = (b.icon or "") .. " " .. (b.nombre or result.biome) })
	end)
	if not okM then
		warn("[GameServer] marcador: " .. tostring(errM))
	end
	local token = launchToken[player]
	task.delay(PRE + flight * 1.5 + P.TiempoEnZona + 34, function() -- red de seguridad: normalmente avisa el cliente
		if launchToken[player] == token then
			if player.Parent then
				returnToLobby(player)
			end
			endLaunch(player)
		end
	end)
end)

launchPad.Touched:Connect(function(hit)
	local char = hit.Parent
	local player = char and Players:GetPlayerFromCharacter(char)
	if player then
		startMount(player)
	end
end)

-- F4: botón ▶ JUGAR. El cliente solo pide empezar; el servidor valida (límite de ritmo, ya en carrera, enfriamiento, vivo)
-- y lleva al jugador a la zona de despegue antes de montar. Devuelve (ok, motivo).
local JugarFunc = makeRemote("RemoteFunction", "JugarCarrera")
local lastJugar = {}
JugarFunc.OnServerInvoke = function(player)
	local now = os.clock()
	if lastJugar[player] and now - lastJugar[player] < 1 then
		return false, "Espera un momento"
	end
	lastJugar[player] = now
	if launching[player] then
		return false, "Ya estás en una carrera"
	end
	if (player:GetAttribute("AbriendoHuevoHasta") or 0) > workspace:GetServerTimeNow() then
		return false, "🥚 Espera a que termine de abrirse el huevo"
	end
	local data = DataManager.Get(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (data and hum and root and hum.Health > 0) then
		return false, "No estás listo"
	end
	local cd = Formulas.ThrowCooldown(data.Agilidad)
	if lastThrow[player] and now - lastThrow[player] < cd then
		return false, string.format("Recargando… %.0fs", math.max(1, cd - (now - lastThrow[player])))
	end
	local P = Config.Pasillo
	local start = Vector3.new(P.CentroX, 3.5, P.InicioZ + 16)
	char:PivotTo(CFrame.lookAt(start, start + Vector3.new(0, 0, -10)))
	startMount(player)
	if launching[player] == "montando" then
		return true
	end
	return false, "No se pudo empezar"
end
Players.PlayerRemoving:Connect(function(player)
	lastJugar[player] = nil
end)

Players.PlayerRemoving:Connect(function(player)
	endLaunch(player)
	throwInfo[player] = nil
	lastPadMsg[player] = nil
	lastAutoTrain[player] = nil
	bonusPending[player] = nil
	mountIdOf[player] = nil
end)

-- ===================== VENDER CRIATURAS =====================
-- Vende una criatura que no esté equipada. Si estaba en la granja, sale de ella.
SellPetFunc.OnServerInvoke = function(player, petId)
	if tooFast(player, "vender", 0.15) then
		return false, "Espera un momento"
	end
	local data = DataManager.Get(player)
	if not data or typeof(petId) ~= "string" then
		return false, "Criatura no válida"
	end
	for _, id in ipairs(data.Equipped) do
		if id == petId then
			return false, "Desequípala antes de venderla"
		end
	end
	for i, p in ipairs(data.Pets) do
		if p.id == petId then
			local value = Formulas.SellValue(p)
			table.remove(data.Pets, i)
			data.Coins += value
			sanitizeFarm(data)
			Misiones.Add(player, "Vender", 1)
			push(player)
			return true, "💰 Vendida por " .. Formulas.Abbrev(value) .. " monedas"
		end
	end
	return false, "Criatura no válida"
end

-- Dinero de las criaturas de la granja (cada Config.Income.Intervalo segundos)
task.spawn(function()
	while true do
		task.wait(Config.Income.Intervalo)
		for _, player in ipairs(Players:GetPlayers()) do
			local data = DataManager.Get(player)
			if data then
				local income = farmIncome(data) * Progresion.CoinMult(player) * Config.Income.Intervalo
				if income > 0 then
					data.Coins += income
					-- Fase A (E1): sin la lista de criaturas (el cliente conserva la suya, como en push). Antes viajaban
					-- las 100 criaturas cada segundo a cada jugador.
					local snap = snapshot(player)
					if snap then
						snap.Pets = nil
						snap.EquippedXP = equippedXP(data)
						DataUpdated:FireClient(player, snap)
					end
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
boardPart.Parent = workspace:FindFirstChild("Map") or workspace -- apartado 24: ordenado dentro del mapa

local surface = Instance.new("SurfaceGui")
surface.Face = Enum.NormalId.Front -- mira hacia Config.Leaderboard.LookAt
surface.CanvasSize = Vector2.new(400, 520)
surface.LightInfluence = 0 -- fase N: se lee igual de noche
surface.Parent = boardPart

-- Fase N: tablero con filas (foto, puesto, nombre, metros) en dos bloques: récord mundial (OrderedDataStore, solo
-- funciona con el juego publicado) y los jugadores de este servidor (en directo, nunca sale vacío).
local function lbMake(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local LB_FONT = Enum.Font.FredokaOne
local MEDALLAS = { "🥇", "🥈", "🥉" }
lbMake("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(46, 40, 80), Color3.fromRGB(20, 18, 34)) },
	lbMake("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, surface))
local function lbSection(y, title, color)
	local head = lbMake("TextLabel", { Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, y), BackgroundColor3 = color,
		Font = LB_FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = title, TextStrokeTransparency = 0 }, surface)
	lbMake("UICorner", { CornerRadius = UDim.new(0, 10) }, head)
	lbMake("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, head)
	local rows = {}
	for i = 1, 5 do
		local r = lbMake("Frame", { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, y + 38 + (i - 1) * 39),
			BackgroundColor3 = i % 2 == 1 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(200, 200, 230), BackgroundTransparency = 0.88,
			Visible = false }, surface)
		lbMake("UICorner", { CornerRadius = UDim.new(0, 8) }, r)
		local pos = lbMake("TextLabel", { Size = UDim2.fromOffset(40, 34), Position = UDim2.fromOffset(2, 2), BackgroundTransparency = 1,
			Font = LB_FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = MEDALLAS[i] or tostring(i) }, r)
		local img = lbMake("ImageLabel", { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(44, 3), BackgroundColor3 = Color3.fromRGB(60, 55, 95) }, r)
		lbMake("UICorner", { CornerRadius = UDim.new(1, 0) }, img)
		local name = lbMake("TextLabel", { Size = UDim2.new(1, -200, 0, 28), Position = UDim2.fromOffset(84, 5), BackgroundTransparency = 1,
			Font = LB_FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, Text = "" }, r)
		local val = lbMake("TextLabel", { Size = UDim2.fromOffset(110, 28), Position = UDim2.new(1, -116, 0, 5), BackgroundTransparency = 1,
			Font = LB_FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 210, 70), TextXAlignment = Enum.TextXAlignment.Right, Text = "" }, r)
		rows[i] = { frame = r, img = img, name = name, val = val, pos = pos }
	end
	local empty = lbMake("TextLabel", { Size = UDim2.new(1, -40, 0, 60), Position = UDim2.fromOffset(20, y + 60), BackgroundTransparency = 1,
		Font = LB_FONT, TextScaled = true, TextColor3 = Color3.fromRGB(190, 185, 220), Text = "Cargando..." }, surface)
	return function(list, emptyText)
		for i, row in ipairs(rows) do
			local e = list[i]
			row.frame.Visible = e ~= nil
			if e then
				row.name.Text = e.name
				row.val.Text = Formulas.Abbrev(e.value) .. " m"
				row.img.Image = "rbxthumb://type=AvatarHeadShot&id=" .. e.userId .. "&w=48&h=48"
			end
		end
		empty.Visible = #list == 0
		empty.Text = emptyText or ""
	end
end
local title = lbMake("TextLabel", { Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1,
	Font = LB_FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 210, 70), Text = "🏆 TOP DISTANCIA", TextStrokeTransparency = 0 }, surface)
local pintaMundo = lbSection(54, "🌍 Récord mundial", Color3.fromRGB(200, 120, 30))
local pintaServidor = lbSection(290, "👥 En este servidor", Color3.fromRGB(60, 130, 220))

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
			return DataManager.LeaderboardStore:GetSortedAsync(false, math.min(Config.Leaderboard.Top, 5))
		end)
		if ok then
			local list = {}
			for _, entry in ipairs(pages:GetCurrentPage()) do
				local userId = tonumber(string.sub(entry.key, 3)) -- clave "u_123"
				if userId then
					table.insert(list, { userId = userId, name = nameFor(userId), value = entry.value })
				end
			end
			pintaMundo(list, "Aún nadie: ¡sé el primero!")
		else
			pintaMundo({}, "Se activa con el juego publicado")
		end
		task.wait(Config.Leaderboard.Refresh)
	end
end)
-- Este servidor: cada 5 s, con el mejor recorrido guardado de cada jugador conectado
task.spawn(function()
	while true do
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local d = DataManager.Get(p)
			if d then
				table.insert(list, { userId = p.UserId, name = p.DisplayName, value = d.BestHeight or 0 })
			end
		end
		table.sort(list, function(a, b)
			return a.value > b.value
		end)
		pintaServidor(list, "Esperando jugadores...")
		task.wait(5)
	end
end)
