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
local bar = scaled(make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0.72, 0),
	Size = UDim2.fromOffset(3 * 56 + 2 * 8, 56), BackgroundTransparency = 1 }, gui))
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, bar)
local function roundButton(icon, a, order)
	local b = make("TextButton", { Text = "", AutoButtonColor = true, Size = UDim2.fromOffset(56, 56), BackgroundColor3 = a,
		LayoutOrder = order }, bar)
	corner(b, 28)
	stroke(b, Theme.Outline, 3)
	local l = label({ Text = icon, TextStrokeTransparency = 1, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.19, 0.19) }, b)
	return b, l
end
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
	end)
	local body = make("Frame", { Size = UDim2.new(1, -40, 1, -74), Position = UDim2.fromOffset(20, 62), BackgroundTransparency = 1,
		ZIndex = 21 }, w)
	windows[name] = w
	return body
end
local function open(name)
	for n, w in pairs(windows) do
		w.Visible = (n == name) and not w.Visible
	end
	openName = windows[name] and windows[name].Visible and name or nil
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
	musicBtn.BackgroundColor3 = musicOn and rgb(60, 200, 140) or rgb(90, 90, 110)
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

-- =====================================================================
-- GUÍA DE INICIO
-- =====================================================================
local tutGui = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(460, 74),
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

local function refreshTutorial()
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
	tutGui.Visible = not Lighting:GetAttribute("Cinematica")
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
