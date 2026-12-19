-- LocalScript: StarterPlayerScripts/PopupsProximidad  (Remaster F9)
-- Al acercarte a una tienda, máquina, incubadora, granja, puesto o portal aparece UNA tarjeta pequeña con:
-- nombre, qué es, qué puedes comprar, qué puedes vender o intercambiar, para qué sirve y un botón para usarlo.
-- Solo visual: el botón dispara el MISMO ProximityPrompt que ya existía (InputHoldBegin/End), así que el
-- servidor sigue validando todo igual. Nunca hay dos tarjetas a la vez: siempre la del punto más cercano.
-- ALPHA 1.3: es la ÚNICA interfaz de interacción. Los ProximityPrompt pasan a estilo Custom en este cliente, así que no
-- sale el recuadro gris de Roblox; las teclas (E, R), el mando y el toque siguen funcionando igual.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local PrioridadUI = require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI"))
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local rgb = Color3.fromRGB

local PANEL, PANEL2, INK = rgb(22, 24, 46), rgb(34, 38, 68), rgb(10, 10, 25)
local WHITE, MUTED = rgb(255, 255, 255), rgb(170, 175, 210)

-- Qué es cada sitio. La clave se busca en el nombre del modelo (de más concreta a más general).
local INFO = {
	{ k = "Fuerza_", icon = "💪", tipo = "MÁQUINA DE FUERZA", color = rgb(255, 110, 70),
		funcion = "Entrena Fuerza mientras la usas: lanzas más lejos", compra = "Mejora de rango (Hierro → Divino) con monedas",
		vende = "—" },
	{ k = "Agilidad_", icon = "⚡", tipo = "MÁQUINA DE AGILIDAD", color = rgb(30, 210, 160),
		funcion = "Entrena Agilidad: más velocidad en la carrera", compra = "Mejora de rango (Hierro → Divino) con monedas",
		vende = "—" },
	{ k = "Dureza_", icon = "🛡️", tipo = "ZONA DE DUREZA", color = rgb(150, 110, 255),
		funcion = "Entrena Dureza: aguantas más golpes en la carrera", compra = "Mejora de rango (Hierro → Divino) con monedas",
		vende = "—" },
	{ k = "Incubadora_", icon = "🥚", tipo = "INCUBADORA", color = rgb(255, 200, 60),
		funcion = "Abre huevos y descubre criaturas de cualquier rareza", compra = "Huevos Brillante, Dorado y Cósmico",
		vende = "Las criaturas repetidas se venden en 🐾 Mascotas" },
	{ k = "TiendaPremium", icon = "💎", tipo = "TIENDA PREMIUM", color = rgb(90, 230, 140),
		funcion = "Mejoras con Robux para ir más rápido", compra = "x2 Suerte, x2 Monedas, Huevo Cósmico, saco de monedas",
		vende = "—" },
	{ k = "TiendaMonedas", icon = "💰", tipo = "TIENDA DE MONEDAS", color = rgb(255, 204, 51),
		funcion = "Gasta tus monedas en objetos para lanzar", compra = "Lanzables y objetos de la tienda",
		vende = "—" },
	{ k = "Puesto_Auto", icon = "🤖", tipo = "PASES DE JUEGO", color = rgb(60, 200, 255),
		funcion = "Automatiza el lanzamiento o el entrenamiento", compra = "Auto-lanzar y Auto-entrenar (Robux)", vende = "—" },
	{ k = "Puesto_Biomas", icon = "🌍", tipo = "MAPA DE BIOMAS", color = rgb(60, 200, 255),
		funcion = "Elige en qué bioma corres y qué criaturas pueden salir", compra = "Desbloquea biomas al llegar más lejos",
		vende = "—" },
	{ k = "Puesto_Rebirth", icon = "🔄", tipo = "ALTAR DE REBIRTH", color = rgb(170, 90, 255),
		funcion = "Renace: pierdes las estadísticas y ganas un multiplicador", compra = "Multiplicador permanente de monedas",
		vende = "Tus estadísticas a cambio del bonus" },
	{ k = "Ruleta", icon = "🎡", tipo = "RULETA DE LA SUERTE", color = rgb(255, 120, 180),
		funcion = "Gira y gana premios", compra = "Tiradas de ruleta", vende = "—" },
	{ k = "Parcela", icon = "🏡", tipo = "GRANJA", color = rgb(120, 220, 90),
		funcion = "Tus criaturas generan monedas cada segundo aquí", compra = "Más aforo y decoración para la granja",
		vende = "Coloca, quita o vende criaturas" },
	{ k = "Mirador", icon = "🔭", tipo = "MIRADOR", color = rgb(140, 200, 255),
		funcion = "Mira todo el mapa con el catalejo", compra = "—", vende = "—" },
	{ k = "Flotante", icon = "🌀", tipo = "PORTAL DE VIAJE", color = rgb(120, 170, 255),
		funcion = "Viaja al instante", compra = "—", vende = "—" },
}

local function infoFor(model)
	local name = model and model.Name or ""
	for _, i in ipairs(INFO) do
		if name:find(i.k, 1, true) then
			return i
		end
	end
	return nil
end
-- Sitios que no están en la lista: tarjeta sencilla con lo que dice el propio prompt
local GENERICA = { icon = "✨", tipo = "INTERACTUAR", color = rgb(120, 200, 255), funcion = "", compra = "—", vende = "—" }
local EMOTES = { icon = "💃", tipo = "ESCENARIO", color = rgb(255, 130, 210), funcion = "Elige un baile y luce a tu personaje", compra = "—", vende = "—" }

-- ---------------------------------------------------------------------
-- Registro de puntos (prompts de modelos conocidos)
-- ---------------------------------------------------------------------
local points = {} -- model -> { model, info, prompts = {} }
local function promptPos(pr)
	local p = pr.Parent
	if p:IsA("Attachment") then
		return p.WorldPosition
	elseif p:IsA("BasePart") then
		return p.Position
	elseif p:IsA("Model") then
		return p:GetPivot().Position
	end
	return nil
end
local function addPrompt(pr)
	if not pr:IsA("ProximityPrompt") then
		return
	end
	pr.Style = Enum.ProximityPromptStyle.Custom -- sin recuadro gris (solo en este cliente)
	pr:GetPropertyChangedSignal("Style"):Connect(function()
		if pr.Style ~= Enum.ProximityPromptStyle.Custom then
			pr.Style = Enum.ProximityPromptStyle.Custom
		end
	end)
	local model = pr:FindFirstAncestorOfClass("Model")
	local info = infoFor(model)
	if not info then
		info = pr:GetAttribute("AbreEmotes") and EMOTES or GENERICA
		model = pr.Parent
	end
	if not model then
		return
	end
	local pt = points[model]
	if not pt then
		pt = { model = model, info = info, prompts = {} }
		points[model] = pt
	end
	table.insert(pt.prompts, pr)
	table.sort(pt.prompts, function(a, b) -- la acción principal (E) primero
		return (a.KeyboardKeyCode == Enum.KeyCode.E and 0 or 1) < (b.KeyboardKeyCode == Enum.KeyCode.E and 0 or 1)
	end)
	pr.AncestryChanged:Connect(function()
		if not pr:IsDescendantOf(workspace) then
			local i = table.find(pt.prompts, pr)
			if i then
				table.remove(pt.prompts, i)
			end
			if #pt.prompts == 0 then
				points[model] = nil
			end
		end
	end)
end
for _, d in ipairs(workspace:GetDescendants()) do
	addPrompt(d)
end
workspace.DescendantAdded:Connect(addPrompt)
-- Prompts que Roblox da por activos ahora mismo: son los que responden a la tecla, y mandan sobre la distancia
local activos = {}
local PPS = game:GetService("ProximityPromptService")
PPS.PromptShown:Connect(function(pr)
	activos[pr] = true
end)
PPS.PromptHidden:Connect(function(pr)
	activos[pr] = nil
end)

-- ---------------------------------------------------------------------
-- Tarjeta
-- ---------------------------------------------------------------------
local function make(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props or {}) do
		i[k] = v
	end
	i.Parent = parent
	return i
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local clickSnd = make("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.12 }, SoundService)
local function ping(pitch)
	clickSnd.PlaybackSpeed = pitch or 1.4
	SoundService:PlayLocalSound(clickSnd)
end

local gui = make("ScreenGui", { Name = "PopupsProximidad", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 4,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), Size = UDim2.fromOffset(380, 132),
	BackgroundTransparency = 1 }, gui)
local uiScale = make("UIScale", {}, holder)
local card = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = PANEL, BackgroundTransparency = 0.06,
	Visible = false }, holder)
make("UICorner", { CornerRadius = UDim.new(0, 16) }, card)
local stroke = make("UIStroke", { Thickness = 2.5, Color = WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(PANEL2, PANEL) }, card)
local popScale = make("UIScale", { Scale = 1 }, card)
-- sombra: marco oscuro desplazado debajo de la tarjeta
local under = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 5), Size = UDim2.new(1, 6, 1, 6),
	BackgroundColor3 = INK, BackgroundTransparency = 1, ZIndex = 0 }, holder)
make("UICorner", { CornerRadius = UDim.new(0, 18) }, under)

-- franja de color e icono
local band = make("Frame", { Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, card)
local iconBg = make("Frame", { Position = UDim2.fromOffset(16, 14), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = WHITE }, card)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, iconBg)
make("UIStroke", { Color = INK, Thickness = 2 }, iconBg)
local icon = make("TextLabel", { Size = UDim2.fromScale(0.72, 0.72), Position = UDim2.fromScale(0.14, 0.14), BackgroundTransparency = 1,
	Text = "", TextScaled = true, Font = Enum.Font.FredokaOne }, iconBg)
local tipo = make("TextLabel", { Position = UDim2.fromOffset(72, 12), Size = UDim2.new(1, -84, 0, 14), BackgroundTransparency = 1,
	Text = "", TextColor3 = MUTED, Font = Enum.Font.GothamBold, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left }, card)
local title = make("TextLabel", { Position = UDim2.fromOffset(72, 27), Size = UDim2.new(1, -84, 0, 24), BackgroundTransparency = 1,
	Text = "", TextColor3 = WHITE, Font = Enum.Font.FredokaOne, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left }, card)
make("UIStroke", { Color = INK, Thickness = 1.5 }, title)
local funcion = make("TextLabel", { Position = UDim2.fromOffset(72, 52), Size = UDim2.new(1, -84, 0, 14), BackgroundTransparency = 1,
	Text = "", TextColor3 = WHITE, Font = Enum.Font.Gotham, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left }, card)
local function row(y, label)
	local l = make("TextLabel", { Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -28, 0, 13), BackgroundTransparency = 1,
		Text = "", RichText = true, TextColor3 = WHITE, Font = Enum.Font.Gotham, TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left }, card)
	return l
end
local compraL = row(72)
local vendeL = row(88)
local btnRow = make("Frame", { Position = UDim2.new(0, 16, 1, -30), Size = UDim2.new(1, -28, 0, 24), BackgroundTransparency = 1 }, card)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, btnRow)
local keyHint = make("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -8), Size = UDim2.fromOffset(70, 14),
	BackgroundTransparency = 1, Text = "", TextColor3 = MUTED, Font = Enum.Font.GothamBold, TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Right }, card)

-- Fundido de toda la tarjeta (cada pieza vuelve a su transparencia original)
local BASE = setmetatable({}, { __mode = "k" })
local PROPS = { Frame = { "BackgroundTransparency" }, TextLabel = { "TextTransparency", "BackgroundTransparency" },
	TextButton = { "TextTransparency", "BackgroundTransparency" }, UIStroke = { "Transparency" } }
local function fade(a, t)
	local list = card:GetDescendants()
	table.insert(list, card)
	for _, d in ipairs(list) do
		local props = PROPS[d.ClassName]
		if props then
			local b = BASE[d]
			if not b then
				b = {}
				for _, p in ipairs(props) do
					b[p] = d[p]
				end
				BASE[d] = b
			end
			local goal = {}
			for p, v in pairs(b) do
				goal[p] = v + (1 - v) * a
			end
			if t <= 0 then
				for p, v in pairs(goal) do
					d[p] = v
				end
			else
				tween(d, t, goal)
			end
		end
	end
end
fade(1, 0)

local function hex(c)
	return string.format("#%02X%02X%02X", c.R * 255, c.G * 255, c.B * 255)
end

-- Dispara el prompt de verdad (el servidor valida como siempre)
local function trigger(pr)
	if not (pr and pr.Parent and pr.Enabled) then
		return
	end
	ping(1.1)
	task.spawn(function()
		pcall(function()
			pr:InputHoldBegin()
			task.wait(math.max(pr.HoldDuration, 0) + 0.05)
			pr:InputHoldEnd()
		end)
	end)
end

local current, buttons = nil, {}
local function fill(pt)
	local info = pt.info
	local main = pt.prompts[1]
	icon.Text = info.icon
	tipo.Text = info.tipo
	local nombre = main and main.ObjectText ~= "" and main.ObjectText or pt.model.Name
	title.Text = nombre
	funcion.Text = info.funcion ~= "" and info.funcion or (main and main.ActionText or "")
	local c = info.color
	stroke.Color = c
	band.BackgroundColor3 = c
	iconBg.BackgroundColor3 = c:Lerp(WHITE, 0.25)
	compraL.Text = '<font color="' .. hex(c) .. '"><b>COMPRA</b></font>  ' .. info.compra
	vendeL.Text = '<font color="' .. hex(c) .. '"><b>VENDE / CAMBIA</b></font>  ' .. info.vende
	compraL.Visible, vendeL.Visible = info.compra ~= "—", info.vende ~= "—"
	for _, b in ipairs(buttons) do
		b:Destroy()
	end
	buttons = {}
	local i = 0
	for _, pr in ipairs(pt.prompts) do
		if not pr.Enabled then
			continue
		end
		i += 1
		if i > 2 then
			break
		end
		local b = make("TextButton", { Size = UDim2.fromOffset(170, 24), BackgroundColor3 = i == 1 and c or PANEL2,
			Text = (UserInputService.KeyboardEnabled and "[" .. pr.KeyboardKeyCode.Name .. "] " or "▶ ") .. pr.ActionText, TextColor3 = i == 1 and INK or WHITE, Font = Enum.Font.GothamBold,
			TextScaled = true, AutoButtonColor = false, LayoutOrder = i }, btnRow)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
		make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, b)
		if i ~= 1 then
			make("UIStroke", { Color = c, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		end
		local bs = make("UIScale", {}, b)
		b.MouseEnter:Connect(function()
			tween(bs, 0.12, { Scale = 1.06 }, Enum.EasingStyle.Back)
		end)
		b.MouseLeave:Connect(function()
			tween(bs, 0.12, { Scale = 1 })
		end)
		b.MouseButton1Down:Connect(function()
			tween(bs, 0.06, { Scale = 0.94 })
		end)
		b.Activated:Connect(function()
			tween(bs, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
			trigger(pr)
		end)
		table.insert(buttons, b)
	end
	keyHint.Text = "" -- (la tecla va en cada botón)
end

local shown = false
local function show(pt)
	if pt == current then
		return
	end
	if pt and current and shown then
		-- cambio de sitio: fundido rápido del contenido
		current = pt
		fade(0.6, 0.08)
		task.delay(0.08, function()
			if current == pt then
				fill(pt)
				fade(0, 0.12)
				popScale.Scale = 0.96
				tween(popScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
		ping(1.6)
		return
	end
	current = pt
	if pt then
		fill(pt)
		shown = true
		card.Visible = true
		popScale.Scale = 0.85
		card.Position = UDim2.fromOffset(0, 14)
		fade(0, 0.18)
		tween(card, 0.18, { Position = UDim2.fromOffset(0, 0) })
		tween(popScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(under, 0.18, { BackgroundTransparency = 0.55 })
		ping(1.45)
	else
		shown = false
		fade(1, 0.14)
		tween(card, 0.14, { Position = UDim2.fromOffset(0, 10) })
		tween(popScale, 0.14, { Scale = 0.92 })
		tween(under, 0.14, { BackgroundTransparency = 1 })
		task.delay(0.15, function()
			if not shown then
				card.Visible = false
			end
		end)
	end
end

-- Microanimación: el icono respira
task.spawn(function()
	local t = 0
	while true do
		t += task.wait(0.05)
		if shown then
			icon.Rotation = math.sin(t * 3) * 6
		end
	end
end)

-- Escala según pantalla (como el resto del HUD)
local function rescale()
	local cam = workspace.CurrentCamera
	if cam then
		local v = cam.ViewportSize
		-- encima del botón JUGAR (92 de alto, 18 de margen y el latido), que tiene su propia escala
		holder.Position = UDim2.new(0.5, 0, 1, -(26 + 98 * math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.25)))
		uiScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.62, 1.15)
	end
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

-- Bucle ligero (5 veces por segundo): el sitio más cercano dentro de su radio
local function blocked()
	if player:GetAttribute("VentanaAbierta") or player:GetAttribute("Activity") then
		return true -- con una ventana abierta o usando un aparato no hace falta la tarjeta
	end
	local main = pg:FindFirstChild("MainUI")
	if main and main:IsA("ScreenGui") and not main.Enabled then
		return true -- cinemáticas (carrera, revelado, intro): fuera
	end
	local ocupado, que = PrioridadUI.Ocupado() -- tienda, mejoras, menús, pantalla de inicio...
	return ocupado and que ~= "Celebracion" and que ~= "Ruleta"
end
while true do
	task.wait(0.2)
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	local best, bestD = nil, math.huge
	if root and not blocked() then
		local pos = root.Position
		for _, pt in pairs(points) do
			for _, pr in ipairs(pt.prompts) do
				if pr.Enabled then
					local pp = promptPos(pr)
					if pp then
						local d = (pp - pos).Magnitude - (activos[pr] and 30 or 0)
						local r = math.max(pr.MaxActivationDistance + 4, 12)
						if d < r and d < bestD then
							best, bestD = pt, d
						end
					end
				end
			end
		end
	end
	-- histeresis: el actual se mantiene hasta 3 studs más lejos para que no parpadee entre dos sitios juntos
	if current and best and best ~= current and root then
		for _, pr in ipairs(current.prompts) do
			local pp = promptPos(pr)
			local d = pp and (pp - root.Position).Magnitude - (activos[pr] and 30 or 0)
			if d and d < math.max(pr.MaxActivationDistance + 4, 12) and d < bestD + 3 then
				best = current
			end
		end
	end
	if (best ~= nil) ~= (player:GetAttribute("TarjetaInteraccion") == true) then
		player:SetAttribute("TarjetaInteraccion", best ~= nil or nil) -- ClientUI esconde su aviso de zona
	end
	show(best)
end
