-- LocalScript: StarterPlayer/StarterPlayerScripts/ClientUI
-- Interfaz v2: colorida, con iconos y animaciones. Pensada para jugadores de 9 a 16 años:
-- llamativa pero limpia (paneles oscuros + acentos de color vivos, texto con contorno, botones que "rebotan").
-- Toda la UI se crea por código; cambia colores y fuentes en la tabla Theme.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Cinematic = require(script.Parent:WaitForChild("ThrowCinematic"))

local player = Players.LocalPlayer
local state = nil
local Efectos = require(script.Parent:WaitForChild("Efectos"))
local throwing = false
local nextThrowAt = 0
local currentCooldown = 1
local A = Formulas.Abbrev

-- Ajustes del jugador (de momento solo en esta sesión)
local settings = {
	cinematic = "Raras", -- "Raras" (Épico o mejor) | "Siempre" | "Nunca"
	lowFx = false,
	music = true, -- v0.7: música ambiental (script Musica)
	sfx = true,   -- v0.7: efectos de sonido (Efectos.Sound)
}
local hudHidden = false

-- Números animados: el texto "cuenta" hasta el valor nuevo en vez de saltar
local counters = {} -- [label] = { cur, target, suffix }
local function setCounter(label, value, suffix)
	local c = counters[label]
	if not c then
		counters[label] = { cur = value, target = value, suffix = suffix or "" }
		label.Text = Formulas.Abbrev(value) .. (suffix or "")
		return
	end
	c.target = value
	c.suffix = suffix or ""
end
RunService.Heartbeat:Connect(function(dt)
	for label, c in pairs(counters) do
		if c.cur ~= c.target then
			c.cur += (c.target - c.cur) * math.min(1, dt * 12)
			if math.abs(c.target - c.cur) < 0.5 then
				c.cur = c.target
			end
			label.Text = Formulas.Abbrev(c.cur) .. c.suffix
		end
	end
end)

-- "+1.5" / "+12.3K": ganancia por clic legible
local function rateText(n)
	if n >= 1000 then
		return Formulas.Abbrev(n)
	end
	local s = string.format("%.1f", n)
	return (string.gsub(s, "%.0$", ""))
end
local HUD_ALPHA = 0.3 -- transparencia de los paneles del HUD (más alto = se ve más el mundo)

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
		Ajustes  = { icon = "⚙️", a = rgb(150, 160, 190), b = rgb(90, 100, 135) },
		Diario   = { icon = "🎁", a = rgb(255, 120, 120), b = rgb(255, 70, 160) },
		["Códigos"] = { icon = "🎟️", a = rgb(80, 200, 255), b = rgb(120, 90, 255) },
		["Más"]  = { icon = "➕", a = rgb(120, 130, 175), b = rgb(70, 80, 125) },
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

-- Miniatura 3D de la mascota en su fase (Mascotas3D.Modelos); si no hay modelo, el emoji.
local PetVisuals = require(ReplicatedStorage:WaitForChild("Mascotas3D"):WaitForChild("PetVisuals"))
local Modelos = require(ReplicatedStorage:WaitForChild("Mascotas3D"):WaitForChild("Modelos"))
local PetModels = ReplicatedStorage:WaitForChild("ModelosMascotas")
local function petThumb(name, stage, fallback, props, parent)
	local template = Modelos.Get(name, stage or 1)
	if not template then
		return icon(fallback, props, parent)
	end
	local vf = PetVisuals.Viewport(template, props, false)
	vf.Parent = parent
	return vf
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
	-- En móvil, un poco más grande que la regla general para que los botones se puedan tocar bien (v0.7)
	local minScale = (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) and 0.62 or 0.55
	local s = math.clamp(math.min(size.X / 1280, size.Y / 720), minScale, 1.25)
	for _, sc in ipairs(scalers) do
		sc.Scale = s
	end
end

-- =====================================================================
-- ARRIBA: monedas y rebirths a la izquierda, objetivo en el centro, reloj a la derecha.
-- (El récord va dentro de la barra de objetivo: menos cajas, misma información.)
-- =====================================================================
local topBar = scaled(make("Frame", {
	Position = UDim2.new(0, 10, 0, 6), Size = UDim2.fromOffset(300, 46), BackgroundTransparency = 1,
}, gui))
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
}, topBar)

local function pill(iconText, color, width, parent, order)
	local f = make("Frame", { Size = UDim2.fromOffset(width, 44), BackgroundColor3 = Theme.White, LayoutOrder = order or 0 }, parent)
	corner(f, 22)
	stroke(f, color, 3)
	make("UIGradient", { Color = ColorSequence.new(color:Lerp(Theme.Panel, 0.72), Theme.Panel),
		Transparency = NumberSequence.new(0.08, HUD_ALPHA), Rotation = 0 }, f)
	local circle = make("Frame", { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = color }, f)
	corner(circle, 19)
	stroke(circle, Theme.Outline, 2)
	local ic = icon(iconText, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1) }, circle)
	return text({ Text = "0", Size = UDim2.new(1, -54, 0.66, 0), Position = UDim2.new(0, 46, 0.17, 0),
		TextXAlignment = Enum.TextXAlignment.Left }, f), ic
end
local coinsText = pill("💰", Theme.Gold, 196, topBar, 1)
local rebirthText = pill("🔄", rgb(170, 100, 255), 92, topBar, 2)
local clockBar = scaled(make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6),
	Size = UDim2.fromOffset(124, 46), BackgroundTransparency = 1 }, gui))
local clockText, clockIcon = pill("☀️", rgb(70, 150, 235), 124, clockBar, 1) -- hora del juego + tiempo

-- =====================================================================
-- COLUMNA IZQUIERDA: bioma actual + tarjetas de stats (clic = entrenar)
-- =====================================================================
local leftCol = scaled(make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.47, 0),
	Size = UDim2.fromOffset(210, 400), BackgroundTransparency = 1,
}, gui))
make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, leftCol)

local biomeTag = make("Frame", { Size = UDim2.fromOffset(210, 34), BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = HUD_ALPHA, LayoutOrder = 0 }, leftCol)
corner(biomeTag, 12)
stroke(biomeTag, rgb(60, 200, 255), 2)
local biomeIcon = icon("🌿", { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(6, 4) }, biomeTag)
local biomeText = text({ Text = "Pradera", Size = UDim2.new(1, -46, 0.68, 0), Position = UDim2.new(0, 38, 0.16, 0),
	TextXAlignment = Enum.TextXAlignment.Left }, biomeTag)

local statValue = {}
local statRate = {} -- "+X/clic" en cada tarjeta
local statStroke = {}
local statCards = {} -- la de la zona en la que estás se agranda; las otras se quedan finas y semitransparentes
local tryTrain -- se define más abajo (entrenar = clic en el mundo o en la tarjeta)
for i, statName in ipairs({ "Fuerza", "Agilidad", "Dureza" }) do
	local st = Theme.Stats[statName]
	local card = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(210, 46),
		BackgroundColor3 = Theme.White, BackgroundTransparency = 0.4, LayoutOrder = i }, leftCol)
	corner(card, 16)
	statStroke[statName] = stroke(card, Theme.Outline, 3)
	gradient(card, st.a, st.b, 0)
	bouncy(card)
	local bubble = make("Frame", { Size = UDim2.new(0, 0, 0.76, 0), Position = UDim2.new(0, 7, 0.12, 0),
		BackgroundColor3 = Theme.White, BackgroundTransparency = 0.75 }, card)
	make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, bubble)
	corner(bubble, 22)
	icon(st.icon, { Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15) }, bubble)
	statRate[statName] = text({ Text = "", Font = Theme.Body, TextColor3 = Theme.White, TextTransparency = 0.1, Visible = false,
		Size = UDim2.new(0, 70, 0.24, 0), Position = UDim2.new(1, -116, 0.12, 0), TextXAlignment = Enum.TextXAlignment.Right }, card)
	text({ Text = statName, Size = UDim2.new(0, 70, 0.3, 0), Position = UDim2.new(0, 58, 0.1, 0),
		TextXAlignment = Enum.TextXAlignment.Left }, card)
	statValue[statName] = text({ Text = "0", Size = UDim2.new(0, 104, 0.48, 0), Position = UDim2.new(0, 58, 0.42, 0),
		TextXAlignment = Enum.TextXAlignment.Left }, card)
	local plus = make("Frame", { Size = UDim2.new(0, 0, 0.56, 0), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
		BackgroundColor3 = Theme.White }, card)
	make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, plus)
	corner(plus, 16)
	stroke(plus, Theme.Outline, 2)
	text({ Text = "+", TextColor3 = st.a, Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1),
		TextStrokeTransparency = 1 }, plus)
	statCards[statName] = card

	card.Activated:Connect(function()
		local ap = card.AbsolutePosition + card.AbsoluteSize / 2
		tryTrain(statName, Vector2.new(ap.X, ap.Y))
	end)
end

-- Registro de resultados (debajo de las stats): los lanzamientos normales salen aquí, pequeños y sin tapar
-- el centro de la pantalla. Solo los Legendarios o mejores sacan la tarjeta grande.
local feed = make("Frame", { Size = UDim2.fromOffset(210, 5 * 29), BackgroundTransparency = 1, LayoutOrder = 10 }, leftCol)
make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, feed)
local feedCount = 0
local FEED_MAX = 5
local function addFeed(msg, color)
	feedCount += 1
	local row = make("Frame", { Size = UDim2.fromOffset(210, 26), BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.35, LayoutOrder = -feedCount }, feed)
	corner(row, 11)
	local st = stroke(row, color or Theme.Muted, 2)
	local label = text({ Text = msg, RichText = true, Font = Theme.Body, Size = UDim2.new(1, -14, 0.78, 0),
		Position = UDim2.new(0, 7, 0.11, 0), TextXAlignment = Enum.TextXAlignment.Left }, row)
	-- Quitar los más viejos
	local rows = {}
	for _, c in ipairs(feed:GetChildren()) do
		if c:IsA("Frame") then
			table.insert(rows, c)
		end
	end
	table.sort(rows, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = FEED_MAX + 1, #rows do
		rows[i]:Destroy()
	end
	task.delay(6, function()
		if row.Parent then
			local info = TweenInfo.new(0.6)
			TweenService:Create(row, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			TweenService:Create(st, info, { Transparency = 1 }):Play()
			task.wait(0.65)
			row:Destroy()
		end
	end)
end

-- =====================================================================
-- MENÚ DERECHO: botones con icono
-- =====================================================================

local rightCol = scaled(make("Frame", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
	Size = UDim2.fromOffset(78, 4 * 86), BackgroundTransparency = 1,
}, gui))
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, rightCol)

local menuDots = {}
local windows = {}
local openWindow -- se define más abajo
local openEvoPanel, fillEvoPanel, evoPanel -- panel de evolución (se define con la ventana de Mascotas)
local renderPets -- se define más abajo (la ventana de Mascotas solo se pinta si está abierta)
local renderGoal, popNumber -- se definen más abajo
local renderDaily -- v0.7: ventana del premio diario (se define más abajo)
local lastCoins = nil
local settingsLoaded = false
local moreFlyout -- botones secundarios (Rebirth, Auto, Ajustes) que salen al pulsar "Más"

local function menuButton(name, size, parent, order)
	local m = Theme.Menu[name]
	local btn = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Theme.White, BackgroundTransparency = 0.05, LayoutOrder = order }, parent)
	corner(btn, 20)
	stroke(btn, Theme.Outline, 3)
	gradient(btn, m.a, m.b, 90)
	bouncy(btn)
	-- brillo arriba (aspecto de botón "gomoso")
	local gloss = make("Frame", { Size = UDim2.new(1, -10, 0.38, 0), Position = UDim2.fromOffset(5, 4), BackgroundColor3 = Theme.White,
		BackgroundTransparency = 0.78, BorderSizePixel = 0 }, btn)
	corner(gloss, 14)
	icon(m.icon, { Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.25, 0.08) }, btn)
	text({ Text = name, Size = UDim2.new(1, -6, 0.25, 0), Position = UDim2.new(0, 3, 0.7, 0) }, btn)
	-- Punto rojo de "tienes algo pendiente aquí"
	local dot = make("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -16, 0, -6),
		BackgroundColor3 = Theme.Red, Visible = false, ZIndex = 3 }, btn)
	corner(dot, 11)
	stroke(dot, Theme.White, 2)
	text({ Text = "!", Size = UDim2.fromScale(1, 1), ZIndex = 4 }, dot)
	menuDots[name] = dot
	btn.Activated:Connect(function()
		if name == "Más" then
			moreFlyout.Visible = not moreFlyout.Visible
			return
		end
		if moreFlyout then
			moreFlyout.Visible = false
		end
		openWindow(name)
	end)
	return btn
end

for i, name in ipairs({ "Mascotas", "Tienda", "Biomas" }) do
	menuButton(name, 78, rightCol, i)
end
local moreBtn = menuButton("Más", 78, rightCol, 4)
moreFlyout = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -10, 0.5, 0),
	Size = UDim2.fromOffset(5 * 66 + 4 * 8, 66), BackgroundTransparency = 1, Visible = false }, moreBtn)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, moreFlyout)
for i, name in ipairs({ "Diario", "Códigos", "Rebirth", "Auto", "Ajustes" }) do
	menuButton(name, 66, moreFlyout, i)
end

-- =====================================================================
-- ZONA INFERIOR: aviso de zona + chips de info + botón LANZAR con cooldown
-- =====================================================================
local bottom = scaled(make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(400, 146), BackgroundTransparency = 1,
}, gui))

local zoneToast = make("Frame", { Size = UDim2.fromOffset(300, 30), Position = UDim2.new(0.5, -150, 0, 0),
	BackgroundColor3 = rgb(255, 200, 50), BackgroundTransparency = 0.1, Visible = false }, bottom)
corner(zoneToast, 15)
stroke(zoneToast, Theme.Outline, 2)
local zoneText = text({ Text = "", Size = UDim2.new(1, -16, 0.75, 0), Position = UDim2.new(0, 8, 0.125, 0) }, zoneToast)

local chips = make("Frame", { Size = UDim2.fromOffset(340, 28), Position = UDim2.new(0.5, -170, 0, 38),
	BackgroundColor3 = Theme.Panel, BackgroundTransparency = HUD_ALPHA }, bottom)
corner(chips, 14)
stroke(chips, rgb(80, 200, 255), 2)
local infoChip = text({ Text = "-", Font = Theme.Body, Size = UDim2.new(1, -16, 0.7, 0), Position = UDim2.new(0, 8, 0.15, 0) }, chips)

local throwBtn, throwLabel = colorButton("🚀 LANZAR", Theme.Throw.a, Theme.Throw.b, {
	Size = UDim2.fromOffset(300, 70), Position = UDim2.new(0.5, -150, 1, -70),
}, bottom)
throwLabel.Size = UDim2.new(1, -24, 0.62, 0)
throwLabel.Position = UDim2.new(0, 12, 0.1, 0)
local hint = text({ Text = "Tecla F", Font = Theme.Body, TextColor3 = rgb(255, 235, 220), Size = UDim2.new(1, 0, 0.2, 0),
	Position = UDim2.new(0, 0, 0.74, 0) }, throwBtn)
throwBtn.ClipsDescendants = true
-- Brillo que cruza el botón cuando está listo
local throwShine = make("Frame", { Size = UDim2.new(0, 46, 1.6, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(-0.2, 0, 0.5, 0),
	Rotation = 20, BackgroundColor3 = Theme.White, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 3 }, throwBtn)
make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2),
	NumberSequenceKeypoint.new(1, 1) }) }, throwShine)
-- Capa de cooldown: se va vaciando mientras esperas
local cdOverlay = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.45,
	BorderSizePixel = 0, ZIndex = 2 }, throwBtn)
corner(cdOverlay, 12)

-- =====================================================================
-- AVISOS: toast pequeño y tarjeta de mascota conseguida
-- =====================================================================
local toast = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 100),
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

local petCard = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25),
	Size = UDim2.fromOffset(340, 190), BackgroundColor3 = Theme.White, Visible = false, ZIndex = 15 }, gui))
corner(petCard, 22)
stroke(petCard, Theme.Outline, 4)
local petCardGrad = gradient(petCard, Theme.Panel, Theme.PanelSoft, 90)
local petCardPop = make("UIScale", {}, petCard)
local petCardTitle = text({ Text = "¡NUEVA MASCOTA!", Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 10) }, petCard)
local petCardIcon = icon("🐰", { Size = UDim2.fromOffset(70, 70), Position = UDim2.new(0.5, -35, 0, 40) }, petCard)
local petCardThumb = nil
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
	petCardTitle.Text = rarity.tier >= 3 and ("✨ ¡" .. Formulas.Upper(rarity.label) .. "! ✨") or "¡NUEVA MASCOTA!"
	setIcon(petCardIcon, pet and pet.icon or "❔")
	if petCardThumb then
		petCardThumb:Destroy()
		petCardThumb = nil
	end
	local tpl = PetModels:FindFirstChild(result.pet.name)
	petCardIcon.Visible = tpl == nil
	if tpl then
		petCardThumb = PetVisuals.Viewport(tpl, { Size = UDim2.fromOffset(78, 78), Position = UDim2.new(0.5, -39, 0, 35) })
		petCardThumb.Parent = petCard
	end
	petCardName.Text = result.pet.name .. "  x" .. tostring(result.pet.mult)
	local info = string.format("📏 %s m  ·  💰 +%s", A(result.height), A(result.coins))
	if result.newRecord then
		info ..= "  ·  <font color='#FFD700'>¡RÉCORD!</font>"
	end
	if result.sold then
		info ..= string.format("  ·  <font color='#FF9A5A'>🎒 Lleno: vendida +%s</font>", A(result.sold.coins))
	elseif result.replaced then
		info ..= string.format("  ·  <font color='#FF9A5A'>🎒 Sustituye a %s (+%s)</font>", result.replaced.name, A(result.replaced.coins))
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
	local close = colorButton("X", Theme.Red, rgb(200, 40, 60), { Size = UDim2.fromOffset(42, 42),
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
	if name == "Mascotas" and state and state.Pets then
		renderPets()
	end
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

-- ---------- PANEL DE EVOLUCIÓN ----------
-- Cadena de las 3 fases (las que aún no tienes salen como silueta "???"), nivel y XP,
-- botón Alimentar (se come un duplicado) y botón Evolucionar (con su animación).
do -- bloque propio: sus variables no cuentan para el límite de 200 locales del script
local Evolucionar = require(script.Parent:WaitForChild("Evolucionar"))
evoPanel = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(560, 420), BackgroundColor3 = Theme.White, Visible = false, ZIndex = 30 }, gui))
corner(evoPanel, 22)
local evoStroke = stroke(evoPanel, Theme.Outline, 4)
gradient(evoPanel, Theme.Panel, Theme.PanelSoft, 90)
local evoTitle = text({ Text = "", Size = UDim2.new(1, -120, 0, 34), Position = UDim2.fromOffset(20, 12),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31 }, evoPanel)
local evoSub = text({ Text = "", Font = Theme.Body, TextColor3 = Theme.Muted, Size = UDim2.new(1, -120, 0, 18),
	Position = UDim2.fromOffset(20, 46), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31 }, evoPanel)
local evoClose = colorButton("X", Theme.Red, rgb(200, 40, 60), { Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -54, 0, 12), ZIndex = 31 }, evoPanel)
local evoChain = make("Frame", { Size = UDim2.new(1, -40, 0, 180), Position = UDim2.fromOffset(20, 74), BackgroundTransparency = 1, ZIndex = 31 }, evoPanel)
local evoLevel = text({ Text = "", Size = UDim2.new(0.6, 0, 0, 22), Position = UDim2.fromOffset(20, 264), ZIndex = 31,
	TextXAlignment = Enum.TextXAlignment.Left }, evoPanel)
local evoMult = text({ Text = "", TextColor3 = Theme.Gold, Size = UDim2.new(0.4, -40, 0, 22), Position = UDim2.new(0.6, 20, 0, 264),
	TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 31 }, evoPanel)
local _, evoXPFill = progressBar({ Size = UDim2.new(1, -40, 0, 14), Position = UDim2.fromOffset(20, 292), ZIndex = 31 }, evoPanel, rgb(120, 230, 255))
local evoFeed, evoFeedLabel, evoFeedGrad = colorButton("", rgb(255, 170, 60), rgb(230, 110, 40),
	{ Size = UDim2.new(0.5, -28, 0, 60), Position = UDim2.new(0, 20, 1, -96), ZIndex = 31 }, evoPanel)
local evoGo, evoGoLabel, evoGoGrad = colorButton("", rgb(80, 230, 200), rgb(30, 160, 200),
	{ Size = UDim2.new(0.5, -28, 0, 60), Position = UDim2.new(0.5, 8, 1, -96), ZIndex = 31 }, evoPanel)
local evoTip = text({ Text = "Gana XP equipada (entrenar y lanzar) o comiéndose duplicados", Font = Theme.Body, TextColor3 = Theme.Muted,
	Size = UDim2.new(1, -40, 0, 14), Position = UDim2.new(0, 20, 1, -26), ZIndex = 31 }, evoPanel)
local evoPetId = nil
local evoBusy = false
local evoKey = nil

local function findOwned(id)
	for _, owned in ipairs(state and state.Pets or {}) do
		if owned.id == id then
			return owned
		end
	end
end

local GREY_A, GREY_B = rgb(90, 90, 110), rgb(60, 60, 80)

fillEvoPanel = function()
	local owned = evoPetId and findOwned(evoPetId)
	if not owned then
		evoPanel.Visible = false
		return
	end
	local pet = Formulas.FindPet(owned.name)
	local rarity = pet and Config.Rarities[pet.rarity]
	local stage, lvl = Formulas.Stage(owned), Formulas.Level(owned)
	evoStroke.Color = stage >= 3 and Theme.Gold or (rarity and rarity.color) or Theme.Outline
	evoTitle.Text = string.rep("★", stage) .. "  " .. Formulas.DisplayName(owned)
	evoSub.Text = (rarity and rarity.label or "") .. "  ·  Fase " .. stage .. " de " .. Config.Evolution.MaxStage
	-- La cadena solo se redibuja si cambia la mascota o su fase
	local key = owned.id .. "#" .. stage
	if key ~= evoKey then
		evoKey = key
		for _, ch in ipairs(evoChain:GetChildren()) do
			ch:Destroy()
		end
		for s2 = 1, Config.Evolution.MaxStage do
			local slot = make("Frame", { Size = UDim2.new(1 / 3, -24, 1, 0), Position = UDim2.new((s2 - 1) / 3, 12, 0, 0),
				BackgroundColor3 = s2 == stage and rgb(40, 50, 90) or rgb(24, 26, 50), ZIndex = 31 }, evoChain)
			corner(slot, 16)
			stroke(slot, s2 == stage and Theme.Gold or Theme.Outline, s2 == stage and 3 or 2)
			local known = s2 <= stage
			local vf = petThumb(owned.name, s2, pet and pet.icon, { Size = UDim2.new(1, -10, 1, -34), Position = UDim2.fromOffset(5, 4), ZIndex = 32 }, slot)
			if vf:IsA("ViewportFrame") and not known then
				vf.ImageColor3 = Color3.new(0, 0, 0) -- silueta misteriosa: no sabes cómo será hasta evolucionar
			end
			text({ Text = known and Formulas.StageName(owned.name, s2) or "???", Size = UDim2.new(1, -8, 0, 22),
				Position = UDim2.new(0, 4, 1, -28), ZIndex = 32, TextColor3 = known and Theme.White or Theme.Muted }, slot)
			if s2 < Config.Evolution.MaxStage then
				text({ Text = "➜", Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -2, 0.5, -24), ZIndex = 33,
					TextColor3 = s2 < stage and Theme.Gold or Theme.Muted }, slot)
				text({ Text = "Nv " .. Config.Evolution.EvolveAt[s2], Font = Theme.Body, Size = UDim2.fromOffset(40, 14),
					Position = UDim2.new(1, -8, 0.5, 4), ZIndex = 33, TextColor3 = Theme.Muted }, slot)
			end
		end
	end
	local cap = Formulas.LevelCap(stage)
	local need = Formulas.XPToNext(lvl)
	if lvl >= cap then
		evoLevel.Text = "Nivel " .. lvl .. (Formulas.CanEvolve(owned) and "  ·  ¡LISTO!" or "  ·  MÁXIMO")
		evoXPFill.Size = UDim2.fromScale(1, 1)
	else
		evoLevel.Text = string.format("Nivel %d / %d   ·   %d / %d XP", lvl, cap, math.floor(owned.xp or 0), need)
		evoXPFill.Size = UDim2.fromScale(math.clamp((owned.xp or 0) / need, 0, 1), 1)
	end
	local mult = Formulas.OwnedPetMult(owned)
	if stage < Config.Evolution.MaxStage then
		evoMult.Text = string.format("x%.2f ➜ x%.2f", mult, Formulas.OwnedPetMult({ name = owned.name, stage = stage + 1, lvl = lvl }))
	else
		evoMult.Text = string.format("x%.2f", mult)
	end
	-- Duplicados que se puede comer (misma especie, sin equipar)
	local equipped = {}
	for _, id in ipairs(state.Equipped) do
		equipped[id] = true
	end
	local dupes = 0
	for _, o in ipairs(state.Pets) do
		if o.id ~= owned.id and o.name == owned.name and not equipped[o.id] then
			dupes += 1
		end
	end
	evoFeedLabel.Text = "🍖 Alimentar (" .. dupes .. ")"
	if dupes > 0 and lvl < cap then
		setButtonColors(evoFeedGrad, rgb(255, 170, 60), rgb(230, 110, 40))
	else
		setButtonColors(evoFeedGrad, GREY_A, GREY_B)
	end
	local cost = Formulas.EvolveCost(owned)
	if not cost then
		evoGoLabel.Text = "👑 Fase final"
		setButtonColors(evoGoGrad, Theme.Gold, rgb(255, 140, 40))
	elseif Formulas.CanEvolve(owned) then
		evoGoLabel.Text = "✨ EVOLUCIONAR  🪙" .. A(cost)
		if state.Coins >= cost then
			setButtonColors(evoGoGrad, rgb(80, 230, 200), rgb(30, 160, 200))
		else
			setButtonColors(evoGoGrad, GREY_A, GREY_B)
		end
	else
		evoGoLabel.Text = "🔒 Nivel " .. Config.Evolution.EvolveAt[stage]
		setButtonColors(evoGoGrad, GREY_A, GREY_B)
	end
end

openEvoPanel = function(id)
	evoPetId = id
	evoKey = nil
	evoPanel.Visible = true
	fillEvoPanel()
end

evoClose.Activated:Connect(function()
	evoPanel.Visible = false
	evoPetId = nil
end)

evoFeed.Activated:Connect(function()
	if not evoPetId or evoBusy then return end
	evoBusy = true
	local res = Remotes.FeedPet:InvokeServer(evoPetId)
	evoBusy = false
	if res and res.ok then
		showToast("🍖 " .. (res.msg or "") .. (res.canEvolve and "  ·  ¡Puede evolucionar!" or ""), rgb(255, 170, 60))
	else
		showToast("⚠️ " .. (res and res.msg or "No se pudo"), Theme.Red)
	end
end)

evoGo.Activated:Connect(function()
	if not evoPetId or evoBusy then return end
	evoBusy = true
	local res = Remotes.EvolvePet:InvokeServer(evoPetId)
	if res and res.ok then
		evoPanel.Visible = false
		Evolucionar.Play(res)
		addFeed("🧬 " .. res.from .. " ➜ " .. res.to, rgb(80, 230, 200))
		openEvoPanel(evoPetId)
	else
		showToast("⚠️ " .. (res and res.msg or "No se pudo"), Theme.Red)
	end
	evoBusy = false
end)
end -- fin del panel de evolución

local lastPetsKey = nil
local MODES = {
	Equipar     = { next = "Evolucionar", label = "Modo: Equipar",        a = rgb(60, 160, 255), b = rgb(40, 100, 230) },
	Evolucionar = { next = "Vender",      label = "🧬 Modo: Evolucionar", a = rgb(80, 230, 200), b = rgb(30, 160, 200),
		tip = "Toca una mascota para ver su evolución" },
	Vender      = { next = "Equipar",     label = "💰 Modo: Vender",      a = Theme.Red,         b = rgb(200, 40, 60),
		tip = "Toca una mascota sin equipar para venderla" },
}
renderPets = function()
	if currentWindow ~= "Mascotas" then
		return -- cerrada: se pintará al abrirla
	end
	local last = state.Pets[#state.Pets]
	local key = tostring(state.PetsVersion) .. "|" .. #state.Pets .. "|" .. (last and last.id or "") .. "|"
		.. table.concat(state.Equipped, ",") .. "|" .. petMode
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
	local full = #state.Pets >= Config.MaxInventory
	petsInfo.Text = string.format("🎒 %d/%d%s   ·   ✅ %d/%d equipadas", #state.Pets, Config.MaxInventory,
		full and " (lleno)" or "", #state.Equipped, Config.MaxEquippedPets)
	petsInfo.TextColor3 = #state.Pets >= Config.MaxInventory * 0.9 and rgb(255, 150, 90) or Theme.White

	for _, owned in ipairs(state.Pets) do
		local pet = Formulas.FindPet(owned.name)
		if pet then
			local rarity = Config.Rarities[pet.rarity]
			local mult = Formulas.OwnedPetMult(owned)
			local stage = Formulas.Stage(owned)
			local lvl = Formulas.Level(owned)
			local cell = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.White,
				LayoutOrder = -math.floor(mult * 100) }, petsGrid)
			corner(cell, 14)
			local edge = stage >= 3 and Theme.Gold or stage == 2 and rgb(90, 220, 255) or Theme.Outline
			stroke(cell, edge, stage >= 2 and 4 or 3)
			gradient(cell, rarity.color:Lerp(Theme.White, 0.2), rarity.color:Lerp(Theme.Panel, 0.5), 90)
			bouncy(cell)
			petThumb(owned.name, stage, pet.icon, { Size = UDim2.fromOffset(56, 56), Position = UDim2.new(0.5, -28, 0, 4) }, cell)
			text({ Text = string.rep("★", stage), TextColor3 = stage >= 3 and Theme.Gold or rgb(150, 235, 255),
				Size = UDim2.fromOffset(44, 16), Position = UDim2.fromOffset(4, 3), TextXAlignment = Enum.TextXAlignment.Left }, cell)
			text({ Text = Formulas.DisplayName(owned), Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 60) }, cell)
			text({ Text = "x" .. string.format("%.2f", mult), TextColor3 = stage >= 2 and Theme.Gold or Theme.White,
				Size = UDim2.new(1, -8, 0, 17), Position = UDim2.fromOffset(4, 78) }, cell)
			text({ Text = "Nv " .. lvl .. " · " .. rarity.label, Font = Theme.Body, TextColor3 = rgb(230, 230, 240), Size = UDim2.new(1, -8, 0, 13),
				Position = UDim2.fromOffset(4, 96) }, cell)
			local cap = Formulas.LevelCap(stage)
			local xpP = lvl >= cap and 1 or math.clamp((owned.xp or 0) / Formulas.XPToNext(lvl), 0, 1)
			local _, xpFill = progressBar({ Size = UDim2.new(1, -16, 0, 5), Position = UDim2.new(0, 8, 1, -9) }, cell, rgb(120, 230, 255))
			xpFill.Size = UDim2.fromScale(xpP, 1)
			if Formulas.CanEvolve(owned) then
				local up = make("Frame", { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(-6, -6),
					BackgroundColor3 = rgb(80, 230, 200), ZIndex = 3 }, cell)
				corner(up, 13)
				stroke(up, Theme.White, 2)
				text({ Text = "⬆", Size = UDim2.fromScale(1, 1), ZIndex = 4 }, up)
				local us = make("UIScale", {}, up)
				TweenService:Create(us, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.2 }):Play()
			end
			cell.Activated:Connect(function()
				if petMode == "Evolucionar" then
					openEvoPanel(owned.id)
				elseif petMode == "Vender" then
					local ok, msg = Remotes.SellPet:InvokeServer(owned.id)
					showToast((ok and "💰 " or "⚠️ ") .. (msg or ""), ok and Theme.Gold or Theme.Red)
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
	petMode = MODES[petMode].next
	local m = MODES[petMode]
	modeLabel.Text = m.label
	setButtonColors(modeGrad, m.a, m.b)
	if m.tip then
		showToast(m.tip, m.a)
	end
	if state and state.Pets then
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
			showToast("🌍 Viajando a " .. biome.icon .. " " .. (biome.id == "Volcan" and "Volcán" or biome.id), rgb(60, 200, 255))
			if currentWindow == "Biomas" then
				openWindow("Biomas") -- cierra la ventana: el servidor ya te ha llevado a la isla
			end
		elseif biome.id ~= (state and state.Biome) then
			showToast("🔒 Necesitas un récord de " .. A(biome.unlock) .. " m", Theme.Red)
		end
	end)
	biomeRows[biome.id] = { stroke = rowStroke, req = req, fill = barFill, label = goLabel, grad = goGrad }
end

-- Portal de Mundos de la granja: pulsar E o atravesar el velo abre esta ventana
do
	local PPS = game:GetService("ProximityPromptService")
	PPS.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "PortalMundos" and currentWindow ~= "Biomas" then
			openWindow("Biomas")
		end
	end)
	task.spawn(function()
		local hub = workspace:WaitForChild("Mundos", 60)
		hub = hub and hub:WaitForChild("PortalMundos", 30)
		local veil = hub and hub:WaitForChild("Velo", 10)
		if not veil then
			return
		end
		local last = 0
		veil.Touched:Connect(function(hit)
			local char = player.Character
			if char and hit:IsDescendantOf(char) and os.clock() - last > 3 and currentWindow ~= "Biomas" then
				last = os.clock()
				openWindow("Biomas")
			end
		end)
	end)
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
local shopList = make("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -30), Position = UDim2.fromOffset(0, 30), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y }, shopBody)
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
		if ok then
			Efectos.Confetti(50)
			Efectos.Sound("Record", 1.1, 0.8)
			Efectos.Banner("🎉 ¡NUEVO OBJETO!", msg, Theme.Gold, { hold = 1.4 })
		else
			showToast("⚠️ " .. (msg or ""), Theme.Red)
		end
	end)
	shopRows[i] = { stroke = rowStroke, label = buyLabel, grad = buyGrad }
end

-- Huevos de la tienda (Config.Eggs): se compran y se abren al momento con su animación (AbrirHuevo).
local AbrirHuevo = require(script.Parent:WaitForChild("AbrirHuevo"))
local eggRows = {}
local eggBusy = false
for eggKey, egg in pairs(Config.Eggs or {}) do
	local qColor = Config.Rarities.Quimera and Config.Rarities.Quimera.color or Theme.Gold
	local row = make("Frame", { Size = UDim2.new(1, -10, 0, 104), BackgroundColor3 = Theme.White, LayoutOrder = 0 }, shopList)
	corner(row, 12)
	stroke(row, qColor, 3)
	gradient(row, qColor:Lerp(Theme.Panel, 0.55), Theme.PanelSoft, 0)
	local eggTpl = ReplicatedStorage:WaitForChild("ModelosLanzables"):FindFirstChild(egg.label)
	if eggTpl then
		PetVisuals.Viewport(eggTpl, { Size = UDim2.fromOffset(70, 70), Position = UDim2.fromOffset(4, 17) }).Parent = row
	else
		icon(egg.icon, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(14, 30) }, row)
	end
	local maxMult = 0
	for _, pet in ipairs(egg.pets) do
		maxMult = math.max(maxMult, pet.mult)
	end
	text({ Text = egg.icon .. " " .. egg.label .. "  ·  hasta x" .. tostring(maxMult), Size = UDim2.fromOffset(300, 26),
		Position = UDim2.fromOffset(80, 6), TextXAlignment = Enum.TextXAlignment.Left }, row)
	local chances = Formulas.EggChances(egg)
	local odds = {}
	for i, pet in ipairs(egg.pets) do
		table.insert(odds, pet.name .. " " .. AbrirHuevo.ChanceText(chances[i]))
	end
	text({ Text = table.concat(odds, " · "), Font = Theme.Body, TextColor3 = qColor:Lerp(Theme.White, 0.4), TextScaled = false,
		TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Size = UDim2.new(1, -270, 0, 62), Position = UDim2.fromOffset(80, 36) }, row)
	local buy, buyLabel, buyGrad = colorButton("🥚 " .. A(egg.cost), Theme.Gold, rgb(255, 140, 40), { Size = UDim2.fromOffset(170, 46),
		Position = UDim2.new(1, -180, 0.5, -23) }, row)
	buy.Activated:Connect(function()
		if eggBusy then
			return
		end
		eggBusy = true
		local result = Remotes:WaitForChild("OpenEgg"):InvokeServer(eggKey)
		if result and result.ok then
			local r = Config.Rarities[result.pet.rarity]
			AbrirHuevo.Play(result)
			addFeed(string.format("%s <font color='#%s'>%s</font> x%s", egg.icon, r.color:ToHex(), result.pet.name, tostring(result.pet.mult)), r.color)
		else
			showToast("⚠️ " .. (result and result.msg or "No se pudo abrir"), Theme.Red)
		end
		eggBusy = false
	end)
	eggRows[eggKey] = { grad = buyGrad, cost = egg.cost }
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
	for _, er in pairs(eggRows) do
		if state.Coins >= er.cost then
			setButtonColors(er.grad, Theme.Gold, rgb(255, 140, 40))
		else
			setButtonColors(er.grad, rgb(120, 100, 60), rgb(90, 70, 40))
		end
	end
end

local renderRebirth
do -- bloque propio (límite de 200 locales)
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
		Efectos.Flash(rgb(170, 100, 255), 0.4, 0.7)
		Efectos.Shake(0.5)
		Efectos.Confetti(90)
		Efectos.Sound("Legendario", 0.9, 0.8)
		Efectos.Banner("🔄 ¡REBIRTH!", "Entreno x" .. string.format("%.1f", 1 + state.Rebirths * Config.Rebirth.MultPerRebirth) .. " para siempre",
			rgb(200, 140, 255), { rays = true })
	else
		showToast("⚠️ " .. (msg or "Aún no puedes"), Theme.Red)
	end
end)

renderRebirth = function()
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

end

local renderAuto
do -- bloque propio (límite de 200 locales)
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

renderAuto = function()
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

end

-- ---------- AJUSTES ----------
local settingsBody = createWindow("Ajustes")
local function settingRow(y, title, desc)
	text({ Text = title, Size = UDim2.new(0.55, 0, 0, 28), Position = UDim2.fromOffset(0, y),
		TextXAlignment = Enum.TextXAlignment.Left }, settingsBody)
	text({ Text = desc, Font = Theme.Body, TextColor3 = Theme.Muted, Size = UDim2.new(0.55, 0, 0, 16),
		Position = UDim2.fromOffset(0, y + 30), TextXAlignment = Enum.TextXAlignment.Left }, settingsBody)
	return colorButton("", rgb(70, 70, 90), rgb(50, 50, 70), { Size = UDim2.fromOffset(220, 48),
		Position = UDim2.new(1, -224, 0, y + 2) }, settingsBody)
end

local CINE = {
	Raras   = { next = "Siempre", label = "✨ Solo raras",  a = rgb(170, 90, 255), b = rgb(110, 60, 230) },
	Siempre = { next = "Nunca",   label = "🎬 Siempre",     a = Theme.Green,       b = rgb(30, 170, 90) },
	Nunca   = { next = "Raras",   label = "⛔ Nunca",       a = rgb(90, 90, 110),  b = rgb(60, 60, 80) },
}
local _, cineLabel, cineGrad = settingRow(0, "🎬 Cinemática al lanzar", "Solo raras = Épico o mejor; el resto sin cortar el farmeo")
local function paintCine()
	local c = CINE[settings.cinematic]
	cineLabel.Text = c.label
	setButtonColors(cineGrad, c.a, c.b)
end
cineGrad.Parent.Activated:Connect(function()
	settings.cinematic = CINE[settings.cinematic].next
	paintCine()
	Remotes.SaveSettings:FireServer(settings)
end)
paintCine()

local _, fxLabel, fxGrad = settingRow(66, "🌦️ Efectos del cielo", "Bajos = menos lluvia, sin brillo ni rayos (móviles)")
local function paintFx()
	fxLabel.Text = settings.lowFx and "🔋 Bajos" or "✨ Altos"
	if settings.lowFx then
		setButtonColors(fxGrad, rgb(90, 90, 110), rgb(60, 60, 80))
	else
		setButtonColors(fxGrad, rgb(60, 200, 255), rgb(40, 120, 255))
	end
	Lighting:SetAttribute("EfectosBajos", settings.lowFx)
	Efectos.Low = settings.lowFx
end
fxGrad.Parent.Activated:Connect(function()
	settings.lowFx = not settings.lowFx
	paintFx()
	Remotes.SaveSettings:FireServer(settings)
end)
paintFx()

local _, hideLabel, hideGrad = settingRow(264, "👁️ Ocultar interfaz", "Para ver el cielo o grabar. Tecla H o el ojo para volver")
hideLabel.Text = "👁️ Ocultar"
setButtonColors(hideGrad, rgb(255, 160, 70), rgb(230, 100, 50))

local skyInfo = text({ Text = "", Font = Theme.Body, TextColor3 = Theme.Muted, Size = UDim2.new(1, 0, 0, 20),
	Position = UDim2.fromOffset(0, 326) }, settingsBody)

-- v0.7: música y efectos de sonido (se guardan con tus datos)
do
	local function toggleRow(y, title, desc, key, onLabel, offLabel, apply)
		local btn, label, grad = settingRow(y, title, desc)
		local function paint()
			label.Text = settings[key] and onLabel or offLabel
			if settings[key] then
				setButtonColors(grad, Theme.Green, rgb(30, 170, 90))
			else
				setButtonColors(grad, rgb(90, 90, 110), rgb(60, 60, 80))
			end
			apply(settings[key])
		end
		btn.Activated:Connect(function()
			settings[key] = not settings[key]
			paint()
			Remotes.SaveSettings:FireServer(settings)
		end)
		paint()
		return paint
	end
	local paintMusic = toggleRow(132, "🎵 Música", "Una canción distinta en cada zona y en cada isla", "music",
		"🎵 Sí", "🔇 No", function(on)
			SoundService:SetAttribute("MusicaOn", on)
		end)
	local paintSfx = toggleRow(198, "🔊 Efectos de sonido", "Monedas, rarezas, récords...", "sfx",
		"🔊 Sí", "🔇 No", function(on)
			SoundService:SetAttribute("SonidosOn", on)
		end)
	-- applySnapshot llama a esto cuando llegan los ajustes guardados
	windows.Ajustes.repaintSound = function()
		paintMusic()
		paintSfx()
	end
end

-- Botón flotante para volver a mostrar el HUD (en móvil no hay tecla H)
local showGui = make("ScreenGui", { Name = "MostrarHUD", ResetOnSpawn = false, Enabled = false },
	player:WaitForChild("PlayerGui"))
local showBtn = make("TextButton", { Text = "👁️", Font = Theme.Title, TextScaled = true, TextColor3 = Theme.White,
	BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.4, AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.new(0, 10, 0, 56), Size = UDim2.fromOffset(46, 46) }, showGui)
corner(showBtn, 23)

local function setHudHidden(hidden)
	hudHidden = hidden
	if not Lighting:GetAttribute("Cinematica") then
		gui.Enabled = not hidden
	end
	showGui.Enabled = hidden
	if hidden then
		openWindow(nil)
	end
end
hideGrad.Parent.Activated:Connect(function()
	setHudHidden(true)
end)
showBtn.Activated:Connect(function()
	setHudHidden(false)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.H then
		setHudHidden(not hudHidden)
	end
end)

-- ---------- PREMIO DIARIO (v0.7) ----------
-- 7 días seguidos; el 7º trae un Huevo Quimera. Se abre solo al entrar si hay premio, y el menú "Más" lleva
-- un punto rojo mientras esté sin recoger.
do
	local body = createWindow("Diario")
	local streakText = text({ Text = "", Font = Theme.Body, Size = UDim2.new(1, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left }, body)
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 170), Position = UDim2.fromOffset(0, 34), BackgroundTransparency = 1 }, body)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local cards = {}
	for i, reward in ipairs(Config.DailyRewards) do
		local card = make("Frame", { Size = UDim2.fromOffset(72, 160), BackgroundColor3 = Theme.PanelSoft, LayoutOrder = i }, row)
		corner(card, 14)
		local st = stroke(card, Theme.Outline, 3)
		text({ Text = "Día " .. i, Size = UDim2.new(1, -8, 0, 22), Position = UDim2.fromOffset(4, 6) }, card)
		icon(reward.egg and "🥚" or "💰", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(0.5, -20, 0, 34) }, card)
		local amount = text({ Text = "", Font = Theme.Body, TextColor3 = Theme.Gold, Size = UDim2.new(1, -8, 0, 18),
			Position = UDim2.fromOffset(4, 82) }, card)
		text({ Text = reward.egg and "+ Huevo" or "", Font = Theme.Body, TextColor3 = rgb(40, 230, 170),
			Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 104) }, card)
		local check = text({ Text = "✅", Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 126), Visible = false }, card)
		cards[i] = { frame = card, stroke = st, amount = amount, check = check, reward = reward }
	end
	local claimBtn, claimLabel, claimGrad = colorButton("🎁 ¡Recoger!", Theme.Green, rgb(30, 170, 90),
		{ Size = UDim2.fromOffset(260, 56), Position = UDim2.new(0.5, -130, 1, -100) }, body)
	local tip = text({ Text = "Entra cada día para no perder la racha. Se renueva a medianoche (hora UTC).", Font = Theme.Body,
		TextColor3 = Theme.Muted, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 1, -30) }, body)
	tip.TextScaled = true

	-- Monedas que daría ahora el premio de un día (las mismas cuentas que el servidor)
	local function coinsFor(reward)
		local perThrow = Formulas.Coins(Formulas.ThrowScore(state.Height or 0, state.BreakFactor or 1))
		return (reward.coins or 0) + (reward.throws or 0) * perThrow
	end

	local busy = false
	local autoOpened = false
	renderDaily = function()
		if not state or state.DailyNext == nil then
			return
		end
		local today = state.DailyNext
		for i, c in ipairs(cards) do
			c.amount.Text = A(coinsFor(c.reward))
			local done = i < today or (i == today and not state.DailyReady)
			c.check.Visible = done
			c.frame.BackgroundColor3 = done and rgb(40, 90, 70) or Theme.PanelSoft
			c.stroke.Color = (i == today) and Theme.Gold or Theme.Outline
			c.stroke.Thickness = (i == today) and 4 or 3
		end
		if state.DailyReady then
			streakText.Text = string.format("🔥 Toca el día %d de %d", today, #cards)
			claimLabel.Text = "🎁 ¡Recoger!"
			setButtonColors(claimGrad, Theme.Green, rgb(30, 170, 90))
		else
			streakText.Text = string.format("🔥 Racha: %d día%s. ¡Vuelve mañana!", today, today == 1 and "" or "s")
			claimLabel.Text = "✅ Recogido hoy"
			setButtonColors(claimGrad, rgb(90, 90, 110), rgb(60, 60, 80))
		end
		-- La primera vez que hay premio en esta sesión, se abre la ventana sola (pero no encima del tutorial)
		if state.DailyReady and not autoOpened and state.TutorialDone then
			autoOpened = true
			task.delay(2, function()
				if currentWindow == nil and not Lighting:GetAttribute("Cinematica") then
					openWindow("Diario")
				end
			end)
		end
	end

	claimBtn.Activated:Connect(function()
		if busy or not (state and state.DailyReady) then
			return
		end
		busy = true
		local result = Remotes:WaitForChild("ClaimDaily"):InvokeServer()
		if result and result.ok then
			Efectos.Sound("Record", 1, 0.8)
			Efectos.Confetti(60)
			Efectos.Banner("🎁 ¡PREMIO DEL DÍA " .. result.day .. "!", "+" .. A(result.coins) .. " monedas", Theme.Gold, { hold = 1.6 })
			addFeed("🎁 Premio diario: 💰" .. A(result.coins), Theme.Gold)
			if result.egg and result.egg.ok then
				openWindow(nil)
				AbrirHuevo.Play(result.egg)
			end
		else
			showToast("⚠️ " .. (result and result.msg or "No se pudo recoger"), Theme.Red)
		end
		busy = false
	end)
end

-- ---------- CÓDIGOS (v0.7) ----------
-- El texto solo se compara con Config.Codigos en el servidor; nadie más lo ve.
do
	local body = createWindow("Códigos")
	text({ Text = "¿Tienes un código? Escríbelo aquí", Size = UDim2.new(1, 0, 0, 30) }, body)
	text({ Text = "Los códigos nuevos se anuncian en la descripción del juego y en el grupo.", Font = Theme.Body,
		TextColor3 = Theme.Muted, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 34) }, body)
	local box = make("TextBox", { Text = "", PlaceholderText = "CÓDIGO", ClearTextOnFocus = false, Font = Theme.Title,
		TextScaled = true, TextColor3 = Theme.White, PlaceholderColor3 = Theme.Muted, BackgroundColor3 = Theme.PanelSoft,
		Size = UDim2.new(0.8, 0, 0, 60), Position = UDim2.new(0.1, 0, 0, 80) }, body)
	corner(box, 14)
	stroke(box, rgb(80, 200, 255), 3)
	padding(box, 10)
	local redeem = colorButton("🎟️ Canjear", rgb(80, 200, 255), rgb(120, 90, 255),
		{ Size = UDim2.fromOffset(240, 56), Position = UDim2.new(0.5, -120, 0, 166) }, body)
	local busy = false
	redeem.Activated:Connect(function()
		if busy or box.Text == "" then
			return
		end
		busy = true
		local result = Remotes:WaitForChild("RedeemCode"):InvokeServer(box.Text)
		if result and result.ok then
			box.Text = ""
			Efectos.Sound("Record", 1.1, 0.7)
			Efectos.Confetti(40)
			showToast("🎉 " .. result.msg, Theme.Green)
			if result.egg and result.egg.ok then
				openWindow(nil)
				AbrirHuevo.Play(result.egg)
			end
		else
			showToast("⚠️ " .. (result and result.msg or "No se pudo canjear"), Theme.Red)
		end
		busy = false
	end)
end

-- Reloj y tiempo (los calcula el script Ambiente)
local WEATHER_NAME = { Despejado = "Despejado", Nublado = "Nublado", Lluvia = "Lluvia", Tormenta = "Tormenta",
	Niebla = "Niebla" }
task.spawn(function()
	while true do
		local clock = Lighting.ClockTime
		local h = math.floor(clock)
		local m = math.floor((clock - h) * 60 / 10) * 10
		local weather = Lighting:GetAttribute("Tiempo") or "Despejado"
		local ic = Lighting:GetAttribute("TiempoIcono") or "☀️"
		local isNight = clock < 6 or clock >= 19.5
		if isNight and weather == "Despejado" then
			ic = "🌙"
		end
		if not Lighting:GetAttribute("Cinematica") then
			clockText.Text = string.format("%02d:%02d", h, m)
			setIcon(clockIcon, ic)
			skyInfo.Text = string.format("🕐 %02d:%02d  ·  %s %s  ·  un día dura %d min", h, m, ic,
				WEATHER_NAME[weather] or weather, math.floor(Config.Ambiente.DayLength / 60))
		end
		task.wait(0.5)
	end
end)

-- ---------- BARRA DE OBJETIVO (debajo de la barra de arriba) ----------
-- Te dice siempre qué te falta para el siguiente bioma, sin abrir ningún menú.
local goalBar = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(440, 34), BackgroundColor3 = Theme.Panel, BackgroundTransparency = HUD_ALPHA }, gui))
corner(goalBar, 17)
local goalStroke = stroke(goalBar, rgb(60, 200, 255), 2)
local goalFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = rgb(60, 200, 255),
	BackgroundTransparency = 0.35, BorderSizePixel = 0 }, goalBar)
corner(goalFill, 17)
make("UIGradient", { Color = ColorSequence.new(Theme.White, rgb(200, 200, 200)), Rotation = 90 }, goalFill)
local goalText = text({ Text = "", Font = Theme.Body, Size = UDim2.new(1, -20, 0.72, 0), Position = UDim2.new(0, 10, 0.14, 0),
	ZIndex = 2 }, goalBar)

function renderGoal()
	local nextBiome = nil
	for _, b in ipairs(Config.Biomes) do
		if state.BestHeight < b.unlock then
			nextBiome = b
			break
		end
	end
	if nextBiome then
		local p = math.clamp(state.BestHeight / nextBiome.unlock, 0, 1)
		TweenService:Create(goalFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.max(p, 0.03), 1) }):Play()
		goalText.Text = string.format("🏆 %s m  ➜  %s %s a %s m  (%d%%)", A(state.BestHeight), nextBiome.icon,
			nextBiome.id == "Volcan" and "Volcán" or nextBiome.id, A(nextBiome.unlock), math.floor(p * 100))
		goalStroke.Color = rgb(60, 200, 255)
		goalFill.BackgroundColor3 = rgb(60, 200, 255)
	else
		goalFill.Size = UDim2.fromScale(1, 1)
		goalText.Text = "🏆 ¡Todos los biomas desbloqueados!  ·  Récord: " .. A(state.BestHeight) .. " m"
		goalStroke.Color = Theme.Gold
		goalFill.BackgroundColor3 = Theme.Gold
	end
end

-- "+N" que sube y se desvanece junto a un panel (monedas)
function popNumber(parent, msg, color)
	-- Sale por debajo del panel y baja un poco mientras se desvanece (arriba no hay sitio: es el borde de la pantalla)
	local l = text({ Text = msg, TextColor3 = color, AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(90, 20),
		Position = UDim2.new(1, -6, 1, 2), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, parent)
	TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(1, -6, 1, 24), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.95, function()
		l:Destroy()
	end)
end

-- =====================================================================
-- PINTAR ESTADO
-- =====================================================================
local function render()
	if not state then
		return
	end
	if lastCoins and state.Coins > lastCoins then
		popNumber(coinsText.Parent, "+" .. A(state.Coins - lastCoins), Theme.Gold)
	end
	lastCoins = state.Coins
	setCounter(coinsText, state.Coins)
	rebirthText.Text = tostring(state.Rebirths)
	renderGoal()

	local biome = Formulas.GetBiome(state.Biome)
	setIcon(biomeIcon, biome and biome.icon or "🌍")
	biomeText.Text = state.Biome == "Volcan" and "Volcán" or state.Biome
	for statName, label in pairs(statValue) do
		setCounter(label, state[statName])
		statRate[statName].Text = "+" .. rateText(Config.Training.ClickGain * Config.Stats[statName].base * state.TrainMult) .. "/clic"
	end

	infoChip.Text = string.format("📏 ~%s m    🍀 x%.2f    💥 x%.2f", A(state.Height), state.Luck, state.BreakFactor)
	if (state.FriendBoost or 0) > 0 then
		infoChip.Text ..= string.format("    👥 +%d%%", math.floor(state.FriendBoost * 100 + 0.5)) -- jugando con amigos (v0.7)
	end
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
	menuDots.Diario.Visible = state.DailyReady == true
	menuDots["Más"].Visible = menuDots.Rebirth.Visible or menuDots.Diario.Visible

	renderPets()
	if evoPanel.Visible then
		fillEvoPanel()
	end
	renderBiomes(unlocked)
	renderShop()
	renderRebirth()
	renderAuto()
	renderDaily()
end

-- El servidor solo manda la lista de mascotas cuando cambia; si no viene, conservamos la que ya tenemos.
local function applySnapshot(snap)
	if not snap then
		return
	end
	if snap.Pets == nil then
		if state and state.Pets then
			snap.Pets = state.Pets
		else
			-- Aún no tenemos la lista: pedimos el estado completo.
			snap = Remotes.GetData:InvokeServer()
			if not snap then
				return
			end
		end
	end
	-- Nivel y XP de las equipadas: llegan en cada envío aunque la lista no cambie
	if snap.EquippedXP and snap.Pets then
		for _, owned in ipairs(snap.Pets) do
			local x = snap.EquippedXP[owned.id]
			if x then
				owned.lvl, owned.xp = x[1], x[2]
			end
		end
	end
	state = snap
	if not settingsLoaded and snap.Settings then
		settingsLoaded = true
		settings.cinematic = snap.Settings.cinematic or settings.cinematic
		settings.lowFx = snap.Settings.lowFx == true
		settings.music = snap.Settings.music ~= false
		settings.sfx = snap.Settings.sfx ~= false
		paintCine()
		paintFx()
		windows.Ajustes.repaintSound()
	end
	render()
end

Remotes.DataUpdated.OnClientEvent:Connect(applySnapshot)

-- Anuncio de Míticos y Secretos (de cualquier jugador del servidor)
Remotes:WaitForChild("Announce").OnClientEvent:Connect(function(data)
	Efectos.Announce(data)
end)

-- Una mascota equipada sube de nivel
Remotes:WaitForChild("PetLevelUp").OnClientEvent:Connect(function(ups)
	for _, u in ipairs(ups) do
		Efectos.Sound("Nivel", 1 + math.min(u.lvl, 30) / 40, 0.8)
		if u.canEvolve then
			Efectos.Banner("🧬 ¡PUEDE EVOLUCIONAR!", u.name .. " · Mascotas ➜ Evolucionar", rgb(80, 230, 200), { hold = 1.6, y = 0.24 })
			Efectos.Confetti(30)
			addFeed("🧬 " .. u.name .. " ¡lista para evolucionar!", rgb(80, 230, 200))
		else
			addFeed("⬆️ " .. u.name .. " sube a nivel " .. u.lvl, rgb(120, 230, 255))
		end
	end
end)

-- =====================================================================
-- ANIMACIÓN DEL LANZAMIENTO
-- =====================================================================
-- Estallido al caer: chispas y un anillo del color de la rareza (pequeño, no tapa la pantalla)
local function burst(pos, color, breakFactor, tier)
	local holder = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Transparency = 1, Size = Vector3.new(1, 1, 1), Position = pos + Vector3.new(0, 0.5, 0) }, workspace)
	local sparks = make("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(color),
		LightEmission = 1, Speed = NumberRange.new(10, 22), Lifetime = NumberRange.new(0.4, 0.8),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -30, 0), Rate = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
	}, holder)
	sparks:Emit(18 + tier * 10)
	local light = make("PointLight", { Color = color, Range = 14, Brightness = 3, Shadows = false }, holder)
	TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	local radius = math.clamp(3 * breakFactor, 3, 12)
	local ring = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.2,
		Size = Vector3.new(0.15, 1, 1), CFrame = CFrame.new(pos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)) }, workspace)
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.15, radius * 2, radius * 2), Transparency = 1 }):Play()
	task.delay(1.2, function()
		holder:Destroy()
		ring:Destroy()
	end)
end

-- Lanzamiento rápido: el objeto sube y cae unos metros DELANTE de ti (antes caía encima y una explosión tapaba todo)
local function animateThrow(result)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local visualHeight = math.min(result.height, Config.Throw.VisualMaxStuds)
	local look = root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
	local startPos = root.Position + Vector3.new(0, 2, 0) + look * 2
	local landPos = root.Position - Vector3.new(0, 3, 0) + look * 16
	local peak = (startPos + landPos) / 2 + Vector3.new(0, visualHeight, 0)
	local rarity = Config.Rarities[result.pet.rarity]
	local rarityColor = rarity.color
	if result.pet.rarity == "Secreto" then
		rarityColor = rgb(255, 255, 255)
	end

	local obj = make("Part", {
		Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2.4, 2),
		Color = Formulas.GetThrowable(result.throwable).color, Material = Enum.Material.SmoothPlastic,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Position = startPos,
	}, workspace)
	-- Brilla con el color de la rareza que va a salir (pista visual antes de romperse)
	make("Sparkles", { SparkleColor = rarityColor }, obj)

	local upTime = 0.35 + math.min(visualHeight / 150, 1.1)
	local up = TweenService:Create(obj, TweenInfo.new(upTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = peak })
	local down = TweenService:Create(obj, TweenInfo.new(upTime * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = landPos + Vector3.new(0, 1, 0) })
	up:Play()
	up.Completed:Wait()
	down:Play()
	down.Completed:Wait()
	obj:Destroy()
	burst(landPos, rarityColor, result.breakFactor or 1, rarity.tier)
end

-- Línea del registro lateral para un lanzamiento
local function throwFeed(result)
	local pet = Formulas.FindPet(result.pet.name)
	local rarity = Config.Rarities[result.pet.rarity]
	local hex = result.pet.rarity == "Secreto" and "FFFFFF" or rarity.color:ToHex()
	local msg = string.format("%s <font color='#%s'>%s</font> · 💰%s", pet and pet.icon or "❔", hex, result.pet.name,
		A(result.coins))
	if result.newRecord then
		msg ..= " · 🏆"
	end
	if result.sold then
		msg ..= " · <font color='#FF9A5A'>vendida</font>"
	elseif result.replaced then
		msg ..= " · <font color='#FF9A5A'>sustituye</font>"
	end
	addFeed(msg, rarity.color)
end

-- Celebraciones comunes a los dos tipos de lanzamiento: monedas volando, récord y bioma nuevo
local lastRecordBanner = 0
local function celebrate(result, tier)
	local cam = workspace.CurrentCamera
	local from = cam and Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.62) or Vector2.new(640, 440)
	local n = math.clamp(math.floor(math.log10(result.coins + 1) * 3) + 2, 3, 12)
	Efectos.FlyCoins(from, coinsText.Parent, n)
	for _, id in ipairs(result.newUnlocks) do
		local biome = Formulas.GetBiome(id)
		Efectos.Confetti(90)
		Efectos.Sound("Record", 1, 1)
		Efectos.Banner("🔓 ¡NUEVO BIOMA!", (biome and biome.icon or "") .. " " .. (id == "Volcan" and "Volcán" or id),
			rgb(60, 200, 255), { rays = true, hold = 2.2 })
	end
	if result.newRecord and #result.newUnlocks == 0 and tier < 3 and not result.auto and os.clock() - lastRecordBanner > 8 then
		lastRecordBanner = os.clock()
		Efectos.Sound("Record", 1.2, 0.6)
		Efectos.Confetti(25)
		Efectos.Banner("🏆 ¡NUEVO RÉCORD!", A(result.height) .. " m", Theme.Gold, { hold = 1.2, y = 0.24 })
	end
	if result.newRecord then
		Efectos.Punch(goalBar:FindFirstChildOfClass("TextLabel"), 1.25)
	end
end

local function handleResult(result)
	nextThrowAt = os.clock() + result.cooldown
	currentCooldown = result.cooldown
	local tier = Config.Rarities[result.pet.rarity].tier
	local useCinematic = not result.auto
		and (settings.cinematic == "Siempre" or (settings.cinematic == "Raras" and tier >= 2))
	if useCinematic then
		-- Cinemática completa del vacío + anuncio de la mascota
		local ok, err = pcall(Cinematic.Play, result, gui)
		if not ok then
			warn("[Cinemática] " .. tostring(err))
			Lighting:SetAttribute("Cinematica", nil)
			workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
			showPetCard(result)
		end
		gui.Enabled = not hudHidden
		throwFeed(result)
		celebrate(result, tier)
	else
		-- Versión rápida: no te saca de la granja. Solo Legendario o mejor saca la tarjeta grande.
		task.spawn(animateThrow, result)
		task.wait(0.5)
		throwFeed(result)
		if not result.auto or tier >= 2 then
			Efectos.Rarity(result.pet.rarity, result.pet.name)
		end
		celebrate(result, tier)
		if tier >= 3 then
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
local trainCombo = 0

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
		local stat, zoneName, zoneMult = Formulas.ZoneAt(root.Position)
		if stat then
			return stat, zoneMult or 1, nil, zoneName -- en las islas la zona multiplica (v0.7)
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

-- ---------- Animaciones de los ejercicios ----------
-- Ahora las hace el LocalScript "Ejercicios" moviendo el esqueleto del personaje (y las máquinas).
-- Aquí solo avisamos de cada repetición propia con el atributo local "RepLocal".
local function stopActivityVisuals()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = true
	end
end

local function startActivityVisuals(model)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = false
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
	leaveBtn.Visible = false
end)

-- ---------- Entrenar ----------
tryTrain = function(wantedStat, screenPos)
	if Lighting:GetAttribute("Cinematica") then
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
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local mundo = root and Formulas.MundoAt(root.Position)
				if mundo then
					z = Config.Mundos[mundo].zones[wantedStat]
				end
				showToast("📍 Ve a " .. z.name .. " para entrenar " .. wantedStat, Theme.Stats[wantedStat].a)
			else
				showToast("📍 Entra en una zona de entrenamiento para farmear", Theme.Gold)
			end
		end
		return
	end
	-- Combo: clics seguidos (menos de 0,8 s entre uno y otro)
	trainCombo = (now - lastClick < 0.8) and trainCombo + 1 or 1
	lastClick = now
	Remotes.Train:FireServer(stat)
	Efectos.Punch(statValue[stat], 1.15, 0.2)
	if trainCombo % 25 == 0 then
		Efectos.Combo(trainCombo, Efectos.ScreenPos(statCards[stat]) + Vector2.new(170, 0), Theme.Stats[stat].a)
	end
	local mult = (state and state.TrainMult) or 1
	floatGain(stat, Config.Training.ClickGain * Config.Stats[stat].base * mult * bonus, screenPos)
	if model then
		player:SetAttribute("RepLocal", (player:GetAttribute("RepLocal") or 0) + 1) -- lo anima el script Ejercicios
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
	local cooling, lastShine = false, 0
	while true do
		local left = nextThrowAt - os.clock()
		if left > 0 then
			cooling = true
			cdOverlay.Size = UDim2.fromScale(math.clamp(left / currentCooldown, 0, 1), 1)
			throwLabel.Text = string.format("⏳ %.1fs", left)
		else
			cdOverlay.Size = UDim2.fromScale(0, 1)
			throwLabel.Text = "🚀 LANZAR"
			if cooling then
				-- Acaba de recargarse: pequeño "pop" para que apetezca pulsar
				cooling = false
				Efectos.Punch(throwLabel, 1.2, 0.3)
				lastShine = 0
			end
			if os.clock() - lastShine > 2.4 then
				lastShine = os.clock()
				throwShine.Position = UDim2.new(-0.2, 0, 0.5, 0)
				TweenService:Create(throwShine, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { Position = UDim2.new(1.2, 0, 0.5, 0) }):Play()
			end
		end
		task.wait(0.05)
	end
end)

task.spawn(function()
	while true do
		local stat, bonus, model, zoneName = trainingContext()
		local msg, color = nil, nil
		if stat then
			local st = Theme.Stats[stat]
			color = st.a
			if model then
				msg = string.format("%s %s · x%s por clic", st.icon, tostring(model:GetAttribute("Label")), tostring(bonus))
			else
				msg = string.format("%s %s · clic = +%s %s%s", st.icon, zoneName or Config.Zones[stat].name,
					fmtGain(Config.Training.ClickGain * ((state and state.TrainMult) or 1) * bonus), stat,
					bonus > 1 and ("  (zona x" .. tostring(bonus) .. ")") or "")
			end
		end
		zoneToast.Visible = msg ~= nil and not leaveBtn.Visible
		if msg then
			zoneText.Text = msg
			zoneToast.BackgroundColor3 = color
		end
		-- La tarjeta de la stat que estás entrenando se agranda y brilla; las demás se quedan finas
		for name, s in pairs(statStroke) do
			local active = name == stat
			s.Color = active and Theme.Gold or Theme.Outline
			s.Thickness = active and 4 or 3
			local card = statCards[name]
			local h = active and 66 or 46
			if card.Size.Y.Offset ~= h then
				TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(active and 222 or 210, h),
					BackgroundTransparency = active and 0.02 or 0.4 }):Play()
			end
			statRate[name].Visible = active
		end
		task.wait(0.2)
	end
end)

-- =====================================================================
-- MAPA POR ZONAS: puestos del Mercado y avisos del servidor
-- =====================================================================
-- Los puestos del Mercado (y el poste de aforo de tu granja) llevan en su ProximityPrompt el atributo
-- OpenWindow con el nombre de la ventana que abren ("Tienda", "Rebirth", "Auto", "Biomas", "Mascotas").
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	local windowName = prompt:GetAttribute("OpenWindow")
	if windowName and windows[windowName] and currentWindow ~= windowName then
		openWindow(windowName)
	end
end)
task.spawn(function()
	local notify = Remotes:WaitForChild("Notify", 30)
	if notify then
		notify.OnClientEvent:Connect(function(msg)
			showToast(msg, Theme.Gold)
		end)
	end
end)

-- =====================================================================
-- ARRANQUE
-- =====================================================================
while not workspace.CurrentCamera do
	task.wait()
end
updateScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
applySnapshot(Remotes.GetData:InvokeServer())
