---
tags: [juego-lanzamiento, código]
tipo: LocalScript
ubicacion: StarterPlayer → StarterPlayerScripts
---
# 25 ClientUI (código)
↑ [[00 Índice]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `LocalScript` |
| **Dónde va** | `StarterPlayer → StarterPlayerScripts` |
| **Nombre exacto** | `ClientUI` |

**Interfaz v2** creada por código: barra superior, tarjetas de stats, menú lateral con ventanas, botón LANZAR con cooldown, tarjeta de mascota y avisos. El diseño está explicado en [[45 Interfaz]]. Incluye los botones de fusión, mejorar objeto y auto, y el indicador de zona.

Relacionado: [[03 Lanzamiento y rotura#Animación (cliente)]] · [[06 Mascotas]]

## Código (copia todo el bloque)
```lua
-- LocalScript: StarterPlayer/StarterPlayerScripts/ClientUI
-- Interfaz v2: colorida, con iconos y animaciones. Pensada para jugadores de 9 a 16 años:
-- llamativa pero limpia (paneles oscuros + acentos de color vivos, texto con contorno, botones que "rebotan").
-- Toda la UI se crea por código; cambia colores y fuentes en la tabla Theme.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Cinematic = require(script.Parent:WaitForChild("ThrowCinematic"))

local player = Players.LocalPlayer
local state = nil
local throwing = false
local nextThrowAt = 0
local currentCooldown = 1
local A = Formulas.Abbrev

-- =====================================================================
-- TEMA
-- =====================================================================
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Theme = {
	Title = Enum.Font.FredokaOne, -- redondeada y con personalidad, sin ser infantil
	Body = Enum.Font.GothamBold,
	Panel = rgb(22, 24, 46),
	PanelSoft = rgb(34, 38, 68),
	Outline = rgb(10, 10, 25),
	White = rgb(255, 255, 255),
	Muted = rgb(170, 175, 210),
	Gold = rgb(255, 204, 51),
	Green = rgb(60, 220, 120),
	Red = rgb(255, 80, 90),
	Stats = {
		Fuerza   = { icon = "💪", a = rgb(255, 90, 80),  b = rgb(255, 160, 50) },
		Agilidad = { icon = "⚡", a = rgb(30, 210, 140), b = rgb(20, 160, 255) },
		Dureza   = { icon = "🛡️", a = rgb(150, 100, 255), b = rgb(80, 90, 230) },
	},
	Menu = {
		Mascotas = { icon = "🐾", a = rgb(255, 110, 170), b = rgb(200, 70, 255) },
		Biomas   = { icon = "🗺️", a = rgb(60, 200, 255),  b = rgb(40, 120, 255) },
		Tienda   = { icon = "🛒", a = rgb(255, 200, 50),  b = rgb(255, 130, 40) },
		Rebirth  = { icon = "🔄", a = rgb(170, 90, 255),  b = rgb(110, 60, 230) },
		Auto     = { icon = "🤖", a = rgb(60, 220, 160),  b = rgb(30, 160, 120) },
	},
	Throw = { a = rgb(255, 120, 40), b = rgb(255, 60, 130) },
}

-- =====================================================================
-- HELPERS DE UI
-- =====================================================================
local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function corner(parent, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, parent)
end

local function stroke(parent, color, thickness, transparency)
	return make("UIStroke", {
		Color = color or Theme.Outline, Thickness = thickness or 2,
		Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function gradient(parent, a, b, rotation)
	return make("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rotation or 90 }, parent)
end

local function padding(parent, px)
	return make("UIPadding", {
		PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px),
	}, parent)
end

-- Texto con contorno oscuro (el estilo típico de los simuladores populares).
local function text(props, parent)
	local l = make("TextLabel", {
		BackgroundTransparency = 1, TextColor3 = Theme.White, Font = Theme.Title,
		TextScaled = true, TextStrokeTransparency = 0, TextStrokeColor3 = Theme.Outline,
	}, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end

-- Icono: emoji de texto, o imagen si es "rbxassetid://...".
local function icon(value, props, parent)
	local inst
	if typeof(value) == "string" and string.find(value, "rbxassetid://", 1, true) then
		inst = make("ImageLabel", { BackgroundTransparency = 1, Image = value, ScaleType = Enum.ScaleType.Fit }, parent)
	else
		inst = text({ Text = value or "❔", TextStrokeTransparency = 1 }, parent)
	end
	for k, v in pairs(props) do
		inst[k] = v
	end
	return inst
end

local function setIcon(inst, value)
	if inst:IsA("ImageLabel") then
		inst.Image = value
	else
		inst.Text = value
	end
end

local clickSound = make("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.25 }, SoundService)

-- Botón con "rebote": crece al pasar el ratón y se aplasta al pulsar.
local function bouncy(button)
	local scale = make("UIScale", {}, button)
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function to(v)
		TweenService:Create(scale, info, { Scale = v }):Play()
	end
	button.MouseEnter:Connect(function() to(1.06) end)
	button.MouseLeave:Connect(function() to(1) end)
	button.MouseButton1Down:Connect(function() to(0.92) end)
	button.MouseButton1Up:Connect(function() to(1.06) end)
	button.Activated:Connect(function()
		SoundService:PlayLocalSound(clickSound)
	end)
	return button
end

-- Botón de color con degradado + contorno. Devuelve botón, etiqueta y degradado.
local function colorButton(label, a, b, props, parent)
	local btn = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.White }, parent)
	for k, v in pairs(props or {}) do
		btn[k] = v
	end
	corner(btn, 12)
	stroke(btn, Theme.Outline, 3)
	local grad = gradient(btn, a, b, 90)
	local lbl = text({ Text = label, Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4), ZIndex = btn.ZIndex }, btn)
	bouncy(btn)
	return btn, lbl, grad
end

local function setButtonColors(grad, a, b)
	grad.Color = ColorSequence.new(a, b)
end

-- Barra de progreso.
local function progressBar(props, parent, color)
	local bg = make("Frame", { BackgroundColor3 = rgb(12, 12, 28), BorderSizePixel = 0 }, parent)
	for k, v in pairs(props) do
		bg[k] = v
	end
	corner(bg, 8)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color or Theme.Green, BorderSizePixel = 0,
		ZIndex = bg.ZIndex + 1 }, bg)
	corner(fill, 8)
	return bg, fill
end

-- =====================================================================
-- RAÍZ + ESCALADO (se adapta a móvil / tablet / PC)
-- =====================================================================
local gui = make("ScreenGui", { Name = "MainUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling },
	player:WaitForChild("PlayerGui"))

local scalers = {}
local function scaled(frame)
	table.insert(scalers, make("UIScale", {}, frame))
	return frame
end
local function updateScale()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local size = camera.ViewportSize
	local s = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.55, 1.25)
	for _, sc in ipairs(scalers) do
		sc.Scale = s
	end
end

-- =====================================================================
-- BARRA SUPERIOR: monedas, récord, rebirths
-- =====================================================================
local topBar = scaled(make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromOffset(560, 46), BackgroundTransparency = 1,
}, gui))
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 10),
}, topBar)

local function pill(iconText, color)
	local f = make("Frame", { Size = UDim2.fromOffset(176, 46), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.1 }, topBar)
	corner(f, 23)
	stroke(f, color, 3)
	local circle = make("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = color }, f)
	corner(circle, 20)
	icon(iconText, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1) }, circle)
	return text({ Text = "0", Size = UDim2.new(1, -56, 0.7, 0), Position = UDim2.new(0, 50, 0.15, 0),
		TextXAlignment = Enum.TextXAlignment.Left }, f)
end
local coinsText = pill("💰", Theme.Gold)
local recordText = pill("🏆", rgb(80, 200, 255))
local rebirthText = pill("🔄", rgb(170, 100, 255))

-- =====================================================================
-- COLUMNA IZQUIERDA: bioma actual + tarjetas de stats (clic = entrenar)
-- =====================================================================
local leftCol = scaled(make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0),
	Size = UDim2.fromOffset(250, 330), BackgroundTransparency = 1,
}, gui))
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, leftCol)

local biomeTag = make("Frame", { Size = UDim2.fromOffset(250, 44), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.1,
	LayoutOrder = 0 }, leftCol)
corner(biomeTag, 12)
stroke(biomeTag, rgb(60, 200, 255), 2)
local biomeIcon = icon("🌿", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(6, 5) }, biomeTag)
local biomeText = text({ Text = "Pradera", Size = UDim2.new(1, -54, 0.7, 0), Position = UDim2.new(0, 46, 0.15, 0),
	TextXAlignment = Enum.TextXAlignment.Left }, biomeTag)

local statValue = {}
local statStroke = {}
local tryTrain -- se define más abajo (entrenar = clic en el mundo o en la tarjeta)
for i, statName in ipairs({ "Fuerza", "Agilidad", "Dureza" }) do
	local st = Theme.Stats[statName]
	local card = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(250, 82),
		BackgroundColor3 = Theme.White, LayoutOrder = i }, leftCol)
	corner(card, 16)
	statStroke[statName] = stroke(card, Theme.Outline, 3)
	gradient(card, st.a, st.b, 0)
	bouncy(card)
	local bubble = make("Frame", { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(10, 10),
		BackgroundColor3 = Theme.White, BackgroundTransparency = 0.75 }, card)
	corner(bubble, 31)
	icon(st.icon, { Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15) }, bubble)
	text({ Text = statName, Size = UDim2.fromOffset(120, 24), Position = UDim2.fromOffset(82, 10),
		TextXAlignment = Enum.TextXAlignment.Left }, card)
	statValue[statName] = text({ Text = "0", Size = UDim2.fromOffset(120, 34), Position = UDim2.fromOffset(82, 36),
		TextXAlignment = Enum.TextXAlignment.Left }, card)
	local plus = make("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -50, 0.5, -20),
		BackgroundColor3 = Theme.White }, card)
	corner(plus, 20)
	stroke(plus, Theme.Outline, 2)
	text({ Text = "+", TextColor3 = st.a, Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1),
		TextStrokeTransparency = 1 }, plus)

	card.Activated:Connect(function()
		local ap = card.AbsolutePosition + card.AbsoluteSize / 2
		tryTrain(statName, Vector2.new(ap.X, ap.Y))
	end)
end

-- =====================================================================
-- MENÚ DERECHO: botones grandes con icono
-- =====================================================================
local rightCol = scaled(make("Frame", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(92, 500), BackgroundTransparency = 1,
}, gui))
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, rightCol)

local menuDots = {}
local windows = {}
local openWindow -- se define más abajo

for i, name in ipairs({ "Mascotas", "Biomas", "Tienda", "Rebirth", "Auto" }) do
	local m = Theme.Menu[name]
	local btn = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(92, 92),
		BackgroundColor3 = Theme.White, LayoutOrder = i }, rightCol)
	corner(btn, 20)
	stroke(btn, Theme.Outline, 3)
	gradient(btn, m.a, m.b, 90)
	bouncy(btn)
	icon(m.icon, { Size = UDim2.fromOffset(50, 50), Position = UDim2.new(0.5, -25, 0, 8) }, btn)
	text({ Text = name, Size = UDim2.new(1, -8, 0, 22), Position = UDim2.new(0, 4, 1, -28) }, btn)
	-- Punto rojo de "tienes algo pendiente aquí"
	local dot = make("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -16, 0, -6),
		BackgroundColor3 = Theme.Red, Visible = false }, btn)
	corner(dot, 11)
	stroke(dot, Theme.White, 2)
	text({ Text = "!", Size = UDim2.fromScale(1, 1) }, dot)
	menuDots[name] = dot
	btn.Activated:Connect(function()
		openWindow(name)
	end)
end

-- =====================================================================
-- ZONA INFERIOR: aviso de zona + chips de info + botón LANZAR con cooldown
-- =====================================================================
local bottom = scaled(make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.fromOffset(440, 180), BackgroundTransparency = 1,
}, gui))

local zoneToast = make("Frame", { Size = UDim2.fromOffset(330, 34), Position = UDim2.new(0.5, -165, 0, 0),
	BackgroundColor3 = rgb(255, 200, 50), Visible = false }, bottom)
corner(zoneToast, 17)
stroke(zoneToast, Theme.Outline, 2)
local zoneText = text({ Text = "", Size = UDim2.new(1, -16, 0.75, 0), Position = UDim2.new(0, 8, 0.125, 0) }, zoneToast)

local chips = make("Frame", { Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 42), BackgroundTransparency = 1 }, bottom)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 8) }, chips)
local function chip(iconText, color)
	local f = make("Frame", { Size = UDim2.fromOffset(138, 36), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.1 }, chips)
	corner(f, 18)
	stroke(f, color, 2)
	icon(iconText, { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(6, 5) }, f)
	return text({ Text = "-", Size = UDim2.new(1, -44, 0.72, 0), Position = UDim2.new(0, 36, 0.14, 0),
		TextXAlignment = Enum.TextXAlignment.Left }, f)
end
local heightChip = chip("📏", rgb(80, 200, 255))
local luckChip = chip("🍀", Theme.Green)
local breakChip = chip("💥", rgb(255, 120, 60))

local throwBtn, throwLabel = colorButton("🚀 LANZAR", Theme.Throw.a, Theme.Throw.b, {
	Size = UDim2.fromOffset(380, 88), Position = UDim2.new(0.5, -190, 1, -88),
}, bottom)
throwLabel.Size = UDim2.new(1, -24, 0.62, 0)
throwLabel.Position = UDim2.new(0, 12, 0.1, 0)
local hint = text({ Text = "Tecla F", Font = Theme.Body, TextColor3 = rgb(255, 235, 220), Size = UDim2.new(1, 0, 0.2, 0),
	Position = UDim2.new(0, 0, 0.74, 0) }, throwBtn)
-- Capa de cooldown: se va vaciando mientras esperas
local cdOverlay = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.45,
	BorderSizePixel = 0, ZIndex = 2 }, throwBtn)
corner(cdOverlay, 12)

-- =====================================================================
-- AVISOS: toast pequeño y tarjeta de mascota conseguida
-- =====================================================================
local toast = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64),
	Size = UDim2.fromOffset(440, 44), BackgroundColor3 = Theme.Panel, Visible = false, ZIndex = 20 }, gui))
corner(toast, 14)
local toastStroke = stroke(toast, Theme.Gold, 3)
local toastText = text({ Text = "", Size = UDim2.new(1, -20, 0.7, 0), Position = UDim2.new(0, 10, 0.15, 0) }, toast)

local toastId = 0
local function showToast(msg, color)
	toastId += 1
	local my = toastId
	toastText.Text = msg
	toastStroke.Color = color or Theme.Gold
	toast.Visible = true
	task.delay(2.2, function()
		if toastId == my then
			toast.Visible = false
		end
	end)
end

local petCard = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.fromOffset(340, 190), BackgroundColor3 = Theme.White, Visible = false, ZIndex = 15 }, gui))
corner(petCard, 22)
stroke(petCard, Theme.Outline, 4)
local petCardGrad = gradient(petCard, Theme.Panel, Theme.PanelSoft, 90)
local petCardPop = make("UIScale", {}, petCard)
local petCardTitle = text({ Text = "¡NUEVA MASCOTA!", Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 10) }, petCard)
local petCardIcon = icon("🐰", { Size = UDim2.fromOffset(70, 70), Position = UDim2.new(0.5, -35, 0, 40) }, petCard)
local petCardName = text({ Text = "", Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(10, 112) }, petCard)
local petCardInfo = text({ Text = "", Font = Theme.Body, RichText = true, Size = UDim2.new(1, -20, 0, 22),
	Position = UDim2.fromOffset(10, 150) }, petCard)

local cardId = 0
local function showPetCard(result)
	cardId += 1
	local my = cardId
	local pet = Formulas.FindPet(result.pet.name)
	local rarity = Config.Rarities[result.pet.rarity]
	local c = rarity.color
	if result.pet.rarity == "Secreto" then
		petCardGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 80, 80)), ColorSequenceKeypoint.new(0.25, rgb(255, 220, 60)),
			ColorSequenceKeypoint.new(0.5, rgb(80, 255, 140)), ColorSequenceKeypoint.new(0.75, rgb(80, 160, 255)),
			ColorSequenceKeypoint.new(1, rgb(200, 80, 255)),
		})
	else
		petCardGrad.Color = ColorSequence.new(c:Lerp(Theme.White, 0.15), c:Lerp(Theme.Panel, 0.55))
	end
	petCardTitle.Text = rarity.tier >= 3 and ("✨ ¡" .. string.upper(rarity.label) .. "! ✨") or "¡NUEVA MASCOTA!"
	setIcon(petCardIcon, pet and pet.icon or "❔")
	petCardName.Text = result.pet.name .. "  x" .. tostring(result.pet.mult)
	local info = string.format("📏 %s m  ·  💰 +%s", A(result.height), A(result.coins))
	if result.newRecord then
		info ..= "  ·  <font color='#FFD700'>¡RÉCORD!</font>"
	end
	if not result.added then
		info ..= "  ·  <font color='#FF5A5A'>Inventario lleno</font>"
	end
	petCardInfo.Text = info

	petCard.Visible = true
	petCardPop.Scale = 0.3
	TweenService:Create(petCardPop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(rarity.tier >= 3 and 3.5 or 2.2, function()
		if cardId == my then
			local t = TweenService:Create(petCardPop, TweenInfo.new(0.15), { Scale = 0 })
			t:Play()
			t.Completed:Wait()
			if cardId == my then
				petCard.Visible = false
			end
		end
	end)
	for _, id in ipairs(result.newUnlocks) do
		local biome = Formulas.GetBiome(id)
		showToast("🔓 ¡Nuevo bioma: " .. (biome and biome.icon or "") .. " " .. id .. "!", rgb(60, 200, 255))
	end
end

-- =====================================================================
-- VENTANAS (Mascotas, Biomas, Tienda, Rebirth, Auto)
-- =====================================================================
local currentWindow = nil

local function createWindow(name)
	local m = Theme.Menu[name]
	local win = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(600, 420), BackgroundColor3 = Theme.Panel, Visible = false, ZIndex = 10 }, gui))
	corner(win, 20)
	stroke(win, Theme.Outline, 4)
	local header = make("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = Theme.White }, win)
	corner(header, 20)
	gradient(header, m.a, m.b, 0)
	-- tapa las esquinas redondeadas de abajo del header
	local fix = make("Frame", { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -20),
		BackgroundColor3 = Theme.White, BorderSizePixel = 0 }, header)
	gradient(fix, m.a, m.b, 0)
	icon(m.icon, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(14, 9), ZIndex = 2 }, header)
	text({ Text = name, Size = UDim2.new(0, 300, 0, 36), Position = UDim2.fromOffset(62, 11),
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2 }, header)
	local close = colorButton("✕", Theme.Red, rgb(200, 40, 60), { Size = UDim2.fromOffset(42, 42),
		Position = UDim2.new(1, -52, 0, 8), ZIndex = 2 }, header)
	close.Activated:Connect(function()
		openWindow(nil)
	end)
	local body = make("Frame", { Size = UDim2.new(1, -28, 1, -74), Position = UDim2.fromOffset(14, 66),
		BackgroundTransparency = 1 }, win)
	local pop = make("UIScale", {}, body)
	windows[name] = { frame = win, body = body, pop = pop }
	return body
end

function openWindow(name)
	if currentWindow then
		windows[currentWindow].frame.Visible = false
	end
	if name == nil or name == currentWindow then
		currentWindow = nil
		return
	end
	currentWindow = name
	local w = windows[name]
	w.frame.Visible = true
	w.pop.Scale = 0.85
	TweenService:Create(w.pop, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- ---------- MASCOTAS ----------
local petsBody = createWindow("Mascotas")
local petMode = "Equipar"
local petsInfo = text({ Text = "", Font = Theme.Body, Size = UDim2.new(0.6, 0, 0, 26),
	TextXAlignment = Enum.TextXAlignment.Left }, petsBody)
local modeBtn, modeLabel, modeGrad = colorButton("Modo: Equipar", rgb(60, 160, 255), rgb(40, 100, 230),
	{ Size = UDim2.fromOffset(200, 36), Position = UDim2.new(1, -200, 0, -4) }, petsBody)
local petsGrid = make("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -42), Position = UDim2.fromOffset(0, 40),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y }, petsBody)
make("UIGridLayout", { CellSize = UDim2.fromOffset(102, 118), CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder }, petsGrid)
padding(petsGrid, 6)

local lastPetsKey = nil
local function renderPets()
	local last = state.Pets[#state.Pets]
	local farmList = state.FarmPets or {}
	local key = #state.Pets .. "|" .. (last and last.id or "") .. "|" .. table.concat(state.Equipped, ",") .. "|" .. petMode
		.. "|" .. table.concat(farmList, ",") .. "|" .. tostring(state.FarmCapacity)
	if key == lastPetsKey then
		return
	end
	lastPetsKey = key
	for _, child in ipairs(petsGrid:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local equipped = {}
	for _, id in ipairs(state.Equipped) do
		equipped[id] = true
	end
	local inFarm = {}
	for _, id in ipairs(farmList) do
		inFarm[id] = true
	end
	petsInfo.Text = string.format("🎒 %d/%d  ·  ✅ %d/%d  ·  🏡 %d/%d", #state.Pets, Config.MaxInventory,
		#state.Equipped, Config.MaxEquippedPets, #farmList, state.FarmCapacity or Config.PetFarm.BaseCapacity)

	for _, owned in ipairs(state.Pets) do
		local pet = Formulas.FindPet(owned.name)
		if pet then
			local rarity = Config.Rarities[pet.rarity]
			local mult = Formulas.OwnedPetMult(owned)
			local cell = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.White,
				LayoutOrder = -rarity.tier * 100000 - math.floor(mult * 100) }, petsGrid)
			corner(cell, 14)
			stroke(cell, owned.golden and Theme.Gold or Theme.Outline, owned.golden and 4 or 3)
			gradient(cell, rarity.color:Lerp(Theme.White, 0.2), rarity.color:Lerp(Theme.Panel, 0.5), 90)
			bouncy(cell)
			icon(pet.icon, { Size = UDim2.fromOffset(48, 48), Position = UDim2.new(0.5, -24, 0, 8) }, cell)
			text({ Text = (owned.golden and "★ " or "") .. owned.name, Size = UDim2.new(1, -8, 0, 20),
				Position = UDim2.fromOffset(4, 58) }, cell)
			text({ Text = "x" .. string.format("%.2f", mult), TextColor3 = owned.golden and Theme.Gold or Theme.White,
				Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 78) }, cell)
			text({ Text = rarity.label, Font = Theme.Body, TextColor3 = rgb(230, 230, 240), Size = UDim2.new(1, -8, 0, 14),
				Position = UDim2.fromOffset(4, 98) }, cell)
			if equipped[owned.id] then
				local badge = make("Frame", { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -22, 0, -6),
					BackgroundColor3 = Theme.Green, ZIndex = 3 }, cell)
				corner(badge, 13)
				stroke(badge, Theme.White, 2)
				text({ Text = "✓", Size = UDim2.fromScale(1, 1) }, badge)
			end
			if inFarm[owned.id] then
				local badge = make("Frame", { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0, -4, 0, -6),
					BackgroundColor3 = rgb(90, 200, 110), ZIndex = 3 }, cell)
				corner(badge, 13)
				stroke(badge, Theme.White, 2)
				text({ Text = "🏡", Size = UDim2.fromScale(1, 1) }, badge)
			end
			cell.Activated:Connect(function()
				if petMode == "Granja" then
					local ok, msg = Remotes.ToggleFarmPet:InvokeServer(owned.id)
					if msg then
						showToast((ok and "🏡 " or "⚠️ ") .. msg, ok and rgb(90, 200, 110) or Theme.Red)
					end
				elseif petMode == "Fusionar" then
					local ok, msg = Remotes.FusePet:InvokeServer(owned.name)
					showToast((ok and "⭐ " or "⚠️ ") .. (msg or ""), ok and Theme.Gold or Theme.Red)
				else
					local ok = Remotes.EquipPet:InvokeServer(owned.id)
					if not ok then
						showToast("⚠️ Máximo " .. Config.MaxEquippedPets .. " equipadas", Theme.Red)
					end
				end
			end)
		end
	end
end

modeBtn.Activated:Connect(function()
	-- Equipar -> Fusionar -> Granja -> Equipar
	petMode = (petMode == "Equipar" and "Fusionar") or (petMode == "Fusionar" and "Granja") or "Equipar"
	if petMode == "Fusionar" then
		modeLabel.Text = "⭐ Modo: Fusionar"
		setButtonColors(modeGrad, rgb(255, 210, 60), rgb(255, 150, 30))
		showToast("Toca una mascota: 5 iguales = 1 Dorada ★", Theme.Gold)
	elseif petMode == "Granja" then
		modeLabel.Text = "🏡 Modo: Granja"
		setButtonColors(modeGrad, rgb(90, 220, 110), rgb(40, 160, 80))
		showToast("Toca una mascota para meterla o sacarla de tu granja", rgb(90, 200, 110))
	else
		modeLabel.Text = "Modo: Equipar"
		setButtonColors(modeGrad, rgb(60, 160, 255), rgb(40, 100, 230))
	end
	if state then
		renderPets()
	end
end)

-- ---------- BIOMAS ----------
local biomesBody = createWindow("Biomas")
local biomesList = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, biomesBody)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, biomesList)
padding(biomesList, 4)

local biomeRows = {}
for i, biome in ipairs(Config.Biomes) do
	local row = make("Frame", { Size = UDim2.new(1, -12, 0, 76), BackgroundColor3 = Theme.PanelSoft, LayoutOrder = i }, biomesList)
	corner(row, 14)
	local rowStroke = stroke(row, Theme.Outline, 2)
	icon(biome.icon, { Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(12, 12) }, row)
	text({ Text = biome.id == "Volcan" and "Volcán" or biome.id, Size = UDim2.fromOffset(220, 28), Position = UDim2.fromOffset(76, 8),
		TextXAlignment = Enum.TextXAlignment.Left }, row)
	local req = text({ Text = "", Font = Theme.Body, TextColor3 = Theme.Muted, Size = UDim2.fromOffset(280, 16),
		Position = UDim2.fromOffset(76, 36), TextXAlignment = Enum.TextXAlignment.Left }, row)
	local _, barFill = progressBar({ Size = UDim2.fromOffset(260, 10), Position = UDim2.fromOffset(76, 56) }, row, rgb(60, 200, 255))
	local go, goLabel, goGrad = colorButton("Ir", Theme.Green, rgb(30, 170, 90), { Size = UDim2.fromOffset(110, 46),
		Position = UDim2.new(1, -122, 0.5, -23) }, row)
	go.Activated:Connect(function()
		local ok = Remotes.SetBiome:InvokeServer(biome.id)
		if ok then
			showToast("🌍 Ahora estás en " .. biome.icon .. " " .. biome.id, rgb(60, 200, 255))
		elseif biome.id ~= (state and state.Biome) then
			showToast("🔒 Necesitas un récord de " .. A(biome.unlock) .. " m", Theme.Red)
		end
	end)
	biomeRows[biome.id] = { stroke = rowStroke, req = req, fill = barFill, label = goLabel, grad = goGrad }
end

local function renderBiomes(unlocked)
	for _, biome in ipairs(Config.Biomes) do
		local r = biomeRows[biome.id]
		if biome.id == state.Biome then
			r.label.Text = "📍 Aquí"
			setButtonColors(r.grad, rgb(60, 200, 255), rgb(40, 120, 255))
			r.stroke.Color = rgb(60, 200, 255)
			r.stroke.Thickness = 3
		elseif unlocked[biome.id] then
			r.label.Text = "Ir ➜"
			setButtonColors(r.grad, Theme.Green, rgb(30, 170, 90))
			r.stroke.Color = Theme.Outline
			r.stroke.Thickness = 2
		else
			r.label.Text = "🔒"
			setButtonColors(r.grad, rgb(90, 90, 110), rgb(60, 60, 80))
			r.stroke.Color = Theme.Outline
			r.stroke.Thickness = 2
		end
		local progress = biome.unlock > 0 and math.clamp(state.BestHeight / biome.unlock, 0, 1) or 1
		r.fill.Size = UDim2.fromScale(progress, 1)
		r.req.Text = unlocked[biome.id] and ("✅ Desbloqueado · récord " .. A(biome.unlock) .. " m")
			or string.format("Récord necesario: %s m  (%d%%)", A(biome.unlock), math.floor(progress * 100))
	end
end

-- ---------- TIENDA (objetos lanzables) ----------
local shopBody = createWindow("Tienda")
text({ Text = "Mejora lo que lanzas: más altura y más suerte", Font = Theme.Body, TextColor3 = Theme.Muted,
	Size = UDim2.new(1, 0, 0, 20) }, shopBody)
local shopList = make("Frame", { Size = UDim2.new(1, 0, 1, -30), Position = UDim2.fromOffset(0, 30), BackgroundTransparency = 1 }, shopBody)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, shopList)
local shopRows = {}
for i, t in ipairs(Config.Throwables) do
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = Theme.PanelSoft, LayoutOrder = i }, shopList)
	corner(row, 12)
	local rowStroke = stroke(row, Theme.Outline, 2)
	icon(t.icon, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 8) }, row)
	text({ Text = t.id, Size = UDim2.fromOffset(170, 26), Position = UDim2.fromOffset(60, 6),
		TextXAlignment = Enum.TextXAlignment.Left }, row)
	text({ Text = string.format("📏 x%.2f   🍀 x%.2f", t.height, t.luck), Font = Theme.Body, TextColor3 = Theme.Muted,
		Size = UDim2.fromOffset(220, 16), Position = UDim2.fromOffset(60, 34), TextXAlignment = Enum.TextXAlignment.Left }, row)
	local buy, buyLabel, buyGrad = colorButton("", Theme.Gold, rgb(255, 140, 40), { Size = UDim2.fromOffset(170, 42),
		Position = UDim2.new(1, -180, 0.5, -21) }, row)
	buy.Activated:Connect(function()
		local ok, msg = Remotes.BuyThrowable:InvokeServer()
		showToast((ok and "🎉 " or "⚠️ ") .. (msg or ""), ok and Theme.Green or Theme.Red)
	end)
	shopRows[i] = { stroke = rowStroke, label = buyLabel, grad = buyGrad }
end

local function renderShop()
	local _, level = Formulas.GetThrowable(state.Throwable)
	for i, t in ipairs(Config.Throwables) do
		local r = shopRows[i]
		if i < level then
			r.label.Text = "✓ Superado"
			setButtonColors(r.grad, rgb(90, 90, 110), rgb(60, 60, 80))
			r.stroke.Color = Theme.Outline
		elseif i == level then
			r.label.Text = "✓ En uso"
			setButtonColors(r.grad, Theme.Green, rgb(30, 170, 90))
			r.stroke.Color = Theme.Green
		elseif i == level + 1 then
			r.label.Text = "💰 " .. A(t.cost)
			if state.Coins >= t.cost then
				setButtonColors(r.grad, Theme.Gold, rgb(255, 140, 40))
			else
				setButtonColors(r.grad, rgb(120, 100, 60), rgb(90, 70, 40))
			end
			r.stroke.Color = Theme.Gold
		else
			r.label.Text = "🔒 " .. A(t.cost)
			setButtonColors(r.grad, rgb(70, 70, 90), rgb(50, 50, 70))
			r.stroke.Color = Theme.Outline
		end
	end
end

-- ---------- REBIRTH ----------
local rebirthBody = createWindow("Rebirth")
local rbTitle = text({ Text = "", Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 6) }, rebirthBody)
local rbMult = text({ Text = "", RichText = true, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 54) }, rebirthBody)
local _, rbFill = progressBar({ Size = UDim2.new(1, -80, 0, 26), Position = UDim2.new(0, 40, 0, 106) }, rebirthBody,
	rgb(170, 100, 255))
local rbProgress = text({ Text = "", Size = UDim2.new(1, -80, 0, 22), Position = UDim2.new(0, 40, 0, 108), ZIndex = 3 }, rebirthBody)
text({ Text = "⚠️ Tus stats vuelven a 0.   ✅ Conservas mascotas, récord, biomas y monedas.", Font = Theme.Body,
	TextColor3 = Theme.Muted, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 148) }, rebirthBody)
local rbBtn, rbBtnLabel, rbGrad = colorButton("🔄 REBIRTH", rgb(170, 90, 255), rgb(110, 60, 230),
	{ Size = UDim2.fromOffset(280, 70), Position = UDim2.new(0.5, -140, 0, 196) }, rebirthBody)
rbBtn.Activated:Connect(function()
	local ok, msg = Remotes.Rebirth:InvokeServer()
	if ok then
		showToast("🔄 ¡REBIRTH! Ahora entrenas más rápido", rgb(170, 100, 255))
	else
		showToast("⚠️ " .. (msg or "Aún no puedes"), Theme.Red)
	end
end)

local function renderRebirth()
	local per = Config.Rebirth.MultPerRebirth
	local now = 1 + state.Rebirths * per
	local nxt = 1 + (state.Rebirths + 1) * per
	local total = state.Fuerza + state.Agilidad + state.Dureza
	local progress = math.clamp(total / state.RebirthCost, 0, 1)
	rbTitle.Text = "Rebirths: " .. state.Rebirths
	rbMult.Text = string.format("Entreno x%.1f  ➜  <font color='#7CFF9B'>x%.1f</font>", now, nxt)
	rbFill.Size = UDim2.fromScale(progress, 1)
	rbProgress.Text = string.format("%s / %s stats", A(total), A(state.RebirthCost))
	if progress >= 1 then
		setButtonColors(rbGrad, rgb(170, 90, 255), rgb(110, 60, 230))
		rbBtnLabel.Text = "🔄 REBIRTH"
	else
		setButtonColors(rbGrad, rgb(90, 80, 120), rgb(60, 55, 90))
		rbBtnLabel.Text = "🔒 " .. math.floor(progress * 100) .. "%"
	end
end

-- ---------- AUTO ----------
local autoBody = createWindow("Auto")
text({ Text = "🤖 Auto-Entrenar", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 4),
	TextXAlignment = Enum.TextXAlignment.Left }, autoBody)
text({ Text = "Elige qué stat entrena sola (más lento que clicar, pero sin manos)", Font = Theme.Body, TextColor3 = Theme.Muted,
	Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 36), TextXAlignment = Enum.TextXAlignment.Left }, autoBody)
local autoTrainButtons = {}
local autoOptions = { { key = nil }, { key = "Fuerza" }, { key = "Agilidad" }, { key = "Dureza" } }
for i, opt in ipairs(autoOptions) do
	local st = opt.key and Theme.Stats[opt.key]
	local _, _, g = colorButton(st and (st.icon .. " " .. opt.key) or "⛔ OFF", rgb(70, 70, 90), rgb(50, 50, 70), {
		Size = UDim2.fromOffset(130, 48), Position = UDim2.fromOffset((i - 1) * 140, 62) }, autoBody)
	local b = g.Parent
	autoTrainButtons[i] = { grad = g, key = opt.key }
	b.Activated:Connect(function()
		local ok, msg = Remotes.SetAuto:InvokeServer("Train", opt.key)
		if not ok and msg then
			showToast("💎 " .. msg, Theme.Gold)
		end
	end)
end

text({ Text = "🚀 Auto-Lanzar", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 138),
	TextXAlignment = Enum.TextXAlignment.Left }, autoBody)
text({ Text = "Lanza solo en cuanto termina la espera", Font = Theme.Body, TextColor3 = Theme.Muted,
	Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 170), TextXAlignment = Enum.TextXAlignment.Left }, autoBody)
local autoThrowBtn, autoThrowLabel, autoThrowGrad = colorButton("⛔ OFF", rgb(70, 70, 90), rgb(50, 50, 70), {
	Size = UDim2.fromOffset(200, 54), Position = UDim2.fromOffset(0, 196) }, autoBody)
autoThrowBtn.Activated:Connect(function()
	local ok, msg = Remotes.SetAuto:InvokeServer("Throw", not (state and state.AutoThrow))
	if not ok and msg then
		showToast("💎 " .. msg, Theme.Gold)
	end
end)

local function renderAuto()
	for _, b in ipairs(autoTrainButtons) do
		if state.AutoTrain == b.key then
			local st = b.key and Theme.Stats[b.key]
			setButtonColors(b.grad, st and st.a or Theme.Red, st and st.b or rgb(200, 40, 60))
		else
			setButtonColors(b.grad, rgb(70, 70, 90), rgb(50, 50, 70))
		end
	end
	if state.AutoThrow then
		autoThrowLabel.Text = "✅ ON"
		setButtonColors(autoThrowGrad, Theme.Green, rgb(30, 170, 90))
	else
		autoThrowLabel.Text = "⛔ OFF"
		setButtonColors(autoThrowGrad, rgb(70, 70, 90), rgb(50, 50, 70))
	end
end

-- =====================================================================
-- PINTAR ESTADO
-- =====================================================================
local function render()
	if not state then
		return
	end
	coinsText.Text = A(state.Coins)
	recordText.Text = A(state.BestHeight) .. " m"
	rebirthText.Text = tostring(state.Rebirths)

	local biome = Formulas.GetBiome(state.Biome)
	setIcon(biomeIcon, biome and biome.icon or "🌍")
	biomeText.Text = state.Biome == "Volcan" and "Volcán" or state.Biome
	for statName, label in pairs(statValue) do
		label.Text = A(state[statName])
	end

	heightChip.Text = "~" .. A(state.Height) .. " m"
	luckChip.Text = "x" .. string.format("%.2f", state.Luck)
	breakChip.Text = "x" .. string.format("%.2f", state.BreakFactor)
	currentCooldown = state.Cooldown

	local unlocked = {}
	for _, id in ipairs(state.Unlocked) do
		unlocked[id] = true
	end

	-- Puntos rojos del menú: algo que puedes hacer ya
	menuDots.Rebirth.Visible = (state.Fuerza + state.Agilidad + state.Dureza) >= state.RebirthCost
	menuDots.Tienda.Visible = state.NextThrowable ~= nil and state.Coins >= state.NextThrowable.cost
	local canMove = false
	for i, b in ipairs(Config.Biomes) do
		local nextBiome = Config.Biomes[i + 1]
		if b.id == state.Biome and nextBiome and unlocked[nextBiome.id] then
			canMove = true
		end
	end
	menuDots.Biomas.Visible = canMove

	renderPets()
	renderBiomes(unlocked)
	renderShop()
	renderRebirth()
	renderAuto()
end

Remotes.DataUpdated.OnClientEvent:Connect(function(snap)
	state = snap
	render()
end)

-- =====================================================================
-- ANIMACIÓN DEL LANZAMIENTO
-- =====================================================================
local function animateThrow(result)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local visualHeight = math.min(result.height, Config.Throw.VisualMaxStuds)
	local startPos = root.Position + Vector3.new(0, 3, 0) + root.CFrame.LookVector * 3
	local groundPos = startPos - Vector3.new(0, 5, 0)
	local rarityColor = Config.Rarities[result.pet.rarity].color

	local obj = make("Part", {
		Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2.4, 2),
		Color = Formulas.GetThrowable(result.throwable).color, Material = Enum.Material.SmoothPlastic,
		Anchored = true, CanCollide = false, Position = startPos,
	}, workspace)
	-- Brilla con el color de la rareza que va a salir (pista visual antes de romperse)
	make("Sparkles", { SparkleColor = rarityColor }, obj)

	local upTime = 0.4 + math.min(visualHeight / 150, 1.2)
	local up = TweenService:Create(obj, TweenInfo.new(upTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = startPos + Vector3.new(0, visualHeight, 0) })
	local down = TweenService:Create(obj, TweenInfo.new(upTime * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = groundPos })
	up:Play()
	up.Completed:Wait()
	down:Play()
	down.Completed:Wait()

	local boom = Instance.new("Explosion")
	boom.Position = obj.Position
	boom.BlastPressure = 0
	boom.DestroyJointRadiusPercent = 0
	boom.BlastRadius = math.min(4 * result.breakFactor, 30)
	boom.Parent = workspace
	obj:Destroy()
end

local function handleResult(result)
	nextThrowAt = os.clock() + result.cooldown
	currentCooldown = result.cooldown
	if result.auto then
		-- Auto-Lanzar: versión rápida (si no, la cinemática se repetiría sin parar)
		animateThrow(result)
		showPetCard(result)
	else
		-- Lanzamiento a mano: cinemática completa del vacío + anuncio de la mascota
		local ok, err = pcall(Cinematic.Play, result, gui)
		if not ok then
			warn("[Cinemática] " .. tostring(err))
			gui.Enabled = true
			workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
			showPetCard(result)
		end
	end
end

local function tryThrow()
	if throwing or os.clock() < nextThrowAt then
		return
	end
	throwing = true
	local result = Remotes.Throw:InvokeServer()
	if result and result.ok then
		handleResult(result)
	end
	throwing = false
end

throwBtn.Activated:Connect(tryThrow)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.F then
		task.spawn(tryThrow)
	end
end)
if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
	hint.Text = "Toca para lanzar"
end

Remotes.ThrowResult.OnClientEvent:Connect(function(result)
	task.spawn(handleResult, result)
end)

-- =====================================================================
-- BUCLES: cooldown del botón + aviso de zona de entrenamiento
-- =====================================================================
task.spawn(function()
	while true do
		local left = nextThrowAt - os.clock()
		if left > 0 then
			cdOverlay.Size = UDim2.fromScale(math.clamp(left / currentCooldown, 0, 1), 1)
			throwLabel.Text = string.format("⏳ %.1fs", left)
		else
			cdOverlay.Size = UDim2.fromScale(0, 1)
			throwLabel.Text = "🚀 LANZAR"
		end
		task.wait(0.05)
	end
end)

-- =====================================================================
-- ENTRENAMIENTO EN LA GRANJA
--   · Clic/toque en el mundo dentro de una zona  -> +1 (x rebirths/mascotas) de esa stat
--   · Fuera de las zonas no se farmea nada
--   · Aparato (tecla E en su cartel) -> te quedas haciendo la actividad, cada clic x1.3,
--     hasta que pulsas "Salir" (o Espacio)
-- =====================================================================
local LeaveActivity = Remotes:WaitForChild("LeaveActivity")
local CLICK_COOLDOWN = Config.TrainCooldown + 0.02 -- un pelín más que el servidor para no perder clics
local lastClick = 0
local lastWarn = 0

local function currentModel()
	local name = player:GetAttribute("Activity")
	if not name then
		return nil
	end
	local map = workspace:FindFirstChild("Map")
	local eq = map and map:FindFirstChild("Equipment")
	return eq and eq:FindFirstChild(name)
end

-- ¿Qué stat entrenaría ahora mismo un clic y con qué bonus?
local function trainingContext()
	local model = currentModel()
	if model then
		return model:GetAttribute("Stat"), Config.Training.EquipmentMult, model
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local stat = Formulas.ZoneAt(root.Position)
		if stat then
			return stat, 1, nil
		end
	end
	return nil, 0, nil
end

local function fmtGain(n)
	if n >= 1000 then
		return A(n)
	elseif math.abs(n - math.floor(n + 0.5)) < 0.05 then
		return tostring(math.floor(n + 0.5))
	end
	return string.format("%.1f", n)
end

-- "+1 💪" flotante donde has hecho clic
local function floatGain(statName, amount, screenPos)
	local st = Theme.Stats[statName]
	local lbl = text({
		Text = "+" .. fmtGain(amount) .. " " .. st.icon, TextColor3 = st.a,
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(110, 40), ZIndex = 30,
		Position = UDim2.fromOffset(screenPos.X + math.random(-12, 12), screenPos.Y),
	}, gui)
	lbl.TextStrokeTransparency = 0
	TweenService:Create(lbl, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = lbl.Position - UDim2.fromOffset(0, 70), TextTransparency = 1, TextStrokeTransparency = 1,
	}):Play()
	task.delay(0.75, function()
		lbl:Destroy()
	end)
end

-- ---------- Animación de cada repetición en el aparato (solo visual, local) ----------
local original = {} -- [part] = CFrame original (para que los tweens no se desplacen)
local function baseCF(part)
	original[part] = original[part] or part.CFrame
	return original[part]
end

local function pulse(part, offsetCF, time)
	local o = baseCF(part)
	local t = TweenService:Create(part, TweenInfo.new(time or 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out,
		0, true), { CFrame = o * offsetCF })
	t:Play()
end

local function partsNamed(model, name)
	local list = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == name then
			table.insert(list, d)
		end
	end
	return list
end

local splashEmitter = nil
local function doRep(model)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local spot = model:FindFirstChild("Spot")
	if not (root and spot) then
		return
	end
	local function rootTo(offset, time)
		local t = TweenService:Create(root, TweenInfo.new(time or 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out,
			0, true), { CFrame = spot.CFrame * offset })
		t:Play()
	end
	local kind = model:GetAttribute("Rep")
	if kind == "bob" then -- dominada: subes y bajas
		rootTo(CFrame.new(0, 1.4, 0), 0.14)
	elseif kind == "barbell" then -- press: la barra sube y baja
		for _, b in ipairs(partsNamed(model, "Barra")) do
			pulse(b, CFrame.new(0, 1.3, 0), 0.14)
		end
	elseif kind == "tire" then -- neumático: se levanta un poco
		for _, b in ipairs(partsNamed(model, "Neumatico")) do
			local o = baseCF(b)
			local t = TweenService:Create(b, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
				{ CFrame = CFrame.new(o.Position + Vector3.new(0, 1.6, 0)) * (o - o.Position) * CFrame.Angles(0, 0, math.rad(12)) })
			t:Play()
		end
		rootTo(CFrame.new(0, 0.6, -0.6), 0.16)
	elseif kind == "step" then -- cinta / escalera: zancada rápida
		rootTo(CFrame.new(0, 0.45, 0), 0.08)
	elseif kind == "breathe" then -- yoga / roca: respiración lenta
		rootTo(CFrame.new(0, 0.35, 0), 0.25)
	elseif kind == "splash" then -- cascada: salpicón de agua
		if not (splashEmitter and splashEmitter.Parent == spot) then
			splashEmitter = Instance.new("ParticleEmitter")
			splashEmitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			splashEmitter.Color = ColorSequence.new(rgb(180, 230, 255))
			splashEmitter.Size = NumberSequence.new(0.6, 0)
			splashEmitter.Speed = NumberRange.new(6, 12)
			splashEmitter.SpreadAngle = Vector2.new(60, 60)
			splashEmitter.Lifetime = NumberRange.new(0.4, 0.7)
			splashEmitter.Acceleration = Vector3.new(0, -30, 0)
			splashEmitter.Rate = 0
			splashEmitter.Parent = spot
		end
		splashEmitter:Emit(14)
		rootTo(CFrame.new(0, -0.25, 0), 0.1)
	elseif kind == "stick" then -- el Maestro te da con el bastón en el abdomen
		for _, b in ipairs(partsNamed(model, "Baston")) do
			pulse(b, CFrame.new(0, 0, -0.9) * CFrame.Angles(math.rad(-25), 0, 0), 0.1)
		end
		task.delay(0.08, function()
			if root.Parent then
				rootTo(CFrame.new(0, 0, 0.5), 0.08) -- encajas el golpe
			end
		end)
	elseif kind == "wobble" then -- tronco de golpes: se tambalea
		for _, b in ipairs(partsNamed(model, "Tronco")) do
			pulse(b, CFrame.Angles(math.rad(7), 0, 0), 0.12)
		end
		rootTo(CFrame.new(0, 0, -0.5), 0.08)
	end
end

-- ---------- Animación en bucle mientras estás en el aparato ----------
local ANIM_FOLDERS = { run = "run", climb = "climb", sit = "sit", idle = "idle" }
local activeTrack = nil

local function stopActivityVisuals()
	if activeTrack then
		activeTrack:Stop(0.2)
		activeTrack = nil
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = true
	end
end

local function startActivityVisuals(model)
	stopActivityVisuals()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	hum.AutoRotate = false
	-- Reutiliza las animaciones por defecto de Roblox (script "Animate" del personaje): valen para R6 y R15
	local folderName = ANIM_FOLDERS[model:GetAttribute("Anim")] or "idle"
	local animate = char:FindFirstChild("Animate")
	local folder = animate and animate:FindFirstChild(folderName)
	local anim = folder and folder:FindFirstChildOfClass("Animation")
	if anim then
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Action
			track:Play(0.2)
			activeTrack = track
		end
	end
end

-- ---------- Botón Salir ----------
local leaveBtn, leaveLabel = colorButton("🚪 Salir", rgb(255, 90, 90), rgb(200, 40, 80), {
	Size = UDim2.fromOffset(170, 52), Position = UDim2.new(0.5, -85, 0, -62), Visible = false,
}, bottom)
leaveLabel.Size = UDim2.new(1, -16, 0.6, 0)
leaveLabel.Position = UDim2.new(0, 8, 0.08, 0)
local leaveHint = text({ Text = "Espacio", Font = Theme.Body, TextColor3 = rgb(255, 230, 230), Size = UDim2.new(1, 0, 0.26, 0),
	Position = UDim2.new(0, 0, 0.7, 0) }, leaveBtn)
if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
	leaveHint.Text = "Toca para salir"
end

local function leave()
	if player:GetAttribute("Activity") then
		LeaveActivity:FireServer()
	end
end
leaveBtn.Activated:Connect(leave)

player:GetAttributeChangedSignal("Activity"):Connect(function()
	local model = currentModel()
	leaveBtn.Visible = model ~= nil
	if model then
		startActivityVisuals(model)
		showToast("✅ " .. tostring(model:GetAttribute("Label")) .. ": ¡haz clic para entrenar x"
			.. tostring(Config.Training.EquipmentMult) .. "!", Theme.Stats[model:GetAttribute("Stat")].a)
	else
		stopActivityVisuals()
	end
end)
player.CharacterAdded:Connect(function()
	activeTrack = nil
	leaveBtn.Visible = false
end)

-- ---------- Entrenar ----------
tryTrain = function(wantedStat, screenPos)
	if not gui.Enabled then
		return -- durante la cinemática no se entrena
	end
	local now = os.clock()
	if now - lastClick < CLICK_COOLDOWN then
		return
	end
	local stat, bonus, model = trainingContext()
	if not stat or (wantedStat and wantedStat ~= stat) then
		if now - lastWarn > 1.5 then
			lastWarn = now
			if wantedStat then
				local z = Config.Zones[wantedStat]
				showToast("📍 Ve a " .. z.name .. " para entrenar " .. wantedStat, Theme.Stats[wantedStat].a)
			else
				showToast("📍 Entra en una zona de entrenamiento para farmear", Theme.Gold)
			end
		end
		return
	end
	lastClick = now
	Remotes.Train:FireServer(stat)
	local mult = (state and state.TrainMult) or 1
	floatGain(stat, Config.Training.ClickGain * Config.Stats[stat].base * mult * bonus, screenPos)
	if model then
		doRep(model)
	end
end

-- Clic con ratón: al pulsar. Toque en móvil: solo si es un toque corto (no al girar la cámara).
local touchStart = {}
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		tryTrain(nil, Vector2.new(input.Position.X, input.Position.Y))
	elseif input.UserInputType == Enum.UserInputType.Touch then
		touchStart[input] = { t = os.clock(), p = input.Position }
	elseif input.KeyCode == Enum.KeyCode.Space then
		leave()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local s = touchStart[input]
	if not s then
		return
	end
	touchStart[input] = nil
	if os.clock() - s.t < 0.3 and (input.Position - s.p).Magnitude < 12 then
		tryTrain(nil, Vector2.new(input.Position.X, input.Position.Y))
	end
end)

-- =====================================================================
-- BUCLES: cooldown del botón + aviso de zona / aparato
-- =====================================================================
task.spawn(function()
	while true do
		local left = nextThrowAt - os.clock()
		if left > 0 then
			cdOverlay.Size = UDim2.fromScale(math.clamp(left / currentCooldown, 0, 1), 1)
			throwLabel.Text = string.format("⏳ %.1fs", left)
		else
			cdOverlay.Size = UDim2.fromScale(0, 1)
			throwLabel.Text = "🚀 LANZAR"
		end
		task.wait(0.05)
	end
end)

task.spawn(function()
	while true do
		local stat, bonus, model = trainingContext()
		local msg, color = nil, nil
		if stat then
			local st = Theme.Stats[stat]
			color = st.a
			if model then
				msg = string.format("%s %s · x%s por clic", st.icon, tostring(model:GetAttribute("Label")), tostring(bonus))
			else
				msg = string.format("%s %s · clic = +%s %s", st.icon, Config.Zones[stat].name,
					fmtGain(Config.Training.ClickGain * ((state and state.TrainMult) or 1)), stat)
			end
		end
		zoneToast.Visible = msg ~= nil and not leaveBtn.Visible
		if msg then
			zoneText.Text = msg
			zoneToast.BackgroundColor3 = color
		end
		-- La tarjeta de la stat que estás entrenando brilla
		for name, s in pairs(statStroke) do
			if name == stat then
				s.Color = Theme.Gold
				s.Thickness = 5
			else
				s.Color = Theme.Outline
				s.Thickness = 3
			end
		end
		task.wait(0.2)
	end
end)

-- =====================================================================
-- MAPA: puestos del Mercado y avisos del servidor
-- =====================================================================
-- Los puestos del Mercado llevan en su ProximityPrompt el atributo OpenWindow con el nombre de la ventana.
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local windowName = prompt:GetAttribute("OpenWindow")
	if windowName and windows[windowName] and currentWindow ~= windowName then
		openWindow(windowName)
	end
end)
Remotes:WaitForChild("Notify").OnClientEvent:Connect(function(msg)
	showToast(msg, rgb(90, 200, 110))
end)

-- =====================================================================
-- ARRANQUE
-- =====================================================================
while not workspace.CurrentCamera do
	task.wait()
end
updateScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
state = Remotes.GetData:InvokeServer()
render()
```
