-- LocalScript: StarterPlayer/StarterPlayerScripts/HUDExtra
-- Lo que se añade al HUD de ClientUI (mismo estilo: FredokaOne, paneles oscuros con borde de color):
--   · (El nivel y la barra de XP ya no se muestran: el HUD de la izquierda es solo de stats.)
--   · Medidor de COMBO que aparece al entrenar seguido y se vacía si paras.
--   · Fichas de BOOSTS activos (x2 suerte / x2 entreno de la ruleta) con su cuenta atrás.
--   · Cartel de EVENTO GLOBAL (Hora dorada, Meteoritos, Fiebre del gimnasio) con el tiempo que queda.
--   · Botón ⚙️ AJUSTES: sacudida de cámara, destellos, viñeta, desenfoque y modo de efectos bajos. Se guardan.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local P = Config.Progresion
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DataUpdated = Remotes:WaitForChild("DataUpdated")
local GuardarAjustes = Remotes:WaitForChild("GuardarAjustes", 30)

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local Theme = {
	Panel = rgb(22, 24, 46),
	PanelSoft = rgb(34, 38, 68),
	Outline = rgb(10, 10, 25),
	Gold = rgb(255, 204, 51),
	Muted = rgb(170, 175, 210),
	Green = rgb(60, 220, 120),
}
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function tween(obj, time, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function corner(o, r)
	make("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end
local function stroke(o, color, th)
	return make("UIStroke", { Color = color, Thickness = th or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function label(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1) }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	make("UIStroke", { Thickness = 2, Color = Theme.Outline }, l)
	return l
end
local function fmtTime(s)
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end
local function now()
	return workspace:GetServerTimeNow()
end

local gui = make("ScreenGui", { Name = "HUDExtra", ResetOnSpawn = false, DisplayOrder = 5,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local scalers = {}
local function scaled(f)
	table.insert(scalers, make("UIScale", {}, f))
	return f
end

-- =====================================================================
-- NIVEL + XP (arriba a la izquierda)
-- =====================================================================
local levelBox = scaled(make("Frame", { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(300, 58), BackgroundTransparency = 1 }, gui))
local badge = make("Frame", { Size = UDim2.fromOffset(58, 58), BackgroundColor3 = Theme.Gold, ZIndex = 3 }, levelBox)
corner(badge, 29)
stroke(badge, Theme.Outline, 3)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 230, 120), rgb(255, 150, 30)) }, badge)
local levelNum = label({ Size = UDim2.fromScale(0.8, 0.55), Position = UDim2.fromScale(0.1, 0.28), Text = "1", ZIndex = 4 }, badge)
label({ Size = UDim2.fromScale(0.8, 0.24), Position = UDim2.fromScale(0.1, 0.08), Text = "NIVEL", ZIndex = 4 }, badge)
local badgeScale = make("UIScale", {}, badge)
badge.Visible = false -- sin nivel en el HUD

local xpBar = make("Frame", { Position = UDim2.fromOffset(44, 14), Size = UDim2.fromOffset(246, 30), BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.1 }, levelBox)
corner(xpBar, 15)
stroke(xpBar, Theme.Gold, 2)
local xpFill = make("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0 }, xpBar)
corner(xpFill, 15)
local xpGrad = make("UIGradient", { Color = ColorSequence.new(rgb(255, 210, 60), rgb(255, 120, 40)) }, xpFill)
local xpText = label({ Position = UDim2.new(0, 22, 0.15, 0), Size = UDim2.new(1, -30, 0.7, 0), Text = "0 / 40 XP",
	TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 }, xpBar)
xpBar.Visible = false

-- =====================================================================
-- COMBO (debajo del nivel)
-- =====================================================================
local comboBox = make("Frame", { Position = UDim2.fromOffset(52, 7), Size = UDim2.fromOffset(220, 30), BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.1, Visible = false }, levelBox)
corner(comboBox, 10)
local comboStroke = stroke(comboBox, rgb(255, 120, 40), 2)
local comboFill = make("Frame", { Size = UDim2.fromScale(1, 0.14), Position = UDim2.fromScale(0, 0.86), BorderSizePixel = 0,
	BackgroundColor3 = rgb(255, 120, 40) }, comboBox)
local comboText = label({ Size = UDim2.new(1, -10, 0.78, 0), Position = UDim2.fromOffset(5, 1), Text = "🔥 x0" }, comboBox)
local comboScale = make("UIScale", {}, comboBox)

-- =====================================================================
-- BOOSTS + EVENTO (fila centrada debajo de la barra superior de ClientUI)
-- =====================================================================
local chips = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(700, 36),
	BackgroundTransparency = 1 }, gui))
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, chips)
local function chip(order, color)
	local f = make("Frame", { Size = UDim2.fromOffset(170, 32), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.1,
		LayoutOrder = order, Visible = false }, chips)
	corner(f, 16)
	local s = stroke(f, color, 2)
	local l = label({ Size = UDim2.new(1, -16, 0.76, 0), Position = UDim2.new(0, 8, 0.12, 0), Text = "" }, f)
	return f, l, s
end
local eventChip, eventText, eventStroke = chip(0, Theme.Gold)
eventChip.Size = UDim2.fromOffset(330, 32)
local luckChip, luckText = chip(1, rgb(60, 210, 110))
local trainChip, trainText = chip(2, rgb(40, 190, 255))

-- =====================================================================
-- AJUSTES
-- =====================================================================
local OPCIONES = {
	{ key = "AjSacudida", nombre = "📳 Sacudida de cámara", def = true },
	{ key = "AjDestellos", nombre = "⚡ Destellos en pantalla", def = true },
	{ key = "AjVineta", nombre = "🎞️ Viñeta", def = true },
	{ key = "AjDesenfoque", nombre = "🌫️ Desenfoque de fondo", def = true },
	{ key = "AjPortalCorto", nombre = "🌀 Portales de rareza cortos", def = false }, -- Remaster F7 (lo lee PortalRareza)
	-- P3: en móviles/tabletas (táctil sin teclado) viene activado de serie; el jugador puede quitarlo y se guarda
	{ key = "EfectosBajos", nombre = "🐢 Modo rendimiento",
		def = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled },
}
local ajustes = {}
for _, o in ipairs(OPCIONES) do
	ajustes[o.key] = o.def
end
-- 17.15: calidad de efectos (0 = automática, 1..4 = LOW..ULTRA). La lee VFXController (atributo AjCalidadVFX).
ajustes.CalidadVFX = 0
local CALIDADES = { [0] = "🤖 Automática", "🟢 Baja", "🟡 Media", "🟠 Alta", "🔴 Ultra" }

local function apply()
	for _, o in ipairs(OPCIONES) do
		if o.key == "EfectosBajos" then
			Lighting:SetAttribute("EfectosBajos", ajustes.EfectosBajos or nil)
		else
			player:SetAttribute(o.key, ajustes[o.key])
		end
	end
	player:SetAttribute("AjCalidadVFX", ajustes.CalidadVFX)
	local low = ajustes.EfectosBajos
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.Enabled = ajustes.AjDesenfoque and not low
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = not low
	end
end

local gear = scaled(make("TextButton", { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Theme.Panel,
	BackgroundTransparency = 0.1, Text = "⚙️", TextScaled = true, Font = Enum.Font.FredokaOne, AutoButtonColor = true }, gui))
corner(gear, 12)
stroke(gear, Theme.Muted, 2)

local panel = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 472),
	BackgroundColor3 = Theme.Panel, Visible = false, ZIndex = 20 }, gui))
corner(panel, 18)
stroke(panel, Theme.Gold, 3)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Theme.PanelSoft, Theme.Panel) }, panel)
local panelScale = scalers[#scalers]
label({ Size = UDim2.new(1, -60, 0, 40), Position = UDim2.fromOffset(16, 10), Text = "⚙️ AJUSTES", TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 21 }, panel)
local close = make("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(40, 40),
	BackgroundColor3 = rgb(255, 80, 90), Text = "X", TextScaled = true, Font = Enum.Font.FredokaOne, TextColor3 = Color3.new(1, 1, 1),
	ZIndex = 21 }, panel)
corner(close, 10)
local list = make("Frame", { Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 1, -76), BackgroundTransparency = 1, ZIndex = 21 }, panel)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local toggles = {}
local function refreshToggle(key)
	local t = toggles[key]
	local on = ajustes[key]
	tween(t.knob, 0.18, { Position = on and UDim2.new(1, -26, 0.5, 0) or UDim2.new(0, 4, 0.5, 0) }, Enum.EasingStyle.Back)
	tween(t.track, 0.18, { BackgroundColor3 = on and Theme.Green or rgb(80, 82, 110) })
end
local saveToken = 0
local function save()
	saveToken += 1
	local my = saveToken
	task.delay(0.8, function() -- agrupa varios clics seguidos en una sola llamada
		if my == saveToken and GuardarAjustes then
			pcall(function()
				GuardarAjustes:InvokeServer(ajustes)
			end)
		end
	end)
end
for i, o in ipairs(OPCIONES) do
	local row = make("TextButton", { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Theme.PanelSoft, Text = "", AutoButtonColor = true,
		LayoutOrder = i, ZIndex = 22 }, list)
	corner(row, 12)
	label({ Size = UDim2.new(1, -90, 0.6, 0), Position = UDim2.new(0, 12, 0.2, 0), Text = o.nombre, TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 23 }, row)
	local track = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(56, 30),
		BackgroundColor3 = Theme.Green, ZIndex = 23 }, row)
	corner(track, 15)
	local knob = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -26, 0.5, 0), Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 24 }, track)
	corner(knob, 11)
	toggles[o.key] = { track = track, knob = knob }
	row.MouseButton1Click:Connect(function()
		ajustes[o.key] = not ajustes[o.key]
		refreshToggle(o.key)
		apply()
		save()
	end)
end

-- 17.15: fila de calidad de efectos (cada clic pasa a la siguiente). Muestra el nivel real si está en automático.
local refreshCalidad
do
	local row = make("TextButton", { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Theme.PanelSoft, Text = "", AutoButtonColor = true,
		LayoutOrder = #OPCIONES + 1, ZIndex = 22 }, list)
	corner(row, 12)
	label({ Size = UDim2.new(0.5, -12, 0.6, 0), Position = UDim2.new(0, 12, 0.2, 0), Text = "✨ Calidad de efectos",
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23 }, row)
	local valor = label({ AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0.5, -12, 0.6, 0), Position = UDim2.new(1, -12, 0.2, 0),
		Text = "", TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 23 }, row)
	local NOMBRE = { LOW = "Baja", MEDIUM = "Media", HIGH = "Alta", ULTRA = "Ultra" }
	refreshCalidad = function()
		local txt = CALIDADES[ajustes.CalidadVFX] or CALIDADES[0]
		local real = Lighting:GetAttribute("CalidadVFX")
		if ajustes.EfectosBajos then
			txt = "🐢 Baja (rendimiento)"
		elseif ajustes.CalidadVFX == 0 and real then
			txt = "🤖 Auto: " .. (NOMBRE[real] or real)
		end
		valor.Text = txt
	end
	row.MouseButton1Click:Connect(function()
		ajustes.CalidadVFX = (ajustes.CalidadVFX + 1) % 5
		apply()
		refreshCalidad()
		save()
	end)
	Lighting:GetAttributeChangedSignal("CalidadVFX"):Connect(refreshCalidad)
	Lighting:GetAttributeChangedSignal("EfectosBajos"):Connect(refreshCalidad)
	refreshCalidad()
end

require(ReplicatedStorage:WaitForChild("PrioridadUI")).Vigilar("Ajustes", panel)
local function openPanel(open)
	if open then
		panel.Visible = true
		local s = panelScale.Scale
		panelScale.Scale = s * 0.85
		tween(panelScale, 0.25, { Scale = s }, Enum.EasingStyle.Back)
	else
		panel.Visible = false
	end
end
gear.MouseButton1Click:Connect(function()
	openPanel(not panel.Visible)
end)
-- Remodelación F5: los ajustes se abren desde el menú agrupado (Personalización)
do
	local okMenu, SlopMenu = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("SlopUI"):WaitForChild("Menu", 10))
	end)
	if okMenu and SlopMenu then
		SlopMenu.Registrar("Ajustes", function()
			openPanel(not panel.Visible)
		end)
		SlopMenu.Retirar(gear)
	end
end
close.MouseButton1Click:Connect(function()
	openPanel(false)
end)

local function updateScale()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = cam.ViewportSize
	local s = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.25)
	for _, sc in ipairs(scalers) do
		sc.Scale = s
	end
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
updateScale()

-- =====================================================================
-- DATOS DEL SERVIDOR
-- =====================================================================
local level, xp, xpNext = 1, 0, 40
local comboN, comboMult, comboAt = 0, 1, 0
local loadedSettings = false

DataUpdated.OnClientEvent:Connect(function(snap)
	if typeof(snap) ~= "table" then
		return
	end
	if snap.Level then
		if snap.Level > level then
			-- Sube de nivel: la insignia late y la barra se llena y se vacía
			tween(xpFill, 0.25, { Size = UDim2.fromScale(1, 1) })
			badgeScale.Scale = 1.35
			tween(badgeScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Elastic)
			task.delay(0.3, function()
				xpFill.Size = UDim2.fromScale(0, 1)
				tween(xpFill, 0.4, { Size = UDim2.fromScale(math.clamp(xp / math.max(xpNext, 1), 0, 1), 1) })
			end)
		else
			tween(xpFill, 0.3, { Size = UDim2.fromScale(math.clamp((snap.XP or 0) / math.max(snap.XPNext or 1, 1), 0, 1), 1) })
		end
		level, xp, xpNext = snap.Level, snap.XP or 0, snap.XPNext or 1
		levelNum.Text = tostring(level)
		xpText.Text = string.format("%d / %d XP", xp, xpNext)
	end
	if snap.Combo and snap.Combo ~= comboN then
		if snap.Combo > comboN and snap.Combo > 1 then
			comboAt = os.clock()
			comboScale.Scale = 1.15
			tween(comboScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		comboN, comboMult = snap.Combo, snap.ComboMult or 1
	end
	if snap.Ajustes and not loadedSettings then
		loadedSettings = true
		for k, v in pairs(snap.Ajustes) do
			if ajustes[k] ~= nil and typeof(v) == "boolean" then
				ajustes[k] = v
			elseif k == "CalidadVFX" and typeof(v) == "number" then
				ajustes.CalidadVFX = math.clamp(math.floor(v), 0, 4)
			end
		end
		refreshCalidad()
		for _, o in ipairs(OPCIONES) do
			refreshToggle(o.key)
		end
		apply()
	end
end)

-- =====================================================================
-- BUCLE (4 veces por segundo para textos; el combo cada frame)
-- =====================================================================
local acc = 0
RunService.RenderStepped:Connect(function(dt)
	-- Combo: visible mientras no se pase la ventana desde el último clic
	local since = os.clock() - comboAt
	local alive = comboN > 1 and since < P.VentanaCombo
	if alive then
		comboBox.Visible = true
		local heat = math.clamp(comboN / P.ComboMax, 0, 1)
		local col = rgb(255, 200, 60):Lerp(rgb(255, 50, 40), heat)
		comboStroke.Color = col
		comboFill.BackgroundColor3 = col
		comboFill.Size = UDim2.fromScale(1 - since / P.VentanaCombo, 0.14)
		comboText.Text = string.format("🔥 COMBO x%d  ·  entreno x%.2f", comboN, comboMult)
	elseif comboBox.Visible then
		comboBox.Visible = false
	end

	acc += dt
	if acc < 0.25 then
		return
	end
	acc = 0
	local t = now()
	-- Boosts
	local function boost(attr, chipFrame, textLabel, name)
		local ends = player:GetAttribute(attr) or 0
		local left = ends - t
		chipFrame.Visible = left > 0
		if left > 0 then
			textLabel.Text = name .. "  " .. fmtTime(left)
		end
	end
	boost("BoostSuerte", luckChip, luckText, "🍀 x2 Suerte")
	boost("BoostEntreno", trainChip, trainText, "⚡ x2 Entreno")
	-- Evento global
	local id = ReplicatedStorage:GetAttribute("Evento")
	local ends = ReplicatedStorage:GetAttribute("EventoFin") or 0
	if id and ends > t then
		local ev
		for _, e in ipairs(P.Eventos) do
			if e.id == id then
				ev = e
			end
		end
		eventChip.Visible = true
		eventText.Text = (ev and ev.nombre or id) .. "  ·  " .. fmtTime(ends - t)
		eventStroke.Color = ev and ev.color or Theme.Gold
		eventText.TextColor3 = (ev and ev.color or Theme.Gold):Lerp(Color3.new(1, 1, 1), 0.5 + 0.2 * math.sin(os.clock() * 4))
	else
		eventChip.Visible = false
	end
end)

apply()
