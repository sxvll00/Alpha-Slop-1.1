-- LocalScript: StarterPlayer/StarterPlayerScripts/ExtrasCliente  (extras v0.7 para Slop ALPHA 1.2)
-- Interfaz de los extras, en su propia ScreenGui ("Extras") para no tocar la de ClientUI:
--   · 3 botones redondos: 🎁 premio diario (con punto rojo si está sin recoger), 🎟️ códigos y 🎵 música sí/no.
--   · Ventana del premio diario (7 días) y ventana de códigos.
--   · Guía de inicio para quien entra por primera vez, con una flecha de luz hasta el sitio:
--       1) ir a la Zona de Entrenamiento  2) entrenar  3) lanzarse por el pasillo. Se puede saltar.
-- Mismo estilo que el juego: FredokaOne, paneles oscuros con borde de color.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local X = require(ReplicatedStorage:WaitForChild("ExtrasConfig"))
local R = ReplicatedStorage:WaitForChild("ExtrasRemotes")

local player = Players.LocalPlayer
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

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
	Red = rgb(255, 80, 90),
	White = rgb(255, 255, 255),
	Font = Enum.Font.FredokaOne,
	Body = Enum.Font.GothamBold,
}
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function corner(p, r)
	return make("UICorner", { CornerRadius = UDim.new(0, r) }, p)
end
local function stroke(p, c, t)
	return make("UIStroke", { Color = c, Thickness = t, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
end
local function label(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = Theme.Font, TextScaled = true, TextColor3 = Theme.White,
		TextStrokeTransparency = 0, TextStrokeColor3 = Theme.Outline }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end
local function button(text, color, props, parent)
	local b = make("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = color }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	corner(b, 12)
	stroke(b, Theme.Outline, 3)
	local l = label({ Text = text, Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5) }, b)
	return b, l
end
local function abbrev(n)
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
	local i = 1
	while math.abs(n) >= 1000 and i < #suffixes do
		n /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(math.floor(n))
	end
	return string.format("%.2f%s", n, suffixes[i])
end

local gui = make("ScreenGui", { Name = "Extras", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 3 }, player:WaitForChild("PlayerGui"))
local scalers = {}
local function scaled(f)
	table.insert(scalers, make("UIScale", {}, f))
	return f
end
local function updateScale()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = cam.ViewportSize
	local s = math.clamp(math.min(v.X / 1280, v.Y / 720), touch and 0.62 or 0.55, 1.25)
	for _, sc in ipairs(scalers) do
		sc.Scale = s
	end
end

local state = nil

-- =====================================================================
-- BOTONES (columna pequeña a la derecha, debajo del centro)
-- =====================================================================
local bar = scaled(make("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12),
	Size = UDim2.fromOffset(5 * 56 + 4 * 8, 56), BackgroundTransparency = 1 }, gui))
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, bar)
local okSlopIconos, SlopIconos = pcall(function()
	return require(ReplicatedStorage:WaitForChild("SlopUI", 15):WaitForChild("Iconos", 5))
end)
local function roundButton(icon, a, order)
	local drawn = okSlopIconos and SlopIconos and SlopIconos.Has(icon)
	local b = make("TextButton", { Text = "", AutoButtonColor = true, Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = drawn and rgb(40, 40, 46) or a, LayoutOrder = order }, bar)
	corner(b, drawn and 16 or 28)
	stroke(b, drawn and rgb(8, 8, 10) or Theme.Outline, drawn and 4 or 3)
	local l = label({ Text = icon, TextStrokeTransparency = 1, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.19, 0.19) }, b)
	if drawn then
		l.Visible = false
		local ic = SlopIconos.Draw(icon, b)
		ic.Size = UDim2.fromScale(0.7, 0.7)
		ic.Position = UDim2.fromScale(0.15, 0.15)
		ic.ZIndex = 2
		SlopIconos.FixZ(ic)
		if icon == "🎵" then
			local tache = make("Frame", { Name = "SlopTachado", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.9, 0.12), Rotation = -45, BackgroundColor3 = Theme.Red, Visible = false, ZIndex = 12 }, b)
			corner(tache, 4)
			stroke(tache, rgb(8, 8, 10), 2)
		end
	end
	return b, l
end
-- Fase H: viajar a tu parcela de la granja (antes había una piedra de viaje en la plaza)
local farmBtn, farmIcon = roundButton("🏡", rgb(120, 190, 70), 0)
-- mismo aspecto que los botones con icono dibujado (cuadrado oscuro con borde grueso)
if not (okSlopIconos and SlopIconos and SlopIconos.Has("🏡")) then
	farmBtn.BackgroundColor3 = rgb(40, 40, 46)
	local c = farmBtn:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(0, 16)
	end
	local s = farmBtn:FindFirstChildOfClass("UIStroke")
	if s then
		s.Color, s.Thickness = rgb(8, 8, 10), 4
	end
	farmIcon.Size = UDim2.fromScale(0.72, 0.72)
	farmIcon.Position = UDim2.fromScale(0.14, 0.14)
end
farmBtn.Activated:Connect(function()
	local rem = ReplicatedStorage:FindFirstChild("Remotes")
	rem = rem and rem:FindFirstChild("IrAGranja")
	if rem then
		rem:FireServer()
	end
end)
local dailyBtn = roundButton("🎁", rgb(255, 90, 150), 1)
local codesBtn = roundButton("🎟️", rgb(90, 140, 255), 2)
local musicBtn, musicIcon = roundButton("🎵", rgb(60, 200, 140), 3)
local dot = make("Frame", { Size = UDim2.fromOffset(20, 20), Position = UDim2.new(1, -16, 0, -4), BackgroundColor3 = Theme.Red,
	Visible = false, ZIndex = 3 }, dailyBtn)
corner(dot, 10)
stroke(dot, Theme.White, 2)
label({ Text = "!", Size = UDim2.fromScale(1, 1), ZIndex = 4 }, dot)

-- =====================================================================
-- VENTANAS
-- =====================================================================
local windows = {}
local openName = nil
local alCambiarVentana = nil -- fase R: la guía de inicio se esconde también con estas ventanas (se pone más abajo)
local function window(name, title, color, height)
	local w = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(600, height), BackgroundColor3 = Theme.Panel, Visible = false, ZIndex = 20 }, gui))
	corner(w, 20)
	stroke(w, color, 4)
	label({ Text = title, Size = UDim2.new(1, -90, 0, 40), Position = UDim2.fromOffset(20, 12), ZIndex = 21,
		TextXAlignment = Enum.TextXAlignment.Left }, w)
	local close = button("X", Theme.Red, { Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -54, 0, 10), ZIndex = 21 }, w)
	close.Activated:Connect(function()
		w.Visible = false
		openName = nil
		if alCambiarVentana then
			alCambiarVentana()
		end
	end)
	local body = make("Frame", { Size = UDim2.new(1, -40, 1, -74), Position = UDim2.fromOffset(20, 62), BackgroundTransparency = 1,
		ZIndex = 21 }, w)
	windows[name] = w
	require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI")).Vigilar("Extras_" .. name, w)
	return body
end
local function open(name)
	for n, w in pairs(windows) do
		w.Visible = (n == name) and not w.Visible
	end
	openName = windows[name] and windows[name].Visible and name or nil
	if alCambiarVentana then
		alCambiarVentana()
	end
end

local toastLabel = scaled(label({ Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120),
	Size = UDim2.fromOffset(520, 40), Visible = false, ZIndex = 40 }, gui))
local toastId = 0
local function toast(msg, color)
	toastId += 1
	local my = toastId
	toastLabel.Text = msg
	toastLabel.TextColor3 = color or Theme.Gold
	toastLabel.Visible = true
	task.delay(2.6, function()
		if toastId == my then
			toastLabel.Visible = false
		end
	end)
end

-- ---------- PREMIO DIARIO ----------
local dailyBody = window("Diario", "🎁 Premio diario", Theme.Gold, 330)
local streakText = label({ Text = "", Font = Theme.Body, Size = UDim2.new(1, 0, 0, 22), ZIndex = 22,
	TextXAlignment = Enum.TextXAlignment.Left }, dailyBody)
local row = make("Frame", { Size = UDim2.new(1, 0, 0, 130), Position = UDim2.fromOffset(0, 32), BackgroundTransparency = 1, ZIndex = 22 }, dailyBody)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
	HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, row)
local cards = {}
for i = 1, #X.Diario.Dias do
	local c = make("Frame", { Size = UDim2.fromOffset(70, 126), BackgroundColor3 = Theme.PanelSoft, LayoutOrder = i, ZIndex = 22 }, row)
	corner(c, 12)
	local st = stroke(c, Theme.Outline, 3)
	label({ Text = "Día " .. i, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 6), ZIndex = 23 }, c)
	label({ Text = i == #X.Diario.Dias and "💰💰" or "💰", TextStrokeTransparency = 1, Size = UDim2.new(1, -8, 0, 34),
		Position = UDim2.fromOffset(4, 30), ZIndex = 23 }, c)
	local amount = label({ Text = "", Font = Theme.Body, TextColor3 = Theme.Gold, Size = UDim2.new(1, -8, 0, 18),
		Position = UDim2.fromOffset(4, 70), ZIndex = 23 }, c)
	local check = label({ Text = "✅", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 96), Visible = false, ZIndex = 23 }, c)
	cards[i] = { frame = c, stroke = st, amount = amount, check = check }
end
local claimBtn, claimLabel = button("🎁 ¡Recoger!", Theme.Green, { Size = UDim2.fromOffset(240, 52),
	Position = UDim2.new(0.5, -120, 1, -78), ZIndex = 22 }, dailyBody)
label({ Text = "Entra cada día para no perder la racha. Se renueva a medianoche (hora UTC).", Font = Theme.Body,
	TextColor3 = Theme.Muted, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 1, -18), ZIndex = 22 }, dailyBody)

local function renderDaily()
	if not state then
		return
	end
	local today = state.DailyNext
	for i, c in ipairs(cards) do
		c.amount.Text = abbrev(state.DailyCoins and state.DailyCoins[i] or X.Diario.Dias[i].coins)
		local done = i < today or (i == today and not state.DailyReady)
		c.check.Visible = done
		c.frame.BackgroundColor3 = done and rgb(40, 90, 70) or Theme.PanelSoft
		c.stroke.Color = (i == today) and Theme.Gold or Theme.Outline
	end
	if state.DailyReady then
		streakText.Text = string.format("🔥 Toca el día %d de %d", today, #cards)
		claimLabel.Text = "🎁 ¡Recoger!"
		claimBtn.BackgroundColor3 = Theme.Green
	else
		streakText.Text = string.format("🔥 Racha: %d día%s. ¡Vuelve mañana!", today, today == 1 and "" or "s")
		claimLabel.Text = "✅ Recogido hoy"
		claimBtn.BackgroundColor3 = rgb(90, 90, 110)
	end
	dot.Visible = state.DailyReady == true
end

local claiming = false
claimBtn.Activated:Connect(function()
	if claiming or not (state and state.DailyReady) then
		return
	end
	claiming = true
	local ok, res = pcall(function()
		return R.Diario:InvokeServer()
	end)
	if ok and res and res.ok then
		toast("🎁 ¡Premio del día " .. res.day .. "! +" .. abbrev(res.coins) .. " monedas", Theme.Gold)
	else
		toast("⚠️ " .. ((ok and res and res.msg) or "No se pudo recoger"), Theme.Red)
	end
	claiming = false
end)

-- ---------- CÓDIGOS ----------
local codesBody = window("Codigos", "🎟️ Códigos", rgb(90, 140, 255), 300)
label({ Text = "¿Tienes un código? Escríbelo aquí", Size = UDim2.new(1, 0, 0, 28), ZIndex = 22 }, codesBody)
label({ Text = "Los códigos nuevos se anuncian en la descripción del juego.", Font = Theme.Body, TextColor3 = Theme.Muted,
	Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 32), ZIndex = 22 }, codesBody)
local box = make("TextBox", { Text = "", PlaceholderText = "CÓDIGO", ClearTextOnFocus = false, Font = Theme.Font, TextScaled = true,
	TextColor3 = Theme.White, PlaceholderColor3 = Theme.Muted, BackgroundColor3 = Theme.PanelSoft, ZIndex = 22,
	Size = UDim2.new(0.8, 0, 0, 56), Position = UDim2.new(0.1, 0, 0, 64) }, codesBody)
corner(box, 12)
stroke(box, rgb(90, 140, 255), 3)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10),
	PaddingRight = UDim.new(0, 10) }, box)
local redeemBtn = button("🎟️ Canjear", rgb(90, 140, 255), { Size = UDim2.fromOffset(220, 52), Position = UDim2.new(0.5, -110, 0, 140),
	ZIndex = 22 }, codesBody)
local redeeming = false
redeemBtn.Activated:Connect(function()
	if redeeming or box.Text == "" then
		return
	end
	redeeming = true
	local ok, res = pcall(function()
		return R.Codigo:InvokeServer(box.Text)
	end)
	if ok and res and res.ok then
		box.Text = ""
		toast("🎉 " .. res.msg, Theme.Green)
	else
		toast("⚠️ " .. ((ok and res and res.msg) or "No se pudo canjear"), Theme.Red)
	end
	redeeming = false
end)

-- ---------- MÚSICA ----------
local musicOn = true
local function paintMusic()
	SoundService:SetAttribute("MusicaOn", musicOn)
	musicIcon.Text = musicOn and "🎵" or "🔇"
	local tache = musicBtn:FindFirstChild("SlopTachado")
	if tache then
		tache.Visible = not musicOn
		musicBtn.BackgroundColor3 = musicOn and rgb(40, 40, 46) or rgb(60, 30, 34)
	else
		musicBtn.BackgroundColor3 = musicOn and rgb(60, 200, 140) or rgb(90, 90, 110)
	end
end
musicBtn.Activated:Connect(function()
	musicOn = not musicOn
	paintMusic()
	R.Ajuste:FireServer("music", musicOn)
	toast(musicOn and "🎵 Música activada" or "🔇 Música desactivada", Theme.Muted)
end)
paintMusic()

dailyBtn.Activated:Connect(function()
	open("Diario")
end)
codesBtn.Activated:Connect(function()
	open("Codigos")
end)
-- Remodelación F5: estas acciones pasan al menú agrupado (MenuSLOP); la barra de abajo a la derecha se esconde
do
	local okMenu, SlopMenu = pcall(function()
		return require(ReplicatedStorage:WaitForChild("SlopUI"):WaitForChild("Menu", 10))
	end)
	if okMenu and SlopMenu then
		SlopMenu.Registrar("Granja", function()
			local rem = ReplicatedStorage:FindFirstChild("Remotes")
			rem = rem and rem:FindFirstChild("IrAGranja")
			if rem then
				rem:FireServer()
			end
		end)
		SlopMenu.Registrar("Diario", function()
			open("Diario")
		end)
		SlopMenu.Registrar("Codigos", function()
			open("Codigos")
		end)
		SlopMenu.Registrar("Musica", function()
			musicOn = not musicOn
			paintMusic()
			R.Ajuste:FireServer("music", musicOn)
			toast(musicOn and "🎵 Música activada" or "🔇 Música desactivada", Theme.Muted)
			SlopMenu.Refrescar("Musica")
		end, { estado = function()
			return musicOn
		end })
		dot:GetPropertyChangedSignal("Visible"):Connect(function()
			SlopMenu.Aviso("Diario", dot.Visible)
		end)
		SlopMenu.Aviso("Diario", dot.Visible)
		SlopMenu.Retirar(bar)
	end
end

-- =====================================================================
-- GUÍA DE INICIO
-- =====================================================================
local tutGui = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 102), Size = UDim2.fromOffset(460, 74),
	BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.08, Visible = false, ZIndex = 15 }, gui)
scaled(tutGui)
corner(tutGui, 16)
stroke(tutGui, Theme.Gold, 3)
local tutStep = label({ Text = "", Font = Theme.Body, TextColor3 = Theme.Gold, Size = UDim2.fromOffset(90, 16), Position = UDim2.fromOffset(14, 6),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16 }, tutGui)
local tutTitle = label({ Text = "", Size = UDim2.new(1, -130, 0, 28), Position = UDim2.fromOffset(14, 22),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16 }, tutGui)
local tutSub = label({ Text = "", Font = Theme.Body, TextColor3 = Theme.Muted, Size = UDim2.new(1, -130, 0, 16), Position = UDim2.fromOffset(14, 52),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16 }, tutGui)
local skipBtn = button("Saltar", rgb(70, 70, 90), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(92, 40), ZIndex = 16 }, tutGui)

-- Flecha de luz (Beam) del personaje al objetivo + "⬇️ ¡Aquí!"
local marker = make("Part", { Name = "GuiaObjetivo", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
	Transparency = 1, Size = Vector3.new(1, 1, 1) })
local markerAtt = make("Attachment", {}, marker)
local bb = make("BillboardGui", { Size = UDim2.fromOffset(150, 60), StudsOffset = Vector3.new(0, 6, 0), AlwaysOnTop = true }, marker)
label({ Text = "⬇️ ¡Aquí!", TextColor3 = rgb(255, 220, 60), Size = UDim2.fromScale(1, 1) }, bb)
local beam = make("Beam", { Attachment1 = markerAtt, Color = ColorSequence.new(rgb(255, 220, 60)), LightEmission = 1, FaceCamera = true,
	Width0 = 1.2, Width1 = 1.2, Segments = 20,
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 0.6) }) })

local function setTarget(pos)
	if not pos then
		marker.Parent = nil
		beam.Parent = nil
		return
	end
	marker.Position = Vector3.new(pos.X, 2, pos.Z)
	marker.Parent = workspace
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local att = root:FindFirstChild("GuiaAtt") or make("Attachment", { Name = "GuiaAtt" }, root)
		beam.Attachment0 = att
		beam.Parent = marker
	end
end

local function inTrainingZone()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	for _, z in pairs(Config.Zones) do
		local d = root.Position - z.center
		if math.abs(d.X) <= z.size.X / 2 and math.abs(d.Z) <= z.size.Z / 2 then
			return true
		end
	end
	return false
end

local P = Config.Pasillo
local STEPS = {
	{ title = "🏋️ Ve a la Zona de Entrenamiento", sub = "Sigue la flecha de luz",
		target = Config.Zones.Fuerza.center,
		done = function(s) return s.Stats > 0 or inTrainingZone() end },
	{ title = touch and "👆 Toca la pantalla para entrenar" or "🖱️ Haz clic para entrenar", sub = "Más Fuerza = te lanzas más lejos",
		progress = true,
		done = function(s) return s.Stats >= X.Tutorial.TrainGoal end },
	{ title = "🚀 ¡Ve al borde del pasillo y lánzate!", sub = "Pisa el borde brillante y para la barra lo más arriba posible",
		target = P and Vector3.new(P.CentroX, 0, P.InicioZ + 6) or nil,
		done = function(s) return s.Throws > 0 end },
}

local finished = false
local currentStep = 0
local function finish(skipped)
	if finished then
		return
	end
	finished = true
	tutGui.Visible = false
	setTarget(nil)
	local ok, res = pcall(function()
		return R.Tutorial:InvokeServer()
	end)
	if not skipped and ok and res and res.ok and res.coins > 0 then
		toast("🎉 ¡Guía completada! +" .. abbrev(res.coins) .. " monedas", Theme.Gold)
	end
end
skipBtn.Activated:Connect(function()
	finish(true)
end)
local refreshTutorial -- (más abajo)
game:GetService("Players").LocalPlayer:GetAttributeChangedSignal("VentanaAbierta"):Connect(function()
	if refreshTutorial then
		refreshTutorial()
	end
end)

function refreshTutorial()
	if finished or not state then
		return
	end
	if state.Tutorial then
		finished = true
		tutGui.Visible = false
		setTarget(nil)
		return
	end
	local step
	for i, s in ipairs(STEPS) do
		if not s.done(state) then
			step = i
			break
		end
	end
	if not step then
		finish(false)
		return
	end
	-- Fase F: la guía tapaba el título de las ventanas de ClientUI; se esconde mientras hay una abierta
	tutGui.Visible = not Lighting:GetAttribute("Cinematica") and not game:GetService("Players").LocalPlayer:GetAttribute("VentanaAbierta")
		and openName == nil
	if step ~= currentStep then
		currentStep = step
	end
	local def = STEPS[step]
	tutStep.Text = string.format("PASO %d/%d", step, #STEPS)
	local title = def.title
	if def.progress then
		title = string.format("%s  (%d/%d)", title, math.min(math.floor(state.Stats), X.Tutorial.TrainGoal), X.Tutorial.TrainGoal)
	end
	tutTitle.Text = title
	tutSub.Text = def.sub
	setTarget(def.target)
end

-- =====================================================================
-- ESTADO
-- =====================================================================
alCambiarVentana = function()
	refreshTutorial()
end
local autoOpened = false
local function apply(s)
	if not s then
		return
	end
	local first = state == nil
	state = s
	if first then
		musicOn = s.Music ~= false
		paintMusic()
	end
	renderDaily()
	refreshTutorial()
	-- La primera vez que hay premio en esta sesión se abre solo (pero no encima de la guía)
	if s.DailyReady and s.Tutorial and not autoOpened then
		autoOpened = true
		task.delay(3, function()
			if openName == nil and not Lighting:GetAttribute("Cinematica") then
				open("Diario")
			end
		end)
	end
end
R.EstadoCambia.OnClientEvent:Connect(apply)

task.spawn(function()
	while true do
		task.wait(0.5)
		if not finished then
			refreshTutorial() -- el paso 1 depende de dónde estás, no de los datos
		end
	end
end)
player.CharacterAdded:Connect(function()
	task.wait(1)
	refreshTutorial()
end)

-- =====================================================================
-- 📜 MISIONES DIARIAS (fase L). El servidor (ServerScriptService/Misiones) cuenta y paga; aquí solo se enseñan.
-- =====================================================================
do
	local Rem = ReplicatedStorage:WaitForChild("Remotes")
	local estadoF = Rem:WaitForChild("MisionesEstado", 30)
	local cambiaE = Rem:WaitForChild("MisionesCambia", 30)
	local misBtn = roundButton("📜", rgb(255, 180, 60), 4)
	-- mismo aspecto oscuro que el resto de botones
	misBtn.BackgroundColor3 = rgb(40, 40, 46)
	local mc = misBtn:FindFirstChildOfClass("UICorner")
	if mc then
		mc.CornerRadius = UDim.new(0, 16)
	end
	local ms = misBtn:FindFirstChildOfClass("UIStroke")
	if ms then
		ms.Color, ms.Thickness = rgb(8, 8, 10), 4
	end
	local misDot = make("Frame", { Size = UDim2.fromOffset(20, 20), Position = UDim2.new(1, -16, 0, -4), BackgroundColor3 = Theme.Gold,
		Visible = false, ZIndex = 3 }, misBtn)
	corner(misDot, 10)
	stroke(misDot, Theme.Outline, 2)
	label({ Text = "", Name = "Cuenta", Size = UDim2.fromScale(1, 1), ZIndex = 4, TextColor3 = Theme.Outline, TextStrokeTransparency = 1 }, misDot)

	local body = window("misiones", "📜 Tu progreso", Theme.Gold, 480)
	-- Fase M: pestañas de misiones de hoy y logros. Fase R: tercera pestaña con el índice de criaturas.
	local tabHoy = button("📅 Hoy", Theme.Gold, { Size = UDim2.new(1 / 3, -7, 0, 38), ZIndex = 22 }, body)
	local tabLog = button("🏆 Logros", Theme.PanelSoft, { Size = UDim2.new(1 / 3, -7, 0, 38), Position = UDim2.new(1 / 3, 3, 0, 0), ZIndex = 22 }, body)
	local tabIdx = button("📖 Índice", Theme.PanelSoft, { Size = UDim2.new(1 / 3, -7, 0, 38), Position = UDim2.new(2 / 3, 7, 0, 0), ZIndex = 22 }, body)
	for _, d in ipairs(tabHoy:GetDescendants()) do if d:IsA("TextLabel") then d.ZIndex = 23 end end
	for _, d in ipairs(tabLog:GetDescendants()) do if d:IsA("TextLabel") then d.ZIndex = 23 end end
	for _, d in ipairs(tabIdx:GetDescendants()) do if d:IsA("TextLabel") then d.ZIndex = 23 end end
	local idxScroll = make("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 48), BackgroundTransparency = 1,
		ZIndex = 21, Visible = false, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
		BorderSizePixel = 0 }, body)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, idxScroll)
	local idxFirma = nil -- solo se repinta si cambia lo descubierto
	local function premioZona(i)
		local cfg = X.Indice or { Base = 1000, Exp = 1.6 }
		return math.floor(cfg.Base * i ^ cfg.Exp / 100 + 0.5) * 100
	end
	local function pintaIndice(s)
		local ind = type(s.indice) == "table" and s.indice or {}
		local zonas = type(s.indiceZonas) == "table" and s.indiceZonas or {}
		local total, tengo = 0, 0
		for _, b in ipairs(Config.Biomes) do
			for _, p in ipairs(b.pets) do
				total += 1
				if ind[p.name] then
					tengo += 1
				end
			end
		end
		tabIdx:FindFirstChildWhichIsA("TextLabel").Text = "📖 Índice " .. tengo .. "/" .. total
		local nz = 0
		for _ in pairs(zonas) do
			nz += 1
		end
		local firma = tengo .. "|" .. nz
		if firma == idxFirma then
			return
		end
		idxFirma = firma
		for _, c in ipairs(idxScroll:GetChildren()) do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		-- Fase S: al final, las criaturas de evento (sin premio de zona)
		local secciones = {}
		for i, b in ipairs(Config.Biomes) do
			table.insert(secciones, { b = b, i = i })
		end
		for _, b in ipairs(Config.EventBiomes or {}) do
			table.insert(secciones, { b = b, evento = true })
		end
		for orden, sx in ipairs(secciones) do
			local b, i = sx.b, sx.i or orden
			local n = 0
			for _, p in ipairs(b.pets) do
				if ind[p.name] then
					n += 1
				end
			end
			local hecha = not sx.evento and zonas[tostring(i)] == true
			local sec = make("Frame", { Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = orden,
				BackgroundColor3 = hecha and rgb(30, 70, 50) or Theme.PanelSoft, ZIndex = 22 }, idxScroll)
			corner(sec, 12)
			stroke(sec, hecha and Theme.Green or Theme.Outline, 3)
			make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10) }, sec)
			make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sec)
			label({ Text = (b.icon or "🌍") .. " " .. (b.nombre or ("Zona " .. i)) .. "   " .. n .. "/" .. #b.pets
					.. (sx.evento and "   · 🎉 de evento" or hecha and "   ✅ 💰 " .. abbrev(premioZona(i)) or ("   · completa: 💰 " .. abbrev(premioZona(i)))),
				Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 0, ZIndex = 23, TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = hecha and Theme.Green or Theme.White }, sec)
			local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
				LayoutOrder = 1, ZIndex = 22 }, sec)
			make("UIGridLayout", { CellSize = UDim2.fromOffset(98, 62), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
			for k, p in ipairs(b.pets) do
				local tiene = ind[p.name] == true
				local rar = Config.Rarities[p.rarity]
				local col = rar and rar.color or Theme.Muted
				local card = make("Frame", { BackgroundColor3 = tiene and Theme.Panel or rgb(18, 18, 30), LayoutOrder = k, ZIndex = 23 }, grid)
				corner(card, 10)
				stroke(card, tiene and col or Theme.Outline, 2)
				label({ Text = tiene and (p.icon or "🐾") or "❓", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 4), ZIndex = 24,
					TextStrokeTransparency = 1, TextTransparency = tiene and 0 or 0.5 }, card)
				label({ Text = tiene and p.name or "???", Size = UDim2.new(1, -6, 0, 20), Position = UDim2.fromOffset(3, 37), ZIndex = 24,
					Font = Theme.Body, TextColor3 = tiene and col or Theme.Muted }, card)
			end
		end
	end
	local rows = make("Frame", { Size = UDim2.new(1, 0, 1, -110), Position = UDim2.fromOffset(0, 48), BackgroundTransparency = 1, ZIndex = 21 }, body)
	local logScroll = make("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 48), BackgroundTransparency = 1,
		ZIndex = 21, Visible = false, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
		BorderSizePixel = 0 }, body)
	make("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 74), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, logScroll)
	make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, rows)
	local pie = label({ Text = "", Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 1, -52), ZIndex = 22, TextColor3 = Theme.Gold }, body)
	local reloj = label({ Text = "", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -22), ZIndex = 22, TextColor3 = Theme.Muted,
		Font = Theme.Body }, body)
	local resetAt = nil

	local function pinta(s)
		if type(s) ~= "table" or type(s.lista) ~= "table" then
			return
		end
		for _, c in ipairs(rows:GetChildren()) do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local hechas = 0
		for i, m in ipairs(s.lista) do
			if m.hecha then
				hechas += 1
			end
			local row = make("Frame", { Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = m.hecha and rgb(30, 70, 50) or Theme.PanelSoft, LayoutOrder = i,
				ZIndex = 22 }, rows)
			corner(row, 14)
			stroke(row, m.hecha and Theme.Green or Theme.Outline, 3)
			label({ Text = m.icono, Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(12, 16), ZIndex = 23, TextStrokeTransparency = 1 }, row)
			label({ Text = m.texto, Size = UDim2.new(1, -200, 0, 30), Position = UDim2.fromOffset(84, 12), ZIndex = 23,
				TextXAlignment = Enum.TextXAlignment.Left }, row)
			local barBg = make("Frame", { Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(84, 54), BackgroundColor3 = rgb(15, 16, 32),
				ZIndex = 23 }, row)
			corner(barBg, 11)
			local frac = m.meta > 0 and math.clamp(m.prog / m.meta, 0, 1) or 0
			local fill = make("Frame", { Size = UDim2.fromScale(math.max(frac, 0.02), 1), BackgroundColor3 = m.hecha and Theme.Green or Theme.Gold,
				ZIndex = 24 }, barBg)
			corner(fill, 11)
			label({ Text = m.prog .. " / " .. m.meta, Size = UDim2.new(1, 0, 1, -4), Position = UDim2.fromOffset(0, 2), ZIndex = 25 }, barBg)
			label({ Text = m.hecha and "✔ Hecha" or ("💰 " .. abbrev(m.coins)), Size = UDim2.fromOffset(100, 36),
				Position = UDim2.new(1, -110, 0, 28), ZIndex = 23, TextColor3 = m.hecha and Theme.Green or Theme.Gold }, row)
		end
		for _, c in ipairs(logScroll:GetChildren()) do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local nLog = 0
		for i, l in ipairs(s.logros or {}) do
			if l.hecho then
				nLog += 1
			end
			local card = make("Frame", { BackgroundColor3 = l.hecho and rgb(70, 55, 20) or Theme.PanelSoft, LayoutOrder = (l.hecho and 0 or 100) + i,
				ZIndex = 22 }, logScroll)
			corner(card, 12)
			stroke(card, l.hecho and Theme.Gold or Theme.Outline, 3)
			label({ Text = l.icono, Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 15), ZIndex = 23, TextStrokeTransparency = 1,
				TextTransparency = l.hecho and 0 or 0.45 }, card)
			label({ Text = l.nombre, Size = UDim2.new(1, -64, 0, 26), Position = UDim2.fromOffset(58, 8), ZIndex = 23,
				TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = l.hecho and Theme.Gold or Theme.White }, card)
			label({ Text = l.hecho and ("✔ Conseguido · 💰 " .. abbrev(l.coins)) or (((l.tipo == "rareza" or l.tipo == "granjaLlena") and "Pendiente" or (abbrev(l.prog) .. " / " .. abbrev(l.meta)))
					.. "  ·  💰 " .. abbrev(l.coins)),
				Size = UDim2.new(1, -64, 0, 22), Position = UDim2.fromOffset(58, 40), ZIndex = 23, Font = Theme.Body,
				TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.Muted }, card)
		end
		tabLog:FindFirstChildWhichIsA("TextLabel").Text = "🏆 Logros " .. nLog .. "/" .. #(s.logros or {})
		pcall(pintaIndice, s)
		pie.Text = s.bonus and "🌟 ¡Premio extra conseguido!" or ("🌟 Completa las " .. #s.lista .. " y ganas " .. abbrev(s.bonusCoins or 0) .. " más")
		local faltan = #s.lista - hechas
		misDot.Visible = faltan > 0
		misDot.Cuenta.Text = tostring(faltan)
		if s.resetIn then
			resetAt = os.clock() + s.resetIn
		end
	end

	local function verTab(cual)
		local hoy = cual == "hoy"
		rows.Visible, pie.Visible, reloj.Visible = hoy, hoy, hoy
		logScroll.Visible = cual == "logros"
		idxScroll.Visible = cual == "indice"
		tabHoy.BackgroundColor3 = hoy and Theme.Gold or Theme.PanelSoft
		tabLog.BackgroundColor3 = cual == "logros" and Theme.Gold or Theme.PanelSoft
		tabIdx.BackgroundColor3 = cual == "indice" and Theme.Gold or Theme.PanelSoft
	end
	tabHoy.Activated:Connect(function()
		verTab("hoy")
	end)
	tabLog.Activated:Connect(function()
		verTab("logros")
	end)
	tabIdx.Activated:Connect(function()
		verTab("indice")
	end)
	misBtn.Activated:Connect(function()
		open("misiones")
		if openName == "misiones" and estadoF then
			task.spawn(function()
				local okE, s = pcall(estadoF.InvokeServer, estadoF)
				if okE then
					pinta(s)
				end
			end)
		end
	end)
	do
		local okMenu, SlopMenu = pcall(function()
			return require(ReplicatedStorage:WaitForChild("SlopUI"):WaitForChild("Menu", 10))
		end)
		if okMenu and SlopMenu then
			SlopMenu.Registrar("Misiones", function()
				open("misiones")
				if openName == "misiones" and estadoF then
					local okE, s = pcall(estadoF.InvokeServer, estadoF)
					if okE then
						pinta(s)
					end
				end
			end)
			misDot:GetPropertyChangedSignal("Visible"):Connect(function()
				SlopMenu.Aviso("Misiones", misDot.Visible)
			end)
			SlopMenu.Aviso("Misiones", misDot.Visible)
		end
	end
	if cambiaE then
		cambiaE.OnClientEvent:Connect(pinta)
	end
	task.spawn(function()
		if estadoF then
			local okE, s = pcall(estadoF.InvokeServer, estadoF)
			if okE then
				pinta(s)
			end
		end
		while true do
			task.wait(1)
			if resetAt then
				local left = math.max(0, math.floor(resetAt - os.clock()))
				reloj.Text = string.format("Nuevas misiones en %d h %02d min", left // 3600, (left % 3600) // 60)
				if left == 0 and estadoF then
					resetAt = nil
					task.wait(3)
					local okE, s = pcall(estadoF.InvokeServer, estadoF)
					if okE then
						pinta(s)
					end
				end
			end
		end
	end)
end

-- =====================================================================
-- 🎁 REGALOS POR TIEMPO JUGADO (fase T). Arriba a la izquierda, debajo del engranaje.
-- =====================================================================
task.spawn(function()
	local rf = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RegaloTiempo", 30)
	if not rf then
		return
	end
	local chip = scaled(make("TextButton", { Name = "RegaloTiempo", Text = "", AutoButtonColor = true, Position = UDim2.fromOffset(12, 116),
		Size = UDim2.fromOffset(190, 46), BackgroundColor3 = rgb(40, 40, 46), ZIndex = 5 }, gui))
	corner(chip, 14)
	local chipStroke = stroke(chip, rgb(8, 8, 10), 4)
	local txt = label({ Text = "🎁 ...", Size = UDim2.new(1, -14, 1, -10), Position = UDim2.fromOffset(7, 5), ZIndex = 6 }, chip)
	local est, at = nil, os.clock()
	local function pide(accion)
		local ok, s = pcall(rf.InvokeServer, rf, accion)
		if ok and type(s) == "table" then
			est, at = s, os.clock()
		end
	end
	local ocupado = false
	chip.Activated:Connect(function()
		if ocupado or not est or est.fin then
			return
		end
		if (est.faltan or 1) - (os.clock() - at) <= 0 then
			ocupado = true
			pide("recoger")
			ocupado = false
		end
	end)
	pide()
	local ultimaSync = os.clock()
	while chip.Parent do
		if os.clock() - ultimaSync > 20 then
			ultimaSync = os.clock()
			pide()
		end
		if not est then
			chip.Visible = false
		elseif est.fin then
			chip.Visible = false
			break
		else
			-- mientras sale la guía de inicio (mismo sitio en pantallas estrechas) no se enseña; el tiempo sigue contando
			chip.Visible = not tutGui.Visible
			local left = math.max(0, math.ceil((est.faltan or 0) - (os.clock() - at)))
			if left <= 0 then
				txt.Text = "🎁 ¡Recoger! +" .. abbrev(est.coins or 0)
				chip.BackgroundColor3 = Theme.Green
				chipStroke.Color = Theme.Outline
				chip.Rotation = math.sin(os.clock() * 8) * 3
			else
				txt.Text = string.format("🎁 Regalo %d/%d en %d:%02d", est.sig, est.total, left // 60, left % 60)
				chip.BackgroundColor3 = rgb(40, 40, 46)
				chipStroke.Color = rgb(8, 8, 10)
				chip.Rotation = 0
			end
		end
		task.wait(0.1)
	end
end)

while not workspace.CurrentCamera do
	task.wait()
end
updateScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
local ok, s = pcall(function()
	return R.Estado:InvokeServer()
end)
if ok then
	apply(s)
end
