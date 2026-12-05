-- LocalScript: StarterPlayer/StarterPlayerScripts/MascotasGranja
-- Dibuja las mascotas que viven en cada parcela de las granjas (workspace.Map.Granjas.ParcelaN) y las hace pasear.
-- El servidor (PetFarms) solo publica en cada parcela el atributo "Mascotas" ("Zorro|1;Unicornio|3", |n = fase);
-- los modelos 3D se crean aquí, en cada pantalla, igual que las mascotas que te siguen (MascotasSeguidoras).
-- Rendimiento: las parcelas lejanas (> DIST_HIDE) se esconden y las que están a más de DIST_ANIM no se animan.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local M3D = ReplicatedStorage:WaitForChild("Mascotas3D")
local PetAnimator = require(M3D:WaitForChild("PetAnimator"))
local PetVisuals = require(M3D:WaitForChild("PetVisuals"))
local Modelos = require(M3D:WaitForChild("Modelos"))

local DIST_ANIM = 140
local DIST_HIDE = 260
local FARM_SCALE = 0.7 -- tamaño en la granja respecto al modelo de la colección
local MAX_HEIGHT = { 3.6, 4.3, 5 } -- altura máxima (studs) según la fase
local WALK_SPEED = 5 -- studs por segundo al pasear

local folder = Instance.new("Folder")
folder.Name = "MascotasGranjas"
folder.Parent = workspace

local rng = Random.new()
local plots = {} -- [plot Model] = { key = "", pets = { {model, root, rig, hover, pos, target, wait, facing} }, area = Part }

local function rarityOf(name)
	local pet = Formulas.FindPet(name)
	local r = pet and Config.Rarities[pet.rarity]
	return r and r.color or nil, pet and pet.rarity
end

local function randomPoint(area)
	local s = area.Size
	local p = (area.CFrame * CFrame.new(rng:NextNumber(-s.X / 2, s.X / 2), 0, rng:NextNumber(-s.Z / 2, s.Z / 2))).Position
	return Vector3.new(p.X, 0, p.Z)
end

local function spawnPet(name, stage, area)
	local template = Modelos.Get(name, stage)
	if not template then
		return nil
	end
	local m = template:Clone()
	local base = m:GetScale()
	local _, size = m:GetBoundingBox()
	local f = FARM_SCALE
	local maxH = MAX_HEIGHT[stage] or MAX_HEIGHT[1]
	if size.Y * f > maxH then
		f = maxH / size.Y
	end
	m:ScaleTo(base * f)
	local color, rarity = rarityOf(name)
	PetVisuals.AddRarityFX(m, rarity or m:GetAttribute("Rareza"), color)
	local e = { model = m, root = m.PrimaryPart }
	if not e.root then
		m:Destroy()
		return nil
	end
	e.rig = PetAnimator.Setup(m)
	e.hover = PetAnimator.HoverHeight(e.rig)
	e.pos = randomPoint(area)
	e.wait = rng:NextNumber(0, 3)
	e.facing = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	if e.facing.Magnitude < 0.1 then
		e.facing = Vector3.new(0, 0, 1)
	end
	e.facing = e.facing.Unit
	m.Parent = folder
	return e
end

local function clear(entry)
	for _, e in ipairs(entry.pets) do
		e.model:Destroy()
	end
	entry.pets = {}
end

local function refresh(plot)
	local entry = plots[plot]
	if not entry then
		return
	end
	local key = plot:GetAttribute("Mascotas") or ""
	if key == entry.key then
		return
	end
	entry.key = key
	clear(entry)
	for item in string.gmatch(key, "[^;]+") do
		local name, flag = string.match(item, "^(.-)|(%d)$")
		local e = spawnPet(name or item, tonumber(flag) or 1, entry.area)
		if e then
			table.insert(entry.pets, e)
		end
	end
end

local function addPlot(plot)
	if plots[plot] or not plot:GetAttribute("Plot") then
		return
	end
	local area = plot:WaitForChild("ZonaMascotas", 10)
	if not area then
		return
	end
	plots[plot] = { key = nil, pets = {}, area = area }
	plot:GetAttributeChangedSignal("Mascotas"):Connect(function()
		refresh(plot)
	end)
	refresh(plot)
end

task.spawn(function()
	local map = workspace:WaitForChild("Map", 60)
	local granjas = map and map:WaitForChild("Granjas", 30)
	if not granjas then
		return
	end
	for _, plot in ipairs(granjas:GetChildren()) do
		task.spawn(addPlot, plot)
	end
	granjas.ChildAdded:Connect(addPlot)
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = { folder }

RunService.RenderStepped:Connect(function(dt)
	local camPos = workspace.CurrentCamera.CFrame.Position
	for plot, entry in pairs(plots) do
		if not plot.Parent then
			clear(entry)
			plots[plot] = nil
			continue
		end
		local dist = (entry.area.Position - camPos).Magnitude
		local hidden = dist > DIST_HIDE
		for _, e in ipairs(entry.pets) do
			if hidden then
				e.model.Parent = nil
				continue
			elseif e.model.Parent == nil then
				e.model.Parent = folder
			end
			-- Pasear: ir a un punto al azar de la parcela, esperar un poco y repetir
			local speed01 = 0
			if e.target then
				local d = e.target - e.pos
				local step = WALK_SPEED * dt
				if d.Magnitude <= step then
					e.pos = e.target
					e.target = nil
					e.wait = rng:NextNumber(1.5, 5)
				else
					e.pos += d.Unit * step
					e.facing = e.facing:Lerp(d.Unit, 1 - math.exp(-6 * dt))
					if e.facing.Magnitude < 0.01 then
						e.facing = d.Unit
					end
					speed01 = 0.45
				end
			else
				e.wait -= dt
				if e.wait <= 0 then
					e.target = randomPoint(entry.area)
				end
			end
			if e.groundY == nil or speed01 > 0 then
				local hit = workspace:Raycast(e.pos + Vector3.new(0, 8, 0), Vector3.new(0, -20, 0), rayParams)
				e.groundY = hit and hit.Position.Y or entry.area.Position.Y
			end
			local p = Vector3.new(e.pos.X, e.groundY + e.hover, e.pos.Z)
			local look = Vector3.new(e.facing.X, 0, e.facing.Z)
			if look.Magnitude < 0.01 then
				look = Vector3.new(0, 0, 1)
			end
			e.root.CFrame = CFrame.lookAt(p, p + look.Unit)
			if dist <= DIST_ANIM then
				PetAnimator.Step(e.rig, dt, speed01)
			end
		end
	end
end)
