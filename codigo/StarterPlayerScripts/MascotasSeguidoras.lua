-- LocalScript: StarterPlayer/StarterPlayerScripts/MascotasSeguidoras
-- Las mascotas equipadas de TODOS los jugadores te siguen por el mapa. Se crean solo en tu pantalla (cliente),
-- así no gastan red: el servidor solo publica el atributo "MascotasEquipadas" en cada jugador ("Zorro|1;Unicornio|3").
-- Tamaño: al seguirte se encogen (FOLLOW_SCALE) y ninguna pasa de MAX_HEIGHT studs; la fase se nota igual.
-- Rendimiento: las mascotas lejanas (> DIST_ANIM) no se animan y las muy lejanas (> DIST_HIDE) se esconden.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local M3D = ReplicatedStorage:WaitForChild("Mascotas3D")
local PetAnimator = require(M3D:WaitForChild("PetAnimator"))
local PetVisuals = require(M3D:WaitForChild("PetVisuals"))
local Modelos = require(M3D:WaitForChild("Modelos"))

local DIST_ANIM = 120
local DIST_HIDE = 250
local BEHIND = 4.2 -- studs detrás del jugador
local SPREAD = 3.2 -- separación entre mascotas
local FOLLOW_SCALE = 0.5 -- tamaño al seguirte respecto al modelo de la colección
local MAX_HEIGHT = { 3, 3.6, 4.3 } -- altura máxima (studs) según la fase: crecen al evolucionar, pero sin tapar nada

local folder = Instance.new("Folder")
folder.Name = "MascotasLocales"
folder.Parent = workspace

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local owners = {} -- [player] = { pets = { {model, root, rig, pos, rainbow} }, key = "" }

local function rarityColor(name)
	local pet = Formulas.FindPet(name)
	local r = pet and Config.Rarities[pet.rarity]
	return r and r.color or nil, pet and pet.rarity
end

local function spawnPet(name, stage)
	local template = Modelos.Get(name, stage)
	if not template then return nil end
	local m = template:Clone()
	-- Más pequeñas al seguirte, con un tope de altura por fase
	local base = m:GetScale()
	local _, size = m:GetBoundingBox()
	local f = FOLLOW_SCALE
	local maxH = MAX_HEIGHT[stage] or MAX_HEIGHT[1]
	if size.Y * f > maxH then
		f = maxH / size.Y
	end
	m:ScaleTo(base * f)
	local entry = { model = m, root = m.PrimaryPart }
	local color, rarity = rarityColor(name)
	PetVisuals.AddRarityFX(m, rarity or m:GetAttribute("Rareza"), color)
	if stage >= 3 then
		-- Fase final: chispas doradas extra para que se vea de lejos
		PetVisuals.AddParticles(m, ColorSequence.new(Color3.fromRGB(255, 230, 120)), 4)
	end
	entry.rig = PetAnimator.Setup(m)
	entry.hover = PetAnimator.HoverHeight(entry.rig)
	m.Parent = folder
	PetAnimator.Celebrate(entry.rig)
	return entry
end

local function clear(owner)
	for _, e in ipairs(owner.pets) do e.model:Destroy() end
	owner.pets = {}
end

local function refresh(player)
	local owner = owners[player]
	if not owner then return end
	local key = player:GetAttribute("MascotasEquipadas") or ""
	if key == owner.key then return end
	owner.key = key
	clear(owner)
	for item in string.gmatch(key, "[^;]+") do
		local name, flag = string.match(item, "^(.-)|(%w)$")
		local stage = tonumber(flag) or (flag == "G" and 2) or 1 -- "|G" = formato viejo (Dorada)
		local e = spawnPet(name or item, stage)
		if e then table.insert(owner.pets, e) end
	end
end

local function addPlayer(player)
	owners[player] = { pets = {}, key = nil }
	player:GetAttributeChangedSignal("MascotasEquipadas"):Connect(function() refresh(player) end)
	refresh(player)
end

Players.PlayerAdded:Connect(addPlayer)
for _, p in ipairs(Players:GetPlayers()) do addPlayer(p) end
Players.PlayerRemoving:Connect(function(p)
	local o = owners[p]
	if o then clear(o) end
	owners[p] = nil
end)

local clock = 0
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local camPos = workspace.CurrentCamera.CFrame.Position
	local exclude = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(exclude, p.Character) end
	end
	rayParams.FilterDescendantsInstances = exclude

	for player, owner in pairs(owners) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local n = #owner.pets
		for i, e in ipairs(owner.pets) do
			if not hrp then
				e.model.Parent = nil
				continue
			end
			local dist = (hrp.Position - camPos).Magnitude
			if dist > DIST_HIDE then
				e.model.Parent = nil
				continue
			elseif e.model.Parent == nil then
				e.model.Parent = folder
				e.pos = nil
			end
			-- Sitio en un abanico detrás del jugador
			local side = (i - (n + 1) / 2) * SPREAD
			local back = BEHIND + math.abs(side) * 0.35
			local goal = (hrp.CFrame * CFrame.new(side, 0, back)).Position
			local hit = workspace:Raycast(goal + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), rayParams)
			local groundY = hit and hit.Position.Y or (hrp.Position.Y - 3)
			goal = Vector3.new(goal.X, groundY + e.hover, goal.Z)
			local prev = e.pos or goal
			local newPos = prev:Lerp(goal, 1 - math.exp(-9 * dt))
			local vel = (newPos - prev) / math.max(dt, 1e-3)
			local flat = Vector3.new(vel.X, 0, vel.Z)
			local speed01 = math.clamp(flat.Magnitude / 14, 0, 1)
			-- Mira hacia donde camina; parada, mira hacia donde mira el jugador
			local look = flat.Magnitude > 0.8 and flat.Unit or hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
			e.facing = (e.facing or look):Lerp(look.Unit, 1 - math.exp(-8 * dt))
			e.pos = newPos
			e.root.CFrame = CFrame.lookAt(newPos, newPos + e.facing)
			if dist <= DIST_ANIM then
				PetAnimator.Step(e.rig, dt, speed01)
				if e.rainbow then PetVisuals.StepRainbow(e.rainbow, clock) end
			end
		end
	end
end)
