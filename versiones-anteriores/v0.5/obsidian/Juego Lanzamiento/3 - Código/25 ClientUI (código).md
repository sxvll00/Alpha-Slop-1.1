---
tags: [juego-lanzamiento, código]
tipo: LocalScript
ubicacion: StarterPlayer → StarterPlayerScripts
---
# 25 ClientUI (código)
↑ [[00 Índice Lanzamiento]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `LocalScript` |
| **Dónde va** | `StarterPlayer → StarterPlayerScripts` |
| **Nombre exacto** | `ClientUI` |

UI provisional creada por código (stats, botones, biomas, inventario y popup) y animación del lanzamiento (subida, bajada y explosión). Cuando hagas tu UI en StarterGui, sustituye la sección «CONSTRUIR UI».

Relacionado: [[03 Lanzamiento y rotura#Animación (cliente)]] · [[06 Mascotas]]

## Código (copia todo el bloque)
```lua
-- LocalScript: StarterPlayer/StarterPlayerScripts/ClientUI
-- UI provisional creada por código + animación del lanzamiento.
-- Cuando diseñes tu propia UI en StarterGui, reemplaza la parte "CONSTRUIR UI" y conserva la lógica.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local state = nil -- último snapshot del servidor
local throwing = false
local nextThrowAt = 0

-- ===================== CONSTRUIR UI =====================
local gui = Instance.new("ScreenGui")
gui.Name = "MainUI"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function button(text, size, pos, color, parent)
	local b = make("TextButton", {
		Text = text, Size = size, Position = pos,
		BackgroundColor3 = color, TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold, TextScaled = true, AutoButtonColor = true,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
	return b
end

-- Panel de stats
local statsPanel = make("Frame", {
	Size = UDim2.fromOffset(240, 210), Position = UDim2.fromOffset(10, 60),
	BackgroundColor3 = Color3.fromRGB(25, 25, 35), BackgroundTransparency = 0.2,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, statsPanel)
local statsLabel = make("TextLabel", {
	Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8),
	BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.Gotham, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, RichText = true, Text = "Cargando...",
}, statsPanel)

-- Botones de entrenamiento
local trainColors = {
	Fuerza = Color3.fromRGB(220, 70, 60),
	Agilidad = Color3.fromRGB(60, 180, 90),
	Dureza = Color3.fromRGB(110, 110, 130),
}
local order = { "Fuerza", "Agilidad", "Dureza" }
for i, statName in ipairs(order) do
	local b = button("+ " .. statName, UDim2.fromOffset(130, 50),
		UDim2.new(0.5, -205 + (i - 1) * 140, 1, -140), trainColors[statName], gui)
	b.MouseButton1Click:Connect(function()
		Remotes.Train:FireServer(statName)
	end)
end

-- Botón LANZAR
local throwBtn = button("LANZAR", UDim2.fromOffset(410, 70),
	UDim2.new(0.5, -205, 1, -80), Color3.fromRGB(255, 150, 30), gui)

-- Rebirth
local rebirthBtn = button("Rebirth", UDim2.fromOffset(240, 40),
	UDim2.fromOffset(10, 280), Color3.fromRGB(150, 60, 220), statsPanel.Parent)

-- Biomas (derecha)
local biomePanel = make("Frame", {
	Size = UDim2.fromOffset(160, 40 * #Config.Biomes + 10), Position = UDim2.new(1, -170, 0, 60),
	BackgroundTransparency = 1,
}, gui)
make("UIListLayout", { Padding = UDim.new(0, 6) }, biomePanel)
local biomeButtons = {}
for _, biome in ipairs(Config.Biomes) do
	local b = button(biome.id, UDim2.fromOffset(160, 34), UDim2.new(), Color3.fromRGB(60, 60, 80), biomePanel)
	biomeButtons[biome.id] = b
	b.MouseButton1Click:Connect(function()
		Remotes.SetBiome:InvokeServer(biome.id)
	end)
end

-- Inventario de mascotas
local petsBtn = button("Mascotas", UDim2.fromOffset(240, 40),
	UDim2.fromOffset(10, 330), Color3.fromRGB(40, 120, 200), gui)
local petsFrame = make("ScrollingFrame", {
	Size = UDim2.fromOffset(420, 320), Position = UDim2.new(0.5, -210, 0.5, -200),
	BackgroundColor3 = Color3.fromRGB(25, 25, 35), Visible = false,
	AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 8,
}, gui)
make("UIGridLayout", { CellSize = UDim2.fromOffset(95, 60), CellPadding = UDim2.fromOffset(6, 6) }, petsFrame)
petsBtn.MouseButton1Click:Connect(function()
	petsFrame.Visible = not petsFrame.Visible
end)

-- Popup de resultado
local popup = make("TextLabel", {
	Size = UDim2.fromOffset(500, 90), Position = UDim2.new(0.5, -250, 0.2, 0),
	BackgroundTransparency = 1, TextStrokeTransparency = 0, TextColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamBlack, TextScaled = true, RichText = true, Text = "", Visible = false,
}, gui)

-- ===================== PINTAR ESTADO =====================
local function hex(c: Color3)
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function renderPets()
	for _, child in ipairs(petsFrame:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local equipped = {}
	for _, id in ipairs(state.Equipped) do
		equipped[id] = true
	end
	for _, owned in ipairs(state.Pets) do
		local pet = Formulas.FindPet(owned.name)
		if pet then
			local rarity = Config.Rarities[pet.rarity]
			local b = button(owned.name .. "\nx" .. pet.mult, UDim2.new(), UDim2.new(), rarity.color, petsFrame)
			b.LayoutOrder = -rarity.tier * 1000 - math.floor(pet.mult * 10) -- las mejores primero
			if equipped[owned.id] then
				make("UIStroke", { Color = Color3.fromRGB(0, 255, 120), Thickness = 3 }, b)
			end
			b.MouseButton1Click:Connect(function()
				Remotes.EquipPet:InvokeServer(owned.id)
			end)
		end
	end
end

local function render()
	if not state then
		return
	end
	local A = Formulas.Abbrev
	statsLabel.Text = table.concat({
		"<b>Bioma:</b> " .. state.Biome,
		"<font color='#FF6655'>Fuerza:</font> " .. A(state.Fuerza),
		"<font color='#55DD77'>Agilidad:</font> " .. A(state.Agilidad),
		"<font color='#AAAACC'>Dureza:</font> " .. A(state.Dureza),
		"Altura aprox: " .. A(state.Height) .. " m",
		"Rotura: x" .. string.format("%.2f", state.BreakFactor),
		"Suerte: x" .. string.format("%.2f", state.Luck),
		"Entreno: x" .. string.format("%.2f", state.TrainMult),
		"Récord: " .. A(state.BestHeight) .. " m  ·  Rebirths: " .. state.Rebirths,
	}, "\n")
	rebirthBtn.Text = "Rebirth (" .. A(state.RebirthCost) .. " stats)"

	local unlocked = {}
	for _, id in ipairs(state.Unlocked) do
		unlocked[id] = true
	end
	for _, biome in ipairs(Config.Biomes) do
		local b = biomeButtons[biome.id]
		if biome.id == state.Biome then
			b.BackgroundColor3 = Color3.fromRGB(255, 150, 30)
			b.Text = biome.id
		elseif unlocked[biome.id] then
			b.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
			b.Text = biome.id
		else
			b.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
			b.Text = "🔒 " .. A(biome.unlock) .. " m"
		end
	end
	renderPets()
end

Remotes.DataUpdated.OnClientEvent:Connect(function(snap)
	state = snap
	render()
end)
state = Remotes.GetData:InvokeServer()
render()

-- ===================== ANIMACIÓN DE LANZAMIENTO =====================
local function showPopup(text, duration)
	popup.Text = text
	popup.Visible = true
	task.delay(duration, function()
		if popup.Text == text then
			popup.Visible = false
		end
	end)
end

local function animateThrow(result)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local visualHeight = math.min(result.height, Config.Throw.VisualMaxStuds)
	local startPos = root.Position + Vector3.new(0, 3, 0) + root.CFrame.LookVector * 3
	local groundPos = startPos - Vector3.new(0, 5, 0)

	-- Objeto que se lanza (cámbialo por tu modelo: un huevo, una caja, etc.)
	local obj = make("Part", {
		Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2.4, 2),
		Color = Color3.fromRGB(255, 240, 200), Material = Enum.Material.SmoothPlastic,
		Anchored = true, CanCollide = false, Position = startPos,
	}, workspace)

	local upTime = 0.4 + math.min(visualHeight / 150, 1.2)
	local up = TweenService:Create(obj, TweenInfo.new(upTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = startPos + Vector3.new(0, visualHeight, 0) })
	local down = TweenService:Create(obj, TweenInfo.new(upTime * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = groundPos })
	up:Play()
	up.Completed:Wait()
	down:Play()
	down.Completed:Wait()

	-- Rotura: explosión solo visual (no empuja ni mata). Más Dureza = explosión más grande.
	local boom = Instance.new("Explosion")
	boom.Position = obj.Position
	boom.BlastPressure = 0
	boom.DestroyJointRadiusPercent = 0
	boom.BlastRadius = math.min(4 * result.breakFactor, 30)
	boom.Parent = workspace
	obj:Destroy()
end

throwBtn.MouseButton1Click:Connect(function()
	if throwing or os.clock() < nextThrowAt then
		return
	end
	throwing = true
	local result = Remotes.Throw:InvokeServer()
	if result and result.ok then
		nextThrowAt = os.clock() + result.cooldown
		animateThrow(result)
		local color = hex(Config.Rarities[result.pet.rarity].color)
		local text = string.format("%s m · <font color='%s'>%s (%s)</font>",
			Formulas.Abbrev(result.height), color, result.pet.name, result.pet.rarity)
		if result.newRecord then
			text ..= "\n¡NUEVO RÉCORD!"
		end
		for _, id in ipairs(result.newUnlocks) do
			text ..= "\n¡Bioma desbloqueado: " .. id .. "!"
		end
		if not result.added then
			text ..= "\n(Inventario lleno)"
		end
		showPopup(text, 2.5)
	end
	throwing = false
end)

rebirthBtn.MouseButton1Click:Connect(function()
	local ok, msg = Remotes.Rebirth:InvokeServer()
	showPopup(ok and "¡REBIRTH!" or (msg or "No puedes todavía"), 2)
end)

-- Texto de cooldown en el botón
task.spawn(function()
	while true do
		local left = nextThrowAt - os.clock()
		throwBtn.Text = left > 0 and string.format("LANZAR (%.1fs)", left) or "LANZAR"
		task.wait(0.1)
	end
end)
```
