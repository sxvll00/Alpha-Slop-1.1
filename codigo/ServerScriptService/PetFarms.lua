-- ModuleScript: ServerScriptService/PetFarms
-- Granjas de mascotas: reparte una parcela a cada jugador al entrar y decide qué mascotas viven en ella.
-- En la parcela pasean tus mejores mascotas que no llevas equipadas, hasta el aforo:
--   aforo = BaseCapacity + FarmLevel * CapacityPerLevel   (FarmLevel empieza en 0 → 10 mascotas)
-- El servidor solo publica en la parcela el atributo "Mascotas" ("Zorro|1;Unicornio|3", |n = fase) y su dueño
-- ("DuenoId" = UserId). Los modelos 3D los crea cada cliente (LocalScript MascotasGranja), como las que te siguen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))

local PetFarms = {}

local plots = {}  -- [i] = Model ParcelaI
local owners = {} -- [i] = player
local plotOf = {} -- [player] = i

function PetFarms.Capacity(data)
	return Config.PetFarm.BaseCapacity + ((data and data.FarmLevel) or 0) * Config.PetFarm.CapacityPerLevel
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
			plots[i]:SetAttribute("DuenoId", player.UserId)
			setSignText(plots[i]:FindFirstChild("CartelDueño"), "🐾 Granja de " .. player.DisplayName)
			return i
		end
	end
	return nil
end

function PetFarms.Release(player)
	local i = plotOf[player]
	plotOf[player] = nil
	if not i then
		return
	end
	owners[i] = nil
	local plot = plots[i]
	plot:SetAttribute("DuenoId", nil)
	plot:SetAttribute("Mascotas", "")
	setSignText(plot:FindFirstChild("CartelDueño"), "🐾 Parcela libre")
	setSignText(plot:FindFirstChild("CartelAforo"), "🐾 0/" .. Config.PetFarm.BaseCapacity)
end

-- CFrame de la entrada de la parcela del jugador (para teletransportarle), o nil.
function PetFarms.Entrance(player)
	local i = plotOf[player]
	local entrance = i and plots[i]:FindFirstChild("Entrada")
	return entrance and entrance.CFrame or nil
end

-- Mascotas que viven en la granja: las mejores no equipadas, hasta el aforo.
function PetFarms.List(data)
	local equipped = {}
	for _, id in ipairs(data.Equipped or {}) do
		equipped[id] = true
	end
	local list = {}
	for _, owned in ipairs(data.Pets or {}) do
		if not equipped[owned.id] then
			table.insert(list, owned)
		end
	end
	table.sort(list, function(a, b)
		return Formulas.OwnedPetMult(a) > Formulas.OwnedPetMult(b)
	end)
	local cap = PetFarms.Capacity(data)
	local out = {}
	for i = 1, math.min(#list, cap) do
		out[i] = list[i]
	end
	return out, cap
end

-- Publica en la parcela del jugador sus mascotas (solo si ha cambiado algo).
function PetFarms.Refresh(player, data)
	local i = plotOf[player]
	if not (i and data) then
		return
	end
	local list, cap = PetFarms.List(data)
	local parts = {}
	for k, owned in ipairs(list) do
		parts[k] = owned.name .. "|" .. Formulas.Stage(owned)
	end
	local value = table.concat(parts, ";")
	local plot = plots[i]
	if plot:GetAttribute("Mascotas") ~= value or plot:GetAttribute("Aforo") ~= cap then
		plot:SetAttribute("Mascotas", value)
		plot:SetAttribute("Aforo", cap)
		setSignText(plot:FindFirstChild("CartelAforo"), string.format("🐾 %d/%d", #list, cap))
	end
end

Players.PlayerRemoving:Connect(PetFarms.Release)

return PetFarms
