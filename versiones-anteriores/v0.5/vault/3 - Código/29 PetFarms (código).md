---
tags: [juego-lanzamiento, código]
tipo: ModuleScript
ubicacion: ServerScriptService
---
# 29 PetFarms (código)
↑ [[00 Índice]] · [[20 Arquitectura del código]] · Sistema: [[47 Granjas de mascotas]] · Mapa: [[50 La granja (mapa)]]

| | |
|---|---|
| **Tipo** | `ModuleScript` |
| **Dónde va** | `ServerScriptService` |
| **Nombre exacto** | `PetFarms` |

Reparte una parcela a cada jugador al entrar (`Assign`), la libera al salir (`Release`) y dibuja en ella las mascotas de `data.FarmPets` paseando por la hierba (`Refresh`). También da la entrada de tu parcela para la piedra de viaje "🐾 Mi granja" (`Entrance`) y calcula el aforo (`Capacity`). Quién entra y sale de la granja lo decide `GameServer` ([[24 GameServer (código)]]).

```lua
-- ModuleScript: ServerScriptService/PetFarms
-- Granjas de mascotas: reparte una parcela a cada jugador al entrar y muestra en ella las mascotas que
-- ha puesto en su granja (data.FarmPets), paseando por la hierba. El aforo sale de Config.PetFarm:
--   aforo = BaseCapacity + FarmLevel * CapacityPerLevel   (FarmLevel empieza en 0 → 10 mascotas)
-- GameServer es quien cambia data.FarmPets; este módulo solo asigna parcelas y dibuja.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))

local PetFarms = {}

local plots = {}      -- [i] = Model ParcelaI
local owners = {}     -- [i] = player
local plotOf = {}     -- [player] = i
local shown = {}      -- [player] = clave de lo que se está mostrando (para no redibujar si no cambia)
local walkers = {}    -- [Model mascota] = { area = Part, nextMove = número }

local rng = Random.new()

function PetFarms.Capacity(data)
	return Config.PetFarm.BaseCapacity + (data.FarmLevel or 0) * Config.PetFarm.CapacityPerLevel
end

local function setSignText(board, text)
	if not board then
		return
	end
	for _, d in ipairs(board:GetDescendants()) do
		if d:IsA("TextLabel") then
			d.Text = text
		end
	end
end

local function clearPets(plot)
	local folder = plot:FindFirstChild("Mascotas")
	if not folder then
		return
	end
	for _, m in ipairs(folder:GetChildren()) do
		walkers[m] = nil
		m:Destroy()
	end
end

function PetFarms.Init(map)
	local granjas = map:WaitForChild("Granjas")
	for _, plot in ipairs(granjas:GetChildren()) do
		local i = plot:GetAttribute("Plot")
		if i then
			plots[i] = plot
		end
	end
end

-- Da al jugador la primera parcela libre. Devuelve el número o nil si están todas ocupadas.
function PetFarms.Assign(player)
	if plotOf[player] then
		return plotOf[player]
	end
	for i = 1, #plots do
		if not owners[i] then
			owners[i] = player
			plotOf[player] = i
			player:SetAttribute("FarmPlot", i)
			setSignText(plots[i]:FindFirstChild("CartelDueño"), "🐾 Granja de " .. player.DisplayName)
			return i
		end
	end
	return nil
end

function PetFarms.Release(player)
	local i = plotOf[player]
	plotOf[player] = nil
	shown[player] = nil
	if not i then
		return
	end
	owners[i] = nil
	local plot = plots[i]
	clearPets(plot)
	setSignText(plot:FindFirstChild("CartelDueño"), "🐾 Parcela libre")
	setSignText(plot:FindFirstChild("CartelAforo"), "🐾 0/" .. Config.PetFarm.BaseCapacity)
end

-- CFrame de la entrada de la parcela del jugador (para teletransportarle), o nil.
function PetFarms.Entrance(player)
	local i = plotOf[player]
	local entrance = i and plots[i]:FindFirstChild("Entrada")
	return entrance and entrance.CFrame or nil
end

local function randomPoint(area)
	local s = area.Size
	return (area.CFrame * CFrame.new(rng:NextNumber(-s.X / 2, s.X / 2), 0, rng:NextNumber(-s.Z / 2, s.Z / 2))).Position
end

-- Mascota de la granja: bola del color de su rareza + su icono flotando encima + su nombre.
local function makePet(owned, area, parent)
	local pet = Formulas.FindPet(owned.name)
	if not pet then
		return
	end
	local rarity = Config.Rarities[pet.rarity]
	local color = owned.golden and Color3.fromRGB(255, 210, 60) or rarity.color
	local model = Instance.new("Model")
	model.Name = owned.name
	local pos = randomPoint(area)
	local body = Instance.new("Part")
	body.Name = "Cuerpo"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(2.4, 2.4, 2.4)
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.Material = owned.golden and Enum.Material.Neon or Enum.Material.SmoothPlastic
	body.Color = color
	body.CFrame = CFrame.new(Vector3.new(pos.X, 1.5, pos.Z))
	body.Parent = model
	model.PrimaryPart = body

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(3.4, 3.4)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 120
	bb.LightInfluence = 0
	bb.Parent = body
	if string.sub(pet.icon, 1, 13) == "rbxassetid://" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = pet.icon
		img.Parent = bb
	else
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Text = pet.icon
		l.TextScaled = true
		l.Parent = bb
	end
	local nameBB = Instance.new("BillboardGui")
	nameBB.Size = UDim2.fromScale(6, 1)
	nameBB.StudsOffset = Vector3.new(0, 4.6, 0)
	nameBB.MaxDistance = 60
	nameBB.LightInfluence = 0
	nameBB.Parent = body
	local n = Instance.new("TextLabel")
	n.Size = UDim2.fromScale(1, 1)
	n.BackgroundTransparency = 1
	n.Text = (owned.golden and "★ " or "") .. owned.name
	n.TextScaled = true
	n.Font = Enum.Font.FredokaOne
	n.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.4)
	n.TextStrokeTransparency = 0
	n.Parent = nameBB
	if owned.golden then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = Color3.fromRGB(255, 220, 90)
		sp.Parent = body
	end
	model.Parent = parent
	walkers[model] = { area = area, nextMove = os.clock() + rng:NextNumber(0, 3) }
end

-- Dibuja en la parcela del jugador las mascotas de data.FarmPets (solo si ha cambiado algo).
function PetFarms.Refresh(player, data)
	local i = plotOf[player]
	if not i then
		return
	end
	local cap = PetFarms.Capacity(data)
	local key = table.concat(data.FarmPets, ",") .. "|" .. cap
	if shown[player] == key then
		return
	end
	shown[player] = key
	local plot = plots[i]
	clearPets(plot)
	setSignText(plot:FindFirstChild("CartelAforo"), string.format("🐾 %d/%d", #data.FarmPets, cap))
	local byId = {}
	for _, owned in ipairs(data.Pets) do
		byId[owned.id] = owned
	end
	local area = plot:FindFirstChild("ZonaMascotas")
	local folder = plot:FindFirstChild("Mascotas")
	for _, id in ipairs(data.FarmPets) do
		if byId[id] then
			makePet(byId[id], area, folder)
		end
	end
end

-- Paseo: cada mascota va a un punto al azar de su zona, espera un poco y repite.
task.spawn(function()
	while true do
		task.wait(0.25)
		local now = os.clock()
		for model, w in pairs(walkers) do
			local body = model.PrimaryPart
			if not (body and model.Parent) then
				walkers[model] = nil
			elseif now >= w.nextMove then
				local target = randomPoint(w.area)
				local from = body.Position
				local to = Vector3.new(target.X, 1.5, target.Z)
				local dist = (to - from).Magnitude
				local time = math.clamp(dist / 5, 0.6, 6)
				w.nextMove = now + time + rng:NextNumber(1, 4)
				local look = CFrame.lookAt(to, to + Vector3.new(to.X - from.X, 0, to.Z - from.Z))
				if (to - from).Magnitude < 0.1 then
					look = CFrame.new(to)
				end
				TweenService:Create(body, TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = look }):Play()
			end
		end
	end
end)

Players.PlayerRemoving:Connect(PetFarms.Release)

return PetFarms
```
