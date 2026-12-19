-- LocalScript: StarterPlayerScripts/TiendaCliente (fase 3)
-- 💎 Tienda+ (boosts, huevos exclusivos, huevo de evento, Robux, vender) y 🤝 trades.
-- Abrir un huevo es una escena propia: el huevo cae, tiembla, revienta y sale la criatura con el revelado en incógnito.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TiendaFunc = Remotes:WaitForChild("Tienda", math.huge)
local TiendaAviso = Remotes:WaitForChild("TiendaAviso")
local TradeFunc = Remotes:WaitForChild("Trade")
local TradeAviso = Remotes:WaitForChild("TradeAviso")
local DataUpdated = Remotes:WaitForChild("DataUpdated")
local Revelado = require(script.Parent:WaitForChild("Revelado"))
local HuevosModelo = require(ReplicatedStorage:WaitForChild("HuevosModelo"))
local AnimeFX = require(script.Parent:WaitForChild("AnimeFX"))
local Presentacion = require(script.Parent:WaitForChild("Presentacion"))
-- Coreografía de apertura por rareza (solo visual). Si falta o falla, la escena sigue como antes.
local okAR, AperturaRareza = pcall(function()
	return require(script.Parent:WaitForChild("AperturaRareza", 10))
end)
if not okAR then
	AperturaRareza = nil
end
local function ar(fn, ...)
	if AperturaRareza and AperturaRareza[fn] then
		local ok, res = pcall(AperturaRareza[fn], ...)
		if not ok then
			warn("[AperturaRareza] " .. fn .. ": " .. tostring(res))
			return nil
		end
		return res
	end
end
local M3D = ReplicatedStorage:FindFirstChild("Mascotas3D")
local Modelos3D = M3D and require(M3D.Modelos)
local PetAnimator3D = M3D and require(M3D.PetAnimator)
local PetVisuals3D = M3D and require(M3D.PetVisuals)
local T = Config.Tienda
local camera = workspace.CurrentCamera

local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(24, 22, 38)
local PANEL = Color3.fromRGB(36, 33, 58)
local GOLD = Color3.fromRGB(255, 205, 60)
local GREEN = Color3.fromRGB(70, 200, 110)
local RED = Color3.fromRGB(235, 80, 90)
local FONT = Enum.Font.FredokaOne

local coins = 0
local fichas = 0
-- ALPHA 1.4: los huevos son la portada de la tienda. Con Config.Tienda.HuevosSoloEnIncubadora = true vuelven a venderse solo en las incubadoras
local eggAccess = not T.HuevosSoloEnIncubadora

-- =====================================================================
-- UTILIDADES
-- =====================================================================
local function make(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props or {}) do
		i[k] = v
	end
	i.Parent = parent
	return i
end

local function tween(obj, t, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function corner(p, r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 12) }, p)
end

local function stroke(p, color, th)
	return make("UIStroke", { Color = color or Color3.fromRGB(10, 10, 20), Thickness = th or 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
end

local function label(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = FONT, TextColor3 = WHITE, TextScaled = true, Size = UDim2.fromScale(1, 1) }, parent)
	for k, v in pairs(props) do
		if k ~= "NoStroke" then
			l[k] = v
		end
	end
	if not props.NoStroke then
		make("UIStroke", { Thickness = 1.5, Color = Color3.fromRGB(15, 10, 25) }, l)
	end
	return l
end

local function shade(c, k)
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

-- Botón con gradiente, borde y animación al pasar/pulsar
local function button(parent, text, color, size, pos, onClick)
	local b = make("TextButton", { Size = size, Position = pos or UDim2.new(), BackgroundColor3 = WHITE, AutoButtonColor = false, Text = "",
		BorderSizePixel = 0 }, parent)
	corner(b, 10)
	stroke(b, Color3.fromRGB(8, 8, 10), 4)
	local grad = make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(WHITE, 0.25), shade(color, 0.8)) }, b)
	local sc = make("UIScale", {}, b)
	local l = label({ Text = text, Size = UDim2.new(1, -10, 1, -8), Position = UDim2.fromOffset(5, 4), ZIndex = b.ZIndex + 1 }, b)
	b.MouseEnter:Connect(function()
		tween(sc, 0.12, { Scale = 1.06 })
	end)
	b.MouseLeave:Connect(function()
		tween(sc, 0.12, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function()
		tween(sc, 0.08, { Scale = 0.94 })
	end)
	b.MouseButton1Up:Connect(function()
		tween(sc, 0.12, { Scale = 1 })
	end)
	if onClick then
		b.Activated:Connect(onClick)
	end
	local api = { button = b, label = l }
	function api.set(txt, col)
		if txt then
			l.Text = txt
		end
		if col then
			grad.Color = ColorSequence.new(col:Lerp(WHITE, 0.25), shade(col, 0.8))
		end
	end
	return api
end

local gui = make("ScreenGui", { Name = "TiendaGui", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling },
	player:WaitForChild("PlayerGui"))

-- Avisos cortos abajo en el centro
local toastHolder = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -230), Size = UDim2.fromOffset(520, 200),
	BackgroundTransparency = 1 }, gui)
make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 6) }, toastHolder)
local function toast(msg, color)
	local f = make("Frame", { Size = UDim2.fromOffset(460, 40), BackgroundColor3 = DARK, BackgroundTransparency = 0.1 }, toastHolder)
	corner(f, 12)
	stroke(f, color or GOLD, 2)
	local l = label({ Text = msg, Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), TextColor3 = color or WHITE }, f)
	local sc = make("UIScale", { Scale = 0.5 }, f)
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(2.6, function()
		tween(f, 0.3, { BackgroundTransparency = 1 })
		tween(l, 0.3, { TextTransparency = 1 })
		task.wait(0.32)
		f:Destroy()
	end)
end

local function fmtTime(s)
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function petIcon(name)
	local pet = Formulas.FindPet(name)
	return pet and pet.icon or "🐾"
end

local function rarityColor(r)
	return (Config.Rarities[r] or Config.Rarities.Comun).color
end

-- =====================================================================
-- HUD: botones abajo a la izquierda + boosts activos
-- =====================================================================
local hud = make("Frame", { Name = "HUDTienda", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -14), Size = UDim2.fromOffset(300, 150),
	BackgroundTransparency = 1 }, gui)
local boostStrip = make("Frame", { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 }, hud)
-- Fase F: este bloque era el único del HUD sin escala. En móvil la fila de boosts quedaba encima del panel de
-- stats; ahora escala igual que ClientUI, HUDExtra y BotonJugar (1280x720 de referencia, entre 0.55 y 1.25).
do
	local hudScale = make("UIScale", {}, hud)
	local function scaleHud()
		local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
		if v then
			hudScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.25)
		end
	end
	scaleHud()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(scaleHud)
end
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom }, boostStrip)

local openShop, openTrade -- (más abajo)
local shopBtn = button(hud, "💎 Tienda+", Color3.fromRGB(150, 90, 255), UDim2.fromOffset(150, 52), UDim2.fromOffset(0, 92), function()
	eggAccess = not T.HuevosSoloEnIncubadora
	openShop()
end)
local tradeBtn = button(hud, "🤝 Trade", Color3.fromRGB(60, 170, 255), UDim2.fromOffset(130, 52), UDim2.fromOffset(158, 92), function()
	openTrade()
end)
-- Remodelación F5: Tienda+ y Trade se abren desde el menú agrupado (MenuSLOP); la fila de boosts se queda
do
	local okMenu, SlopMenu = pcall(function()
		return require(ReplicatedStorage:WaitForChild("SlopUI"):WaitForChild("Menu", 10))
	end)
	if okMenu and SlopMenu then
		SlopMenu.Registrar("TiendaPlus", function()
			eggAccess = not T.HuevosSoloEnIncubadora
			openShop(eggAccess and "Huevos" or nil)
		end)
		SlopMenu.Registrar("Trade", function()
			openTrade()
		end)
		SlopMenu.Retirar(shopBtn.button)
		SlopMenu.Retirar(tradeBtn.button)
		local function evento()
			SlopMenu.Aviso("TiendaPlus", ReplicatedStorage:GetAttribute("Evento") and true or false)
		end
		ReplicatedStorage:GetAttributeChangedSignal("Evento"):Connect(evento)
		evento()
	end
end
local okSlopIconos, SlopIconos = pcall(function()
	return require(ReplicatedStorage:WaitForChild("SlopUI", 15):WaitForChild("Iconos", 5))
end)
if okSlopIconos and SlopIconos then
	for _, it in ipairs({ { shopBtn, "Diamante", "Tienda+" }, { tradeBtn, "Cambio", "Trade" } }) do
		local api = it[1]
		api.label.Text = it[3]
		api.label.Size = UDim2.new(1, -52, 1, -8)
		api.label.Position = UDim2.fromOffset(46, 4)
		make("UIStroke", { Color = Color3.fromRGB(8, 8, 10), Thickness = 2.5, LineJoinMode = Enum.LineJoinMode.Round }, api.label)
		local holder = make("Frame", { Size = UDim2.fromOffset(38, 38), Position = UDim2.new(0, 6, 0.5, -19), BackgroundTransparency = 1,
			ZIndex = api.button.ZIndex + 1 }, api.button)
		local ic = SlopIconos.Draw(it[2], holder)
		ic.ZIndex = holder.ZIndex
		SlopIconos.FixZ(ic)
	end
end
-- Brillo que recorre el botón de la tienda
do
	local shine = make("Frame", { Size = UDim2.new(0.25, 0, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.6, BorderSizePixel = 0,
		ZIndex = 3 }, shopBtn.button)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(1, 1) }), Rotation = 20 }, shine)
	shopBtn.button.ClipsDescendants = true
	task.spawn(function()
		while shine.Parent do
			shine.Position = UDim2.fromScale(-0.3, 0)
			tween(shine, 0.7, { Position = UDim2.fromScale(1.1, 0) })
			task.wait(3.5)
		end
	end)
end

-- Fase P: Suerte y Entreno ya salen arriba (HUDExtra, junto al evento); aquí solo el de monedas, que HUDExtra no enseña.
-- Antes salían dos veces en pantalla.
local BOOST_ICON = { BoostMonedas = { "💰", Color3.fromRGB(255, 170, 40) } }
local chips = {}
local function chip(key, icon, color)
	local c = chips[key]
	if not c then
		local f = make("Frame", { Size = UDim2.fromOffset(92, 32), BackgroundColor3 = DARK, BackgroundTransparency = 0.15 }, boostStrip)
		corner(f, 10)
		stroke(f, color, 2)
		local l = label({ Text = "", Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), TextColor3 = color }, f)
		c = { frame = f, label = l }
		chips[key] = c
		local sc = make("UIScale", { Scale = 0.3 }, f)
		tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	return c
end
local function dropChip(key)
	if chips[key] then
		chips[key].frame:Destroy()
		chips[key] = nil
	end
end

task.spawn(function()
	while true do
		local now = workspace:GetServerTimeNow()
		for attr, info in pairs(BOOST_ICON) do
			local t = player:GetAttribute(attr)
			if typeof(t) == "number" and t > now then
				chip(attr, info[1], info[2]).label.Text = info[1] .. " x2 " .. fmtTime(t - now)
			else
				dropChip(attr)
			end
		end
		-- Fase V: bonus por amigos en el servidor (+10 % cada uno, máx. 3)
		local amigos = math.clamp(tonumber(player:GetAttribute("AmigosAqui")) or 0, 0, 3)
		if amigos > 0 then
			chip("Amigos", "👥", Color3.fromRGB(90, 200, 255)).label.Text = "👥 +" .. amigos * 10 .. "%"
		else
			dropChip("Amigos")
		end
		if fichas > 0 then
			chip("Fichas", "🎉", Color3.fromRGB(255, 140, 60)).label.Text = "🎉 x" .. fichas
		else
			dropChip("Fichas")
		end
		task.wait(0.5)
	end
end)

-- =====================================================================
-- VENTANA DE LA TIENDA
-- =====================================================================
local backdrop = make("Frame", { Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Visible = false,
	ZIndex = 5 }, gui)
local shop = make("Frame", { Name = "Tienda", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(880, 560), Active = true,
	BackgroundColor3 = PANEL, Visible = false, ZIndex = 6 }, gui)
corner(shop, 18)
stroke(shop, Color3.fromRGB(150, 90, 255), 4)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 50, 100), Color3.fromRGB(28, 26, 46)) }, shop)
local shopScale = make("UIScale", {}, shop)
local function fitScale()
	local vp = camera.ViewportSize
	return math.clamp(math.min(vp.X / 940, vp.Y / 620), 0.5, 1.15)
end

-- ALPHA 1.4: cabecera de color con un brillo que la recorre
do
	local cab = make("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = WHITE, ClipsDescendants = true, ZIndex = 6 }, shop)
	corner(cab, 18)
	make("UIGradient", { Rotation = 8, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 60)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(235, 80, 170)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 80, 240)) }) }, cab)
	local brillo = make("Frame", { Size = UDim2.new(0.12, 0, 2, 0), Rotation = 18, BackgroundColor3 = WHITE, BackgroundTransparency = 0.75, BorderSizePixel = 0, ZIndex = 6 }, cab)
	task.spawn(function()
		while brillo.Parent do
			if shop.Visible then
				brillo.Position = UDim2.fromScale(-0.3, -0.5)
				tween(brillo, 1, { Position = UDim2.fromScale(1.2, -0.5) })
			end
			task.wait(4)
		end
	end)
end
local title = label({ Text = "🛒 TIENDA+", Size = UDim2.fromOffset(300, 46), Position = UDim2.fromOffset(20, 10), TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 7 }, shop)
local coinLbl = label({ Text = "💰 0", Size = UDim2.fromOffset(220, 34), Position = UDim2.new(1, -290, 0, 16), TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 }, shop)
local closeBtn = button(shop, "X", RED, UDim2.fromOffset(44, 44), UDim2.new(1, -56, 0, 10))
closeBtn.button.ZIndex = 7

local tabBar = make("Frame", { Size = UDim2.new(1, -40, 0, 44), Position = UDim2.fromOffset(20, 72), BackgroundTransparency = 1, ZIndex = 7 }, shop)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)
local content = make("ScrollingFrame", { Size = UDim2.new(1, -40, 1, -138), Position = UDim2.fromOffset(20, 126), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 7 }, shop)

local currentTab = eggAccess and "Huevos" or "Boosts"
local info -- última respuesta de "info"
local renderTab -- (más abajo)
local tabButtons = {}
local TABS = {
	{ "Huevos", "🥚 Huevos", Color3.fromRGB(120, 200, 255) },
	{ "Boosts", "⚡ Boosts", Color3.fromRGB(255, 190, 50) },
	{ "Comida", "🍖 Comida", Color3.fromRGB(255, 120, 80) },
	{ "Evento", "🎉 Evento", Color3.fromRGB(255, 140, 60) },
	{ "Robux", "💎 Robux", Color3.fromRGB(80, 220, 120) },
	{ "Vender", "🎒 Vender", Color3.fromRGB(235, 90, 110) },
	{ "Granja", "🏡 Granja", Color3.fromRGB(120, 190, 70) }, -- fase I: decoración de la granja
}
for i, t in ipairs(TABS) do
	-- 7 pestañas: 112 de ancho + 8 de hueco caben en los 840 de la barra (antes eran 6 de 122)
	local b = button(tabBar, t[2], t[3], UDim2.fromOffset(112, 42), nil, function()
		currentTab = t[1]
		renderTab()
	end)
	b.button.ZIndex = 8
	b.button.LayoutOrder = i
	tabButtons[t[1]] = { api = b, color = t[3] }
end

local function refreshInfo()
	local ok, res = TiendaFunc:InvokeServer("info")
	if ok then
		info = res
		fichas = res.fichas or fichas
	end
end

local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		if not c:IsA("UIGridLayout") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	for _, c in ipairs(content:GetChildren()) do
		c:Destroy()
	end
end

local function grid()
	make("UIGridLayout", { CellSize = UDim2.fromOffset(232, 230), CellPadding = UDim2.fromOffset(12, 12),
		HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, content)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, content)
end

-- Huevo 3D girando dentro de una tarjeta
local function eggViewport(parent, id, size, pos)
	local vf = make("ViewportFrame", { Size = size, Position = pos, BackgroundTransparency = 1, Ambient = Color3.fromRGB(160, 160, 180),
		LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.6), ZIndex = 9 }, parent)
	local wm = make("WorldModel", {}, vf)
	local egg = HuevosModelo.Build(id)
	for _, d in ipairs(egg:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
	egg.Parent = wm
	local wide = id == "Cosmico"
	local cam = make("Camera", { FieldOfView = 35, CFrame = CFrame.lookAt(Vector3.new(0, 1, wide and 12.5 or 8.6), Vector3.new(0, 0.1, 0)) }, vf)
	vf.CurrentCamera = cam
	-- Al pasar el ratón el huevo se agita
	local hover = 0
	vf.MouseEnter:Connect(function()
		hover = 1
	end)
	vf.MouseLeave:Connect(function()
		hover = 0
	end)
	task.spawn(function()
		local k = 0
		while vf.Parent do
			k += (hover - k) * 0.15
			HuevosModelo.Animate(egg, os.clock(), CFrame.new(), k * 0.35)
			task.wait()
		end
	end)
	return vf
end

local function card(color, order)
	local c = make("Frame", { BackgroundColor3 = DARK, LayoutOrder = order or 0, ZIndex = 8 }, content)
	corner(c, 14)
	stroke(c, color, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(DARK, 0.45), DARK:Lerp(color, 0.08)) }, c)
	return c
end

local function priceText(n, id)
	if id and info and info.oferta == id then
		return "🔥 " .. Formulas.Abbrev(n) .. "  -" .. tostring(info.ofertaPct or 40) .. "%"
	end
	return "💰 " .. Formulas.Abbrev(n)
end

-- Fase W: etiqueta de la oferta del día (el servidor ya cobra el precio rebajado)
local function ofertaTag(c, id)
	if not (info and info.oferta == id) then
		return
	end
	-- borde rojo grueso y franja "OFERTA DE HOY" abajo del todo (dentro de la tarjeta: fuera se recortaba)
	local s = c:FindFirstChildOfClass("UIStroke")
	if s then
		s.Color, s.Thickness = Color3.fromRGB(255, 70, 60), 5
	end
	label({ Text = "🔥 OFERTA DE HOY", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, -20, 0, 12),
		TextColor3 = Color3.fromRGB(255, 120, 100), ZIndex = 10 }, c)
end

local function doBuy(action, arg, arg2)
	local ok, res = TiendaFunc:InvokeServer(action, arg, arg2)
	return ok, res
end

local openEgg -- (escena, más abajo)

local function renderBoosts()
	grid()
	for i, b in ipairs(T.Boosts) do
		local c = card(b.color, i)
		label({ Text = b.nombre, Size = UDim2.new(1, -16, 0, 34), Position = UDim2.fromOffset(8, 10), TextColor3 = b.color, ZIndex = 9 }, c)
		local icon = label({ Text = string.sub(b.nombre, 1, 4), Size = UDim2.new(1, 0, 0, 62), Position = UDim2.fromOffset(0, 46), ZIndex = 9 }, c)
		icon.Text = ({ Suerte = "🍀", Entreno = "⚡", Monedas = "💰" })[b.id] or "⭐"
		local isc = make("UIScale", {}, icon)
		task.spawn(function()
			while icon.Parent do
				isc.Scale = 1 + math.sin(os.clock() * 3 + i) * 0.06
				task.wait()
			end
		end)
		label({ Text = b.desc, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 112), TextColor3 = Color3.fromRGB(220, 215, 240),
			ZIndex = 9 }, c)
		local left = label({ Text = "+" .. math.floor(b.seg / 60) .. " min", Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 136),
			TextColor3 = Color3.fromRGB(180, 175, 210), ZIndex = 9 }, c)
		task.spawn(function()
			while left.Parent do
				local t = player:GetAttribute(b.attr)
				local now = workspace:GetServerTimeNow()
				if typeof(t) == "number" and t > now then
					left.Text = "Activo: " .. fmtTime(t - now) .. "  (+" .. math.floor(b.seg / 60) .. " min)"
					left.TextColor3 = GREEN
				else
					left.Text = "Dura " .. math.floor(b.seg / 60) .. " min"
					left.TextColor3 = Color3.fromRGB(180, 175, 210)
				end
				task.wait(0.5)
			end
		end)
		local price = info and info.boosts[b.id] or b.minimo
		local buy
		buy = button(c, priceText(price, b.id), GREEN, UDim2.new(1, -24, 0, 46), UDim2.new(0, 12, 1, -58), function()
			local ok, msg = doBuy("boost", b.id)
			toast(msg, ok and GREEN or RED)
			if ok then
				refreshInfo()
				buy.set(priceText(info.boosts[b.id], b.id))
			end
		end)
		buy.button.ZIndex = 9
		ofertaTag(c, b.id)
	end
end

-- ALPHA 1.4: escaparate de huevos. Un cartel grande por huevo: sus criaturas en 3D con la probabilidad REAL que usa el
-- servidor (tu mejor zona y tu suerte de ahora), lo que ganan por segundo, y botones para abrir 1, 3, 10 o 50 o regalarlos.
local HV = { cantidades = T.Cantidades or { 1 } }

function HV.pct(p)
	local v = p * 100
	if v >= 10 then
		return string.format("%.0f%%", v)
	elseif v >= 1 then
		return string.format("%.1f%%", v)
	elseif v >= 0.01 then
		return string.format("%.2f%%", v)
	end
	return string.format("%.4f%%", v)
end

function HV.hms(s)
	s = math.max(0, math.floor(s))
	return string.format("%dh %02dm %02ds", s // 3600, s % 3600 // 60, s % 60)
end

-- Panel por encima de la tienda (lista de probabilidades, elegir a quién regalar)
function HV.panel(titulo, color)
	if HV.abierto then
		HV.abierto:Destroy()
	end
	local velo = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4, ZIndex = 30 }, shop)
	corner(velo, 18)
	HV.abierto = velo
	local p = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 440),
		BackgroundColor3 = PANEL, Active = true }, velo)
	corner(p, 18)
	stroke(p, color, 4)
	local sc = make("UIScale", { Scale = 0.8 }, p)
	tween(sc, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	label({ Text = titulo, Size = UDim2.new(1, -90, 0, 34), Position = UDim2.fromOffset(18, 12), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color }, p)
	button(p, "X", RED, UDim2.fromOffset(40, 40), UDim2.new(1, -52, 0, 10), function()
		velo:Destroy()
	end)
	local lista = make("ScrollingFrame", { Position = UDim2.fromOffset(16, 60), Size = UDim2.new(1, -32, 1, -76), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, p)
	return lista, velo
end

function HV.probabilidades(h, filas)
	local lista = HV.panel("Todo lo que puede salir", h.color)
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }, lista)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(274, 40), CellPadding = UDim2.fromOffset(10, 8), SortOrder = Enum.SortOrder.LayoutOrder }, lista)
	for i, f in ipairs(filas) do
		local col = rarityColor(f.pet.rarity)
		local r = make("Frame", { BackgroundColor3 = DARK, LayoutOrder = i }, lista)
		corner(r, 10)
		stroke(r, col, 2)
		label({ Text = (f.pet.icon or "🐾") .. " " .. f.pet.name, Size = UDim2.new(0.66, -10, 1, -14), Position = UDim2.fromOffset(10, 7),
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = col }, r)
		label({ Text = HV.pct(f.p), Size = UDim2.new(0.34, -10, 1, -14), Position = UDim2.new(0.66, 0, 0, 7), TextXAlignment = Enum.TextXAlignment.Right }, r)
	end
end

function HV.regalar(h, n)
	local lista, velo = HV.panel("🎁 Regalar " .. n .. (n == 1 and " huevo" or " huevos"), Color3.fromRGB(230, 110, 255))
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }, lista)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, lista)
	local hay = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			hay = true
			local fila = make("Frame", { Size = UDim2.new(1, -12, 0, 58), BackgroundColor3 = DARK }, lista)
			corner(fila, 12)
			stroke(fila, Color3.fromRGB(230, 110, 255), 2)
			label({ Text = "👤 " .. p.DisplayName .. "  (@" .. p.Name .. ")", Size = UDim2.new(0.6, -10, 1, -22), Position = UDim2.fromOffset(12, 11),
				TextXAlignment = Enum.TextXAlignment.Left }, fila)
			-- primer toque: enseña el precio; segundo toque: lo regala a ese precio
			local precio, ocupado
			local b
			b = button(fila, "Elegir", Color3.fromRGB(200, 90, 240), UDim2.new(0.38, -8, 1, -14), UDim2.new(0.62, 0, 0, 7), function()
				if ocupado then
					return
				end
				ocupado = true
				if not precio then
					local ok, res = doBuy("regaloInfo", h.id, p.UserId)
					if ok then
						precio = res
						b.set("¿Seguro? 💰 " .. Formulas.Abbrev(res * n), Color3.fromRGB(255, 150, 40))
					else
						toast(res, RED)
					end
				else
					local ok, res = doBuy("regalar", h.id, { n = n, para = p.UserId, precio = precio })
					toast(res, ok and GREEN or RED)
					precio = nil
					if ok then
						velo:Destroy()
					else
						b.set("Elegir", Color3.fromRGB(200, 90, 240))
					end
				end
				ocupado = false
			end)
		end
	end
	if not hay then
		label({ Text = "No hay nadie más en el servidor.\nInvita a un amigo para regalarle huevos 🎁", Size = UDim2.new(1, -12, 0, 90),
			TextColor3 = Color3.fromRGB(220, 205, 240) }, lista)
	end
end

-- Tarjeta de una criatura en el cartel
function HV.criatura(padre, f, x, w, alto, base)
	local col = rarityColor(f.pet.rarity)
	local rar = Config.Rarities[f.pet.rarity] or Config.Rarities.Comun
	local c = make("TextButton", { Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(x + w / 2, base),
		Size = UDim2.fromOffset(w, alto), BackgroundColor3 = WHITE, BackgroundTransparency = 0.1, ZIndex = 10 }, padre)
	corner(c, 12)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(DARK, col:Lerp(DARK, 0.45)) }, c)
	stroke(c, col, (rar.tier or 0) >= 4 and 4 or 2.5)
	local sc = make("UIScale", {}, c)
	label({ Text = "💰 " .. Formulas.Abbrev(Formulas.PetIncome({ name = f.pet.name })) .. "/s", Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 5),
		TextColor3 = Color3.fromRGB(150, 245, 130), ZIndex = 12 }, c)
	label({ Text = f.pet.name, Size = UDim2.new(1, -8, 0, 14), Position = UDim2.new(0, 4, 1, -36), ZIndex = 12 }, c)
	label({ Text = HV.pct(f.p), Size = UDim2.new(1, -8, 0, 19), Position = UDim2.new(0, 4, 1, -22), TextColor3 = (rar.tier or 0) >= 3 and GOLD or WHITE,
		ZIndex = 12 }, c)
	local dentro = false
	c.MouseEnter:Connect(function()
		dentro = true
		c.ZIndex = 14
		tween(sc, 0.15, { Scale = 1.12 }, Enum.EasingStyle.Back)
	end)
	c.MouseLeave:Connect(function()
		dentro = false
		c.ZIndex = 10
		tween(sc, 0.15, { Scale = 1 })
	end)
	task.spawn(function()
		local plantilla = Modelos3D and Modelos3D.Get(f.pet.name, 1)
		if not c.Parent then
			return
		end
		if not plantilla then
			label({ Text = f.pet.icon or "🐾", Size = UDim2.new(1, 0, 1, -66), Position = UDim2.fromOffset(0, 24), ZIndex = 11 }, c)
			return
		end
		local vf, _, cam, centro, r = PetVisuals3D.Viewport(plantilla, { Size = UDim2.new(1, -4, 1, -56), Position = UDim2.fromOffset(2, 20), ZIndex = 11 }, "Normal")
		vf.Parent = c
		local ang = 0
		while c.Parent do -- al señalarla gira; si no, se mece un poco
			local dt = task.wait()
			ang = dentro and ang + dt * 2.6 or ang * 0.9
			local a = ang - 0.42 + math.sin(os.clock() * 1.2 + x) * 0.12
			cam.CFrame = CFrame.lookAt(centro + Vector3.new(math.sin(a), 0.3, -math.cos(a)).Unit * r * 2.2, centro)
		end
	end)
end

function HV.abrir(h, n, precio)
	if HV.comprando then
		return
	end
	HV.comprando = true
	local ok, res
	if n == 1 then
		ok, res = doBuy("huevo", h.id, precio)
	else
		ok, res = doBuy("huevos", h.id, { n = n, precio = precio })
	end
	HV.comprando = false
	if ok then
		if n == 1 then
			openEgg(res, h.color)
		else
			HV.varios(res, h)
		end
		return
	end
	toast(res, RED)
	if type(res) == "string" and res:find("precio") then
		refreshInfo()
		renderTab()
	end
end

function HV.cartel(h, orden, destacado)
	local oferta = info and info.oferta == h.id
	local precio = info and info.huevos[h.id] or h.minimo
	local c = make("Frame", { Size = UDim2.fromOffset(816, 352), BackgroundColor3 = WHITE, LayoutOrder = orden, ClipsDescendants = true, ZIndex = 8 }, content)
	corner(c, 18)
	make("UIGradient", { Rotation = 65, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, h.color:Lerp(DARK, 0.25)),
		ColorSequenceKeypoint.new(0.55, h.color:Lerp(DARK, 0.68)), ColorSequenceKeypoint.new(1, DARK) }) }, c)
	local borde = stroke(c, destacado and WHITE or h.color, destacado and 5 or 3)
	local bg = destacado and make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.5, h.color),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 110, 200)) }) }, borde)
	-- rayos que giran detrás del huevo
	local rayos = make("Frame", { Position = UDim2.fromOffset(100, 170), Size = UDim2.new(), BackgroundTransparency = 1, ZIndex = 8 }, c)
	for k = 0, 5 do
		local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(34, 560), Rotation = k * 30, BackgroundColor3 = h.color:Lerp(WHITE, 0.5),
			BorderSizePixel = 0, ZIndex = 8 }, rayos)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.72),
			NumberSequenceKeypoint.new(1, 1) }) }, r)
	end
	eggViewport(c, h.id, UDim2.fromOffset(200, 200), UDim2.fromOffset(0, 68)):FindFirstChildOfClass("Camera").FieldOfView = 45

	local chipTxt = oferta and ("🔥 HOY -" .. tostring(info.ofertaPct or 40) .. "%") or destacado and "⭐ DESTACADO" or "🥚 HUEVO"
	local chipF = make("Frame", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(142, 32), BackgroundColor3 = oferta and RED or destacado and GOLD or h.color, ZIndex = 10 }, c)
	corner(chipF, 10)
	stroke(chipF, Color3.fromRGB(8, 8, 10), 3)
	label({ Text = chipTxt, Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5), ZIndex = 11 }, chipF)
	label({ Text = h.nombre, Size = UDim2.fromOffset(310, 36), Position = UDim2.fromOffset(168, 10), TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = h.color:Lerp(WHITE, 0.45), ZIndex = 10 }, c)
	label({ Text = h.desc .. " · zona " .. tostring(info and info.zona or "Prado"), Size = UDim2.fromOffset(430, 18), Position = UDim2.fromOffset(168, 47),
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10 }, c)

	local filas = {}
	for _, f in ipairs(info and info.prob and info.prob[h.id] or {}) do
		local pet = Formulas.FindPet(f.n)
		if pet then
			table.insert(filas, { pet = pet, p = f.p, tier = (Config.Rarities[pet.rarity] or Config.Rarities.Comun).tier or 0 })
		end
	end
	table.sort(filas, function(a, b)
		if a.tier ~= b.tier then
			return a.tier < b.tier
		elseif a.p ~= b.p then
			return a.p > b.p
		end
		return a.pet.name < b.pet.name
	end)
	local ver = button(c, "❔ Ver las " .. #filas, Color3.fromRGB(80, 160, 255), UDim2.fromOffset(132, 34), UDim2.new(1, -146, 0, 12), function()
		HV.probabilidades(h, filas)
	end)
	ver.button.ZIndex = 10
	if destacado then
		local reloj = label({ Text = "", Size = UDim2.fromOffset(170, 18), Position = UDim2.new(1, -330, 0, 20), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 10 }, c)
		task.spawn(function()
			while reloj.Parent do
				reloj.Text = "⏰ " .. HV.hms(86400 - workspace:GetServerTimeNow() % 86400)
				bg.Rotation = (os.clock() * 60) % 360
				task.wait(0.05)
			end
		end)
	end
	task.spawn(function()
		while rayos.Parent do
			rayos.Rotation = (os.clock() * 12) % 360
			task.wait()
		end
	end)

	-- podio: las 6 más raras, cada una un poco más grande que la anterior
	local W, A = { 80, 86, 92, 100, 110, 124 }, { 118, 126, 136, 148, 164, 184 }
	local x = 806
	for k = 6, 1, -1 do
		local f = filas[#filas - 6 + k]
		x -= W[k]
		if f then
			HV.criatura(c, f, x, W[k], A[k], 266)
		end
		x -= 4
	end

	-- botones: regalar y comprar 50, 10, 3 y 1
	local grupo = 198
	for k, n in ipairs(HV.cantidades) do
		local gx = 12 + (#HV.cantidades - k) * (grupo + 2)
		local g = button(c, "🎁", Color3.fromRGB(200, 90, 240), UDim2.fromOffset(42, 42), UDim2.fromOffset(gx, 280), function()
			HV.regalar(h, n)
		end)
		g.button.ZIndex = 10
		local txt = "💰 " .. Formulas.Abbrev(precio * n)
		local b, armado
		b = button(c, txt, GREEN, UDim2.fromOffset(grupo - 56, 42), UDim2.fromOffset(gx + 48, 280), function()
			-- si no caben todas, se avisa antes: las que sobran se venden solas
			local hueco = HV.mascotas and math.max(0, Config.MaxInventory - HV.mascotas) or info and info.libres or 0
			if n > 1 and n > hueco and coins >= precio * n and not armado then
				armado = true
				b.set("¿Seguro?", Color3.fromRGB(255, 150, 40))
				toast("🎒 Te caben " .. hueco .. ": las demás se venden solas", Color3.fromRGB(255, 170, 80))
				task.delay(3, function()
					armado = false
					if b.button.Parent then
						b.set(txt, GREEN)
					end
				end)
				return
			end
			HV.abrir(h, n, precio)
		end)
		b.button.ZIndex = 10
		label({ Text = n .. (n == 1 and " HUEVO" or " HUEVOS"), Size = UDim2.fromOffset(grupo - 56, 16), Position = UDim2.fromOffset(gx + 48, 329), ZIndex = 10 }, c)
	end
end

local function renderHuevos()
	make("UIListLayout", { Padding = UDim.new(0, 16), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, content)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 10) }, content)
	-- huevos que te han regalado
	local n = 0
	for _, h in ipairs(T.Huevos) do
		local tengo = info and info.regalos and info.regalos[h.id] or 0
		if tengo > 0 then
			n += 1
			local f = make("Frame", { Size = UDim2.fromOffset(816, 60), BackgroundColor3 = Color3.fromRGB(90, 40, 120), LayoutOrder = n, ZIndex = 8 }, content)
			corner(f, 14)
			stroke(f, Color3.fromRGB(230, 110, 255), 3)
			label({ Text = "🎁 Te han regalado: " .. h.nombre .. " x" .. tengo, Size = UDim2.new(1, -230, 0, 32), Position = UDim2.fromOffset(16, 14),
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 }, f)
			local b = button(f, tengo > 1 and ("Abrir " .. math.min(tengo, 10)) or "Abrir", GREEN, UDim2.fromOffset(180, 42), UDim2.new(1, -194, 0, 9), function()
				local ok, res = doBuy("huevoRegalo", h.id)
				if not ok then
					toast(res, RED)
				elseif #res == 1 then
					openEgg(res[1], h.color)
				else
					HV.varios(res, h)
				end
			end)
			b.button.ZIndex = 9
		end
	end
	local dest = info and info.destacado
	for i, h in ipairs(T.Huevos) do
		HV.cartel(h, h.id == dest and 10 or 10 + i, h.id == dest)
	end
end

local function renderEvento()
	make("UIListLayout", { Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder },
		content)
	local ev = info and info.evento
	local top = make("Frame", { Size = UDim2.new(1, -10, 0, 90), BackgroundColor3 = DARK, LayoutOrder = 1, ZIndex = 8 }, content)
	corner(top, 14)
	stroke(top, Color3.fromRGB(255, 140, 60), 3)
	if not ev then
		label({ Text = "No hay ningún evento ahora mismo", Size = UDim2.new(1, -20, 0, 38), Position = UDim2.fromOffset(10, 8), ZIndex = 9 }, top)
		label({ Text = "Durante los eventos salen huevos 🎉 por el lobby: cógelos y ábrelos aquí gratis.", Size = UDim2.new(1, -20, 0, 30),
			Position = UDim2.fromOffset(10, 52), TextColor3 = Color3.fromRGB(220, 200, 180), ZIndex = 9 }, top)
		return
	end
	label({ Text = ev.nombre, Size = UDim2.new(0.65, -10, 0, 44), Position = UDim2.fromOffset(12, 6), TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 190, 110), ZIndex = 9 }, top)
	local timer = label({ Text = "", Size = UDim2.new(0.35, -10, 0, 36), Position = UDim2.new(0.65, 0, 0, 10), TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 9 }, top)
	label({ Text = "Recoge huevos 🎉 por el lobby · tienes " .. fichas, Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 54),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(230, 220, 200), ZIndex = 9 }, top)
	task.spawn(function()
		while timer.Parent do
			timer.Text = "⏰ " .. fmtTime((ev.fin or 0) - workspace:GetServerTimeNow())
			task.wait(0.5)
		end
	end)
	local h = T.HuevoEvento
	local c = make("Frame", { Size = UDim2.new(1, -10, 0, 210), BackgroundColor3 = DARK, LayoutOrder = 2, ZIndex = 8 }, content)
	corner(c, 14)
	stroke(c, h.color, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(shade(h.color, 0.45), DARK) }, c)
	eggViewport(c, "Evento", UDim2.fromOffset(200, 190), UDim2.fromOffset(10, 10))
	label({ Text = h.nombre, Size = UDim2.new(1, -240, 0, 40), Position = UDim2.fromOffset(220, 14), TextColor3 = h.color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 }, c)
	label({ Text = h.desc, Size = UDim2.new(1, -240, 0, 30), Position = UDim2.fromOffset(220, 58), TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(230, 220, 200), ZIndex = 9 }, c)
	local free = button(c, "🎉 Abrir gratis (" .. fichas .. ")", Color3.fromRGB(255, 140, 60), UDim2.fromOffset(230, 52), UDim2.fromOffset(220, 130),
		function()
			if fichas <= 0 then
				toast("No tienes huevos 🎉: búscalos por el lobby", RED)
				return
			end
			local ok, res = doBuy("evento", true)
			if ok then
				fichas = math.max(0, fichas - 1)
				openEgg(res, h.color)
			else
				toast(res, RED)
			end
		end)
	free.button.ZIndex = 9
	local paid = button(c, priceText(ev.precio), GREEN, UDim2.fromOffset(170, 52), UDim2.fromOffset(462, 130), function()
		local ok, res = doBuy("evento", false, ev.precio)
		if ok then
			openEgg(res, h.color)
		else
			toast(res, RED)
			if type(res) == "string" and res:find("precio") then
				refreshInfo()
				renderTab()
			end
		end
	end)
	paid.button.ZIndex = 9
end

local function renderRobux()
	grid()
	for i, r in ipairs(T.Robux) do
		local enabled = info and info.robux[r.key]
		local c = card(Color3.fromRGB(80, 220, 120), i)
		label({ Text = r.nombre, Size = UDim2.new(1, -16, 0, 32), Position = UDim2.fromOffset(8, 10), ZIndex = 9 }, c)
		-- Apartado 15: cada producto debe mostrar imagen; como en Boosts, el icono grande es el emoji del nombre
		local fin = utf8.offset(r.nombre, 2)
		local icon = label({ Text = fin and string.sub(r.nombre, 1, fin - 1) or "💎", Size = UDim2.new(1, 0, 0, 52), Position = UDim2.fromOffset(0, 44),
			ZIndex = 9 }, c)
		local isc = make("UIScale", {}, icon)
		task.spawn(function()
			while icon.Parent do
				isc.Scale = 1 + math.sin(os.clock() * 3 + i) * 0.06
				task.wait()
			end
		end)
		label({ Text = r.desc, Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 98), TextColor3 = Color3.fromRGB(215, 240, 220),
			ZIndex = 9 }, c)
		if info and info.studio and r.id == 0 then
			label({ Text = "(Studio: prueba gratis)", Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 140),
				TextColor3 = Color3.fromRGB(170, 200, 180), ZIndex = 9 }, c)
		end
		local b = button(c, enabled and ("R$ " .. r.robux) or "Muy pronto", enabled and GREEN or Color3.fromRGB(110, 110, 120),
			UDim2.new(1, -24, 0, 46), UDim2.new(0, 12, 1, -58), function()
				if not enabled then
					toast("Disponible muy pronto", RED)
					return
				end
				local ok, msg = doBuy("robux", r.key)
				toast(msg, ok and GREEN or RED)
			end)
		b.button.ZIndex = 9
	end
end

local function renderVender()
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, content)
	local ok, list = TiendaFunc:InvokeServer("mascotas")
	if not ok or #list == 0 then
		label({ Text = "Aún no tienes criaturas", Size = UDim2.new(1, 0, 0, 40), ZIndex = 9 }, content)
		return
	end
	label({ Text = #list .. " / " .. Config.MaxInventory .. " criaturas · venderla te da 90 s de lo que genera", Size = UDim2.new(1, -10, 0, 28),
		TextColor3 = Color3.fromRGB(210, 200, 240), LayoutOrder = 0, ZIndex = 9 }, content)
	for i, p in ipairs(list) do
		local col = rarityColor(p.rarity)
		local row = make("Frame", { Size = UDim2.new(1, -14, 0, 52), BackgroundColor3 = DARK, LayoutOrder = i, ZIndex = 8 }, content)
		corner(row, 10)
		stroke(row, col, 2)
		local rar = Config.Rarities[p.rarity]
		label({ Text = petIcon(p.name) .. " " .. (p.icono ~= "" and p.icono .. " " or "") .. p.name .. "  ·  " .. (rar and rar.label or p.rarity)
			.. "  ·  Nv " .. p.lvl, Size = UDim2.new(0.55, -10, 1, -14), Position = UDim2.fromOffset(12, 7), TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = col, ZIndex = 9 }, row)
		label({ Text = "💰 " .. Formulas.Abbrev(p.income) .. "/s", Size = UDim2.new(0.18, 0, 1, -18), Position = UDim2.new(0.55, 0, 0, 9),
			TextColor3 = GOLD, ZIndex = 9 }, row)
		local b
		local armed = false
		b = button(row, p.equipada and "Equipada" or ("Vender " .. Formulas.Abbrev(p.venta)), p.equipada and Color3.fromRGB(110, 110, 120) or RED,
			UDim2.new(0.25, -12, 1, -12), UDim2.new(0.75, 0, 0, 6), function()
				if p.equipada then
					toast("Desequípala antes de venderla", RED)
					return
				end
				if not armed then
					armed = true
					b.set("¿Seguro?", Color3.fromRGB(255, 150, 40))
					task.delay(2.5, function()
						if armed and b.button.Parent then
							armed = false
							b.set("Vender " .. Formulas.Abbrev(p.venta), RED)
						end
					end)
					return
				end
				armed = false
				local okS, msg = Remotes.SellPet:InvokeServer(p.id)
				toast(msg, okS and GOLD or RED)
				if okS then
					tween(row, 0.25, { BackgroundTransparency = 1, Size = UDim2.new(1, -14, 0, 0) })
					task.delay(0.26, function()
						row:Destroy()
					end)
				end
			end)
		b.button.ZIndex = 9
	end
end

local function renderComida()
	grid()
	local okP, precios = TiendaFunc:InvokeServer("comidaInfo")
	precios = okP and type(precios) == "table" and precios or {}
	for i, b in ipairs(T.Comida or {}) do
		local c = card(b.color, i)
		label({ Text = b.nombre, Size = UDim2.new(1, -16, 0, 34), Position = UDim2.fromOffset(8, 10), TextColor3 = b.color, ZIndex = 9 }, c)
		local icon = label({ Text = b.icono, Size = UDim2.new(1, 0, 0, 62), Position = UDim2.fromOffset(0, 46), ZIndex = 9 }, c)
		local isc = make("UIScale", {}, icon)
		task.spawn(function()
			while icon.Parent do
				isc.Scale = 1 + math.sin(os.clock() * 3 + i) * 0.06
				icon.Rotation = math.sin(os.clock() * 2 + i) * 6
				task.wait()
			end
		end)
		label({ Text = b.desc, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 112), TextColor3 = Color3.fromRGB(220, 215, 240),
			ZIndex = 9 }, c)
		label({ Text = "Sube de nivel a tus criaturas", Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 136),
			TextColor3 = Color3.fromRGB(180, 175, 210), ZIndex = 9 }, c)
		local buy
		buy = button(c, priceText(precios[b.id] or b.minimo), GREEN, UDim2.new(1, -24, 0, 46), UDim2.new(0, 12, 1, -58), function()
			local ok, msg = doBuy("comida", b.id)
			toast(msg, ok and GREEN or RED)
			if ok then
				isc.Scale = 1.5 -- ¡ñam!
				local ok2, p2 = TiendaFunc:InvokeServer("comidaInfo")
				if ok2 and type(p2) == "table" and p2[b.id] then
					buy.set(priceText(p2[b.id]))
				end
			end
		end)
		buy.button.ZIndex = 9
	end
end

-- Fase I: decoración de la granja. Se compra una vez; aparece en tu parcela (Config.DecoGranja, PetFarms).
local function renderGranja()
	grid()
	local okO, owned = TiendaFunc:InvokeServer("decoInfo")
	owned = okO and type(owned) == "table" and owned or {}
	for i, d in ipairs(Config.DecoGranja or {}) do
		local c = card(d.color, i)
		label({ Text = d.nombre, Size = UDim2.new(1, -16, 0, 34), Position = UDim2.fromOffset(8, 10), TextColor3 = d.color, ZIndex = 9 }, c)
		local icon = label({ Text = d.icono, Size = UDim2.new(1, 0, 0, 62), Position = UDim2.fromOffset(0, 46), ZIndex = 9 }, c)
		local isc = make("UIScale", {}, icon)
		task.spawn(function()
			while icon.Parent do
				isc.Scale = 1 + math.sin(os.clock() * 3 + i) * 0.06
				task.wait()
			end
		end)
		label({ Text = d.desc, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 112), TextColor3 = Color3.fromRGB(220, 215, 240),
			ZIndex = 9 }, c)
		label({ Text = "Decoración para tu granja", Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 136),
			TextColor3 = Color3.fromRGB(180, 175, 210), ZIndex = 9 }, c)
		local buy
		local function markOwned()
			buy.set("✔ En tu granja", Color3.fromRGB(90, 90, 110))
		end
		buy = button(c, priceText(d.precio), GREEN, UDim2.new(1, -24, 0, 46), UDim2.new(0, 12, 1, -58), function()
			if owned[d.id] then
				toast("Ya la tienes en tu granja", GOLD)
				return
			end
			local ok, msg = doBuy("deco", d.id)
			toast(msg, ok and GREEN or RED)
			if ok then
				owned[d.id] = true
				isc.Scale = 1.5
				markOwned()
			end
		end)
		buy.button.ZIndex = 9
		if owned[d.id] then
			markOwned()
		end
	end
end

renderTab = function()
	if currentTab == "Huevos" and not eggAccess then
		currentTab = "Boosts"
	end
	if tabButtons.Huevos then
		tabButtons.Huevos.api.button.Visible = eggAccess
	end
	for id, t in pairs(tabButtons) do
		t.api.set(nil, id == currentTab and t.color or shade(t.color, 0.55))
	end
	if HV.abierto then
		HV.abierto:Destroy()
		HV.abierto = nil
	end
	clearContent()
	content.CanvasPosition = Vector2.zero
	local fn = ({ Boosts = renderBoosts, Huevos = renderHuevos, Evento = renderEvento, Robux = renderRobux, Vender = renderVender, Comida = renderComida, Granja = renderGranja })[currentTab]
	local ok, err = pcall(fn)
	if not ok then
		warn("[TiendaCliente] " .. tostring(err))
	end
end

local shopOpen = false
local function closeShop()
	if not shopOpen then
		return
	end
	shopOpen = false
	tween(backdrop, 0.2, { BackgroundTransparency = 1 })
	tween(shopScale, 0.18, { Scale = fitScale() * 0.7 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.19, function()
		if not shopOpen then
			shop.Visible = false
			backdrop.Visible = false
			clearContent()
		end
	end)
end
openShop = function(tab)
	if tab then
		currentTab = tab
	end
	if shopOpen then
		closeShop()
		return
	end
	shopOpen = true
	refreshInfo()
	backdrop.Visible = true
	shop.Visible = true
	tween(backdrop, 0.25, { BackgroundTransparency = 0.45 })
	shopScale.Scale = fitScale() * 0.6
	tween(shopScale, 0.35, { Scale = fitScale() }, Enum.EasingStyle.Back)
	renderTab()
end
closeBtn.button.Activated:Connect(closeShop)
do -- los anuncios esperan mientras la tienda o el intercambio estén abiertos
	local PrioridadUI = require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI"))
	PrioridadUI.Vigilar("Tienda", shop)
end

-- =====================================================================
-- 🥚 ESCENA DE ABRIR HUEVO
-- =====================================================================
local SCENE_POS = Vector3.new(0, 900, 2000)
local opening = false
-- 17.7 VFX de la eclosión (ReplicatedStorage.Modules.VFXHuevos). Si no está o falla, la escena sigue igual.
local okVH, VFXHuevos = pcall(function()
	return require(game:GetService("ReplicatedStorage"):WaitForChild("Modules", 10):WaitForChild("VFXHuevos", 10))
end)
local function vfxHuevo(fn, ...)
	if okVH and VFXHuevos and VFXHuevos[fn] then
		local ok, err = pcall(VFXHuevos[fn], ...)
		if not ok then
			warn("[VFXHuevos] " .. fn .. ": " .. tostring(err))
		end
	end
end
local shakePower, shakeUntil = 0, 0
local function shake(power, time)
	shakePower = math.max(shakePower, power)
	shakeUntil = math.max(shakeUntil, os.clock() + time)
end
RunService:BindToRenderStep("TiendaShake", Enum.RenderPriority.Camera.Value + 3, function()
	if not opening then
		return
	end
	local now = os.clock()
	if now < shakeUntil then
		local k = shakePower * math.min(1, (shakeUntil - now) / 0.6)
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * k), math.rad((math.random() - 0.5) * k), 0)
	else
		shakePower = 0
	end
end)
local function flash(color, time)
	local f = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = 0.1, ZIndex = 30 }, gui)
	tween(f, time or 0.6, { BackgroundTransparency = 1 })
	task.delay(time or 0.6, function()
		f:Destroy()
	end)
end

local function buildScene(color)
	local m = make("Model", { Name = "EscenaHuevo" })
	local function part(props)
		local p = make("Part", { Anchored = true, CanCollide = false, CastShadow = false, Material = Enum.Material.SmoothPlastic }, m)
		for k, v in pairs(props) do
			p[k] = v
		end
		return p
	end
	-- Fondo oscuro, suelo y pedestal con aros de neón
	part({ Size = Vector3.new(220, 140, 2), CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 30, -40)), Color = Color3.fromRGB(14, 10, 26) })
	part({ Size = Vector3.new(220, 2, 140), CFrame = CFrame.new(SCENE_POS + Vector3.new(0, -1, 0)), Color = Color3.fromRGB(20, 16, 34) })
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 12, 12), CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(60, 50, 90), Material = Enum.Material.Marble })
	local ring = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 13, 13), CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 2.05, 0))
		* CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon, Transparency = 0.35 })
	for i = 1, 3 do
		local r = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 14 + i * 7, 14 + i * 7), CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 0.05, 0))
			* CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon, Transparency = 0.6 + i * 0.12 })
		r.Name = "Aro"
	end
	-- Rayos de luz detrás
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2
		local ray = part({ Size = Vector3.new(1.2, 60, 0.2), CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 8, -30)) * CFrame.Angles(0, 0, a)
			* CFrame.new(0, 30, 0), Color = color, Material = Enum.Material.Neon, Transparency = 0.75 })
		ray.Name = "Rayo"
	end
	local lightPart = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 12, 10)) })
	make("PointLight", { Color = WHITE, Range = 40, Brightness = 2.5 }, lightPart)
	local glow = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 4, 0)) })
	local glowLight = make("PointLight", { Color = color, Range = 22, Brightness = 3 }, glow)
	m.Parent = workspace
	return m, ring, glowLight
end

local function burst(pos, color)
	for i = 1, 14 do
		local s = make("Part", { Size = Vector3.new(0.8, 0.8, 0.3) * (0.6 + math.random() * 0.8), Color = (i % 2 == 0) and color or WHITE,
			Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CFrame = CFrame.new(pos) }, workspace)
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.8 + 0.2, math.random() - 0.5).Unit * (10 + math.random() * 8)
		local spin = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 1.1 do
				local t = os.clock() - t0
				s.CFrame = CFrame.new(pos + dir * t + Vector3.new(0, -16 * t * t, 0)) * spin * CFrame.Angles(t * 8, t * 5, 0)
				s.Transparency = math.max(0, (t - 0.6) / 0.5)
				task.wait()
			end
			s:Destroy()
		end)
	end
end

local function spawnCreature(result, pos, tierEntrada)
	if not (Modelos3D and Modelos3D.Get and Modelos3D.Get(result.pet.name)) then
		return nil
	end
	local model = Modelos3D.Spawn(result.pet.name, result.variant.id)
	if not model then
		return nil
	end
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * (6.5 / math.max(size.X, size.Y, size.Z, 0.1)))
	local rarity = Config.Rarities[result.pet.rarity] or Config.Rarities.Comun
	pcall(PetVisuals3D.AddRarityFX, model, result.pet.rarity, rarity.color)
	local rig = PetAnimator3D.Setup(model)
	local hover = PetAnimator3D.HoverHeight(rig)
	local base = pos + Vector3.new(0, hover, 0)
	local camPos = camera.CFrame.Position
	local final = CFrame.lookAt(base, Vector3.new(camPos.X, base.Y, camPos.Z))
	model:PivotTo(final * CFrame.new(0, -4, 0))
	model.Parent = workspace
	-- Sale del pedestal hacia arriba
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not model.Parent then
			conn:Disconnect()
			return
		end
		local a = math.min(1, (os.clock() - t0) / 0.45)
		local e = 1 - (1 - a) ^ 3
		local cfE = tierEntrada and AperturaRareza and ar("Entrada", tierEntrada, os.clock() - t0, final, model)
		model.PrimaryPart.CFrame = cfE or final * CFrame.new(0, -4 * (1 - e), 0)
		pcall(PetAnimator3D.Step, rig, dt, 0)
	end)
	local _, sz = model:GetBoundingBox()
	return model, rig, base, sz
end

-- Presentación especial para criaturas raras (Súper Raro, Mítico, Secreto): rótulo con brillo, rayos y chispas
local function rarityBanner(rar)
	local string = { upper = Formulas.Upper or string.upper } -- mayúsculas con tildes (MÍTICO, no MíTICO)
	local txt = ({ [1] = "✨ ¡" .. string.upper(rar.label) .. "! ✨", [2] = "💜 ¡" .. string.upper(rar.label) .. "! 💜",
		[3] = "⭐ ¡" .. string.upper(rar.label) .. "! ⭐", [4] = "🔥 ¡¡" .. string.upper(rar.label) .. "!! 🔥",
		[5] = "👑 ¡¡" .. string.upper(rar.label) .. "!! 👑" })[math.min(rar.tier, 5)] or rar.label
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.7, 0.13),
		BackgroundTransparency = 1, ZIndex = 23 }, gui)
	local rays = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1, 1),
		BackgroundTransparency = 1, ZIndex = 22 }, holder)
	for i = 1, 10 do
		local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 420),
			Rotation = i * 36, BorderSizePixel = 0, BackgroundColor3 = rar.color, BackgroundTransparency = 0.55, ZIndex = 22 }, rays)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) }) }, r)
	end
	local l = label({ Text = txt, TextColor3 = WHITE, ZIndex = 24 }, holder)
	local g = make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rar.color), ColorSequenceKeypoint.new(0.45, WHITE),
		ColorSequenceKeypoint.new(0.55, WHITE), ColorSequenceKeypoint.new(1, rar.color) }), Offset = Vector2.new(-1, 0) }, l)
	local sc = make("UIScale", { Scale = 2.6 }, holder)
	tween(sc, 0.35, { Scale = fitScale() }, Enum.EasingStyle.Back)
	for k = 1, 16 do
		local a = k / 16 * math.pi * 2
		local s = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(9, 9),
			BackgroundColor3 = k % 2 == 0 and rar.color or WHITE, BorderSizePixel = 0, ZIndex = 23 }, gui)
		corner(s, 5)
		tween(s, 0.9, { Position = UDim2.new(0.5, math.cos(a) * 320, 0.2, math.sin(a) * 160), BackgroundTransparency = 1 }, Enum.EasingStyle.Quart)
		task.delay(0.95, function()
			s:Destroy()
		end)
	end
	local t0 = os.clock()
	while holder.Parent and os.clock() - t0 < 2.2 do
		local t = os.clock() - t0
		g.Offset = Vector2.new((t * 1.2) % 2 - 1, 0)
		rays.Rotation = t * 50
		task.wait()
	end
	tween(sc, 0.25, { Scale = 0.2 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween(l, 0.25, { TextTransparency = 1 })
	for _, r in ipairs(rays:GetChildren()) do
		tween(r, 0.25, { BackgroundTransparency = 1 })
	end
	task.wait(0.3)
	holder:Destroy()
end

-- Tarjeta final de la criatura (Continuar o se cierra sola)
local function resultCard(result)
	local rarity = Config.Rarities[result.pet.rarity] or Config.Rarities.Comun
	local v = result.variant
	local col = v.id ~= "Normal" and v.color or rarity.color
	local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.fromOffset(460, 170),
		BackgroundColor3 = DARK, ZIndex = 25 }, gui)
	corner(f, 16)
	stroke(f, col, 3)
	local sc = make("UIScale", { Scale = 0.4 * fitScale() }, f)
	tween(sc, 0.35, { Scale = fitScale() }, Enum.EasingStyle.Back)
	label({ Text = (v.icono ~= "" and v.icono .. " " or "") .. result.pet.name, Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(10, 8),
		TextColor3 = col, ZIndex = 26 }, f)
	label({ Text = (result.exclusivo and "⭐ Exclusiva · " or "") .. rarity.label .. (v.id ~= "Normal" and (" · " .. v.label) or "") .. "  ·  💰 " .. Formulas.Abbrev(result.income) .. "/s",
		Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 54), ZIndex = 26 }, f)
	label({ Text = result.added and "¡Añadida a tus criaturas!" or ("🎒 Lleno: vendida por " .. Formulas.Abbrev(result.sold or 0)),
		Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 84), TextColor3 = Color3.fromRGB(200, 200, 220), ZIndex = 26 }, f)
	local done = false
	local b = button(f, "Continuar", GREEN, UDim2.fromOffset(200, 44), UDim2.new(0.5, -100, 1, -54), function()
		done = true
	end)
	b.button.ZIndex = 26
	local t0 = os.clock()
	while not done and os.clock() - t0 < 5 do
		task.wait()
	end
	f:Destroy()
end

-- =====================================================================
-- ✨ CLÍMAX MÍTICO / SECRETO: el huevo levita, la luz se apaga, la energía se concentra y la cámara gira a su alrededor
-- =====================================================================
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local function neonPart(props, parent)
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function climaxEpico(egg, base, glow, rar, scene)
	local secreto = (rar.tier or 0) >= 5
	local col = rar.color
	local focus = base.Position
	-- 1) Se apaga la luz del mundo: solo queda el huevo
	local cc = make("ColorCorrectionEffect", { Name = "HuevoClimax" }, Lighting)
	tween(cc, 0.6, { Brightness = -0.22, Contrast = 0.25, Saturation = secreto and -0.7 or -0.35, TintColor = col:Lerp(WHITE, 0.7) })
	-- 🕳️ Secreto: apagón total un instante, latido y "? ? ?" que parpadea
	if secreto then
		local black = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1,
			BorderSizePixel = 0, ZIndex = 28 }, gui)
		local q = label({ Text = "?  ?  ?", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.16),
			TextColor3 = col, TextTransparency = 1, ZIndex = 29 }, gui)
		tween(black, 0.25, { BackgroundTransparency = 0 })
		task.wait(0.3)
		for k = 1, 3 do
			q.TextTransparency = 0
			q.Rotation = (math.random() - 0.5) * 10
			q.TextColor3 = Color3.fromHSV(math.random(), 0.75, 1)
			shake(0.6 + k * 0.3, 0.12)
			task.wait(0.14)
			q.TextTransparency = 0.8
			task.wait(0.12)
		end
		tween(q, 0.25, { TextTransparency = 1 })
		tween(black, 0.45, { BackgroundTransparency = 1 })
		task.delay(0.5, function()
			black:Destroy()
			q:Destroy()
		end)
	end
	-- paredes oscuras a los lados: al girar la cámara no se ve el borde del escenario
	for _, sx in ipairs({ -1, 1 }) do
		neonPart({ Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(14, 10, 26), Size = Vector3.new(2, 140, 220),
			CFrame = CFrame.new(SCENE_POS + Vector3.new(sx * 75, 30, 20)) }, scene)
	end
	-- 2) Grietas de luz que recorren el suelo desde el pedestal
	local grietas = {}
	for i = 1, 10 do
		local a = (i - 1) / 10 * math.pi * 2 + math.random() * 0.2
		local g = neonPart({ Size = Vector3.new(0.35, 0.06, 0.1), Color = secreto and Color3.fromHSV(i / 10, 0.7, 1) or col,
			CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -6), Transparency = 0.1 }, scene)
		table.insert(grietas, { p = g, a = a })
	end
	-- columna fina de energía que sube del huevo
	local col1 = neonPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(80, 0.2, 0.2), Color = col:Lerp(WHITE, 0.3), Transparency = 0.2,
		CFrame = CFrame.new(focus + Vector3.new(0, 40, 0)) * CFrame.Angles(0, 0, math.pi / 2) }, scene)
	-- 3) Levita, gira cada vez más rápido y la energía se concentra en anillos que se cierran sobre él
	local dur = secreto and 3 or 2.4
	local t0 = os.clock()
	local nextRing = 0
	local camFrom = camera.CFrame
	while os.clock() - t0 < dur do
		local a = (os.clock() - t0) / dur
		local e = a * a * (3 - 2 * a)
		local lift = 3.2 * e
		HuevosModelo.Animate(egg, os.clock(), base * CFrame.new(0, lift, 0), 0.5 + a * 1.4)
		-- cámara: gira suave alrededor del huevo y se acerca, mirando un poco desde abajo al final
		local ang = math.rad(-75 * e)
		local r = 15 - 4.5 * e
		local want = CFrame.lookAt(focus + Vector3.new(math.sin(ang) * r, 5 - 3.2 * e + lift * 0.4, math.cos(ang) * r), focus + Vector3.new(0, lift + 0.6, 0))
		camera.CFrame = camFrom:Lerp(want, math.min(1, a * 4))
		camera.FieldOfView = 55 - 12 * e
		glow.Brightness = 8 + 12 * a + math.sin(os.clock() * 24) * 3 * a
		glow.Color = secreto and Color3.fromHSV((os.clock() * 0.7) % 1, 0.7, 1) or col
		col1.Size = Vector3.new(80, 0.2 + 1.6 * e, 0.2 + 1.6 * e)
		col1.CFrame = CFrame.new(focus + Vector3.new(0, 40 + lift, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		for i, g in ipairs(grietas) do
			local len = 2 + 26 * e * (0.7 + (i % 3) * 0.15)
			g.p.Size = Vector3.new(0.35 + e * 0.3, 0.06, len)
			g.p.CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, g.a, 0) * CFrame.new(0, 0, -5 - len / 2)
			if secreto then
				g.p.Color = Color3.fromHSV((os.clock() * 0.5 + i / 10) % 1, 0.7, 1)
			end
		end
		if os.clock() - t0 >= nextRing then
			nextRing += math.max(0.14, 0.42 - a * 0.3)
			local tilt = CFrame.Angles(math.random() * 0.8 - 0.4, math.random() * 6.28, math.random() * 0.8 - 0.4)
			local ring = neonPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 24, 24), Transparency = 0.7,
				Color = secreto and Color3.fromHSV(math.random(), 0.7, 1) or col:Lerp(WHITE, math.random() * 0.4),
				CFrame = CFrame.new(egg:GetPivot().Position) * tilt * CFrame.Angles(0, 0, math.pi / 2) }, scene)
			TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Size = Vector3.new(0.3, 1.5, 1.5), Transparency = 0.05 }):Play()
			Debris:AddItem(ring, 0.5)
			shake(0.25 + a * 1.1, 0.14)
		end
		task.wait()
	end
	-- 4) Silencio de medio segundo... y el huevo cae de golpe al pedestal
	local s0 = os.clock()
	while os.clock() - s0 < 0.35 do
		HuevosModelo.Animate(egg, os.clock(), base * CFrame.new(0, 3.2 + (os.clock() - s0) * 1.2, 0), 2.2)
		task.wait()
	end
	local d0 = os.clock()
	while os.clock() - d0 < 0.14 do
		local k = (os.clock() - d0) / 0.14
		HuevosModelo.Place(egg, base * CFrame.new(0, 3.6 * (1 - k * k), 0), os.clock())
		task.wait()
	end
	shake(4, 0.4)
	flash(col, 0.25)
	for _, g in ipairs(grietas) do
		tween(g.p, 0.6, { Transparency = 1 })
	end
	tween(col1, 0.5, { Size = Vector3.new(80, 6, 6), Transparency = 1 })
	tween(cc, 0.8, { Brightness = 0.05, Contrast = 0.1, Saturation = 0.15, TintColor = WHITE })
	Debris:AddItem(cc, 4)
end

-- ✨ Título de rareza a lo grande (Mítico / Secreto): las letras caen una a una con onda de choque
local function epicTitle(rar)
	local up = Formulas.Upper or string.upper
	local txt = up(rar.label)
	local secreto = (rar.tier or 0) >= 5
	local letters = {}
	for _, c in utf8.codes(txt) do
		table.insert(letters, utf8.char(c))
	end
	local n = #letters
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.08 * n, 0.15),
		BackgroundTransparency = 1, ZIndex = 24 }, gui)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 2) }, holder)
	local rainbow = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 120)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 70)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 220, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 110, 255)) })
	local items = {}
	for i, ch in ipairs(letters) do
		local cell = make("Frame", { Size = UDim2.fromScale(1 / n, 1), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 24 }, holder)
		local l = label({ Text = ch, TextColor3 = WHITE, TextTransparency = 1, ZIndex = 25 }, cell)
		local st = l:FindFirstChildOfClass("UIStroke")
		if st then
			st.Thickness = 3
		end
		local g = make("UIGradient", { Rotation = 90, Color = secreto and rainbow or ColorSequence.new(rar.color:Lerp(WHITE, 0.55), rar.color) }, l)
		local sc = make("UIScale", { Scale = 3 }, l)
		items[i] = { l = l, sc = sc, g = g }
	end
	local fs = make("UIScale", { Scale = fitScale() }, holder)
	for i, it in ipairs(items) do
		task.delay((i - 1) * 0.07, function()
			if it.l.Parent then
				tween(it.l, 0.18, { TextTransparency = 0 })
				tween(it.sc, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
				shake(0.5, 0.08)
			end
		end)
	end
	task.wait((n - 1) * 0.07 + 0.3)
	-- onda de choque en pantalla
	local wave = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(40, 40),
		BackgroundTransparency = 1, ZIndex = 23 }, gui)
	corner(wave, 999)
	local ws = make("UIStroke", { Color = secreto and WHITE or rar.color, Thickness = 8 }, wave)
	tween(wave, 0.6, { Size = UDim2.fromOffset(1400, 1400) }, Enum.EasingStyle.Quart)
	tween(ws, 0.6, { Thickness = 0, Transparency = 1 })
	Debris:AddItem(wave, 0.7)
	flash(rar.color, 0.3)
	local sub = label({ Text = secreto and "✦ CRIATURA SECRETA ✦" or "✦ CRIATURA MÍTICA ✦", AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.285), Size = UDim2.fromScale(0.4, 0.05), TextColor3 = rar.color:Lerp(WHITE, 0.5), TextTransparency = 1, ZIndex = 24 }, gui)
	tween(sub, 0.4, { TextTransparency = 0 })
	-- las letras flotan como una ola y el brillo recorre el rótulo
	local t0 = os.clock()
	while holder.Parent and os.clock() - t0 < 2.4 do
		local t = os.clock() - t0
		for i, it in ipairs(items) do
			it.l.Position = UDim2.new(0, 0, 0, math.sin(t * 5 - i * 0.55) * 6)
			it.l.Rotation = math.sin(t * 3 - i * 0.4) * 4
			if secreto then
				it.g.Offset = Vector2.new(0, math.sin(t * 2 + i * 0.3) * 0.5)
			end
		end
		task.wait()
	end
	for i, it in ipairs(items) do
		task.delay((i - 1) * 0.04, function()
			if it.l.Parent then
				tween(it.sc, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			end
		end)
	end
	tween(sub, 0.3, { TextTransparency = 1 })
	task.wait((n - 1) * 0.04 + 0.3)
	holder:Destroy()
	sub:Destroy()
	fs:Destroy()
end

openEgg = function(result, color)
	-- Una apertura cada vez: si llega otra (Robux, huevo exclusivo...) espera su turno, nunca dos a la vez
	local w0 = os.clock()
	while opening and os.clock() - w0 < 60 do
		task.wait(0.2)
	end
	if opening then
		return
	end
	opening = true
	local wasOpen = shopOpen
	local tabBefore = currentTab
	if shopOpen then
		closeShop()
	end
	hud.Visible = false
	local hiddenGuis = {}
	-- sin botón JUGAR: no te puedes lanzar mientras se abre. ALPHA 1.3.1: tampoco el menú del costado (MenuSLOP),
	-- las ventanas de Extras ni los bailes, que quedaban encima del huevo. Al terminar vuelven solos.
	for _, name in ipairs({ "MainUI", "HUDExtra", "BotonJugarGui", "MenuSLOP", "Extras", "EmotesSLOP", "IndiceSLOP" }) do
		local g = player.PlayerGui:FindFirstChild(name)
		if g and g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(hiddenGuis, g)
		end
	end
	local oldType, oldCF, oldFov = camera.CameraType, camera.CFrame, camera.FieldOfView
	local scene, ring, glow = buildScene(color)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local wasAnchored = hrp and hrp.Anchored
	if hrp then
		hrp.Anchored = true
	end

	local ok, err = pcall(function()
		-- Transición: corte de manga negro que se abre
		local barTop = make("Frame", { Size = UDim2.fromScale(1, 0.5), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 29, BorderSizePixel = 0 }, gui)
		local barBot = make("Frame", { Size = UDim2.fromScale(1, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 29,
			BorderSizePixel = 0 }, gui)
		camera.CameraType = Enum.CameraType.Scriptable
		local focus = SCENE_POS + Vector3.new(0, 3.5, 0)
		camera.FieldOfView = 55
		camera.CFrame = CFrame.lookAt(SCENE_POS + Vector3.new(0, 6, 22), focus)
		task.wait(0.1)
		tween(barTop, 0.4, { Position = UDim2.fromScale(0, -0.5) }, Enum.EasingStyle.Quart)
		tween(barBot, 0.4, { Position = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Quart)
		task.delay(0.45, function()
			barTop:Destroy()
			barBot:Destroy()
		end)

		-- Los aros y rayos giran durante toda la escena
		local spinConn = RunService.RenderStepped:Connect(function()
			local t = os.clock()
			for _, d in ipairs(scene:GetChildren()) do
				if d.Name == "Rayo" then
					d.CFrame = CFrame.new(SCENE_POS + Vector3.new(0, 8, -30)) * CFrame.Angles(0, 0, d:GetAttribute("A") or 0) * CFrame.Angles(0, 0, t * 0.25)
						* CFrame.new(0, 30, 0)
				end
			end
		end)
		for i, d in ipairs(scene:GetChildren()) do
			if d.Name == "Rayo" then
				d:SetAttribute("A", (i / 10) * math.pi * 2)
			end
		end

		-- 1) El huevo cae y rebota (modelo 3D nuevo según el tipo)
		local eggId = result.huevoId or "Brillante"
		local egg = HuevosModelo.Build(eggId)
		egg.Parent = scene
		local restY = SCENE_POS.Y + 4.6
		local base = CFrame.new(SCENE_POS.X, restY, SCENE_POS.Z)
		local t0 = os.clock()
		while os.clock() - t0 < 0.8 do
			local a = (os.clock() - t0) / 0.8
			local y
			if a < 0.6 then
				y = 30 * (1 - (a / 0.6) ^ 2)
			else
				local b = (a - 0.6) / 0.4
				y = math.sin(b * math.pi) * 2.5 * (1 - b)
			end
			-- se aplasta al tocar el pedestal (squash)
			HuevosModelo.Place(egg, CFrame.new(SCENE_POS.X, restY + y, SCENE_POS.Z) * CFrame.Angles(0, os.clock() * 3, 0), os.clock())
			task.wait()
		end
		shake(1.5, 0.25)
		vfxHuevo("EclosionInicio", egg, eggId, color, SCENE_POS + Vector3.new(0, 2.1, 0))
		local arCtx = { egg = egg, base = base, scene = scene, pos = SCENE_POS, glow = glow, gui = gui, camera = camera, shake = shake, flash = flash,
			rarity = result.pet.rarity, result = result }
		ar("Inicio", arCtx)
		pcall(AnimeFX.Slash, gui, color, 28)
		local huevoName = result.huevo or "Huevo"
		local nameLbl = label({ Text = huevoName, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromScale(0.6, 0.09),
			TextColor3 = color, ZIndex = 22 }, gui)
		local nsc = make("UIScale", { Scale = 2 }, nameLbl)
		tween(nsc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		-- Líneas de concentración que se intensifican con cada golpe
		local okL, lines = pcall(AnimeFX.SpeedLines, gui, { color = color:Lerp(WHITE, 0.5), intensity = 0.2, inner = 0.42, z = 21 })
		if not okL then
			lines = nil
		end

		-- Reposo un instante flotando
		local r0 = os.clock()
		while os.clock() - r0 < 0.5 do
			HuevosModelo.Animate(egg, os.clock(), base, 0)
			task.wait()
		end

		-- 2) Tiembla cada vez más fuerte (3 golpes): se encienden las grietas y la cámara se acerca
		local camFrom = camera.CFrame
		local camTo = CFrame.lookAt(SCENE_POS + Vector3.new(0, 5.5, 15), focus)
		for hit = 1, 3 do
			local dur = 0.75 - hit * 0.12
			local s0 = os.clock()
			while os.clock() - s0 < dur do
				local a = (os.clock() - s0) / dur
				HuevosModelo.Animate(egg, os.clock(), base, (0.35 + hit * 0.22) * math.sin(a * math.pi))
				task.wait()
			end
			HuevosModelo.Crack(egg, hit)
			vfxHuevo("EclosionGolpe", hit)
			ar("Golpe", arCtx, hit)
			glow.Brightness = 3 + hit * 2
			if lines then
				pcall(lines.Set, 0.35 + hit * 0.25)
			end
			camera.CFrame = camFrom:Lerp(camTo, hit / 3)
			camera.FieldOfView = 55 - hit * 4
			shake(0.8 + hit * 0.6, 0.2)
			if hit == 3 then
				pcall(AnimeFX.ImpactFrame, gui, color, 4, 28)
			end
			local crack = label({ Text = ({ "¡Crac!", "¡CRAC!", "¡¡CRAAC!!" })[hit], Position = UDim2.fromScale(0.5 + (hit - 2) * 0.2, 0.3),
				AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.22, 0.08 + hit * 0.02), Rotation = (hit % 2 == 0) and 8 or -8,
				TextColor3 = WHITE, ZIndex = 22 }, gui)
			local cs = make("UIScale", { Scale = 1.8 }, crack)
			tween(cs, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
			task.delay(0.5, function()
				tween(crack, 0.25, { TextTransparency = 1 })
				task.wait(0.3)
				crack:Destroy()
			end)
			task.wait(0.15)
		end

		-- 2b) Suspense según la rareza: si dentro hay algo raro, el huevo se resiste y escapan destellos de su color
		do
			local rarS = Config.Rarities[result.pet.rarity] or Config.Rarities.Comun
			local extra = math.max(0, (rarS.tier or 0) - 2) -- un golpe extra por cada escalón por encima de Épico
			for k = 1, extra do
				local s0 = os.clock()
				while os.clock() - s0 < 0.4 do
					HuevosModelo.Animate(egg, os.clock(), base, 1.1 + k * 0.25)
					task.wait()
				end
				glow.Color = rarS.color
				glow.Brightness = 10 + k * 4
				flash(rarS.color, 0.3)
				shake(2 + k, 0.25)
				vfxHuevo("EclosionGolpe", 3)
				ar("Golpe", arCtx, 3 + k)
			end
		end
		-- 2b2) Preludio propio de cada rareza (giro, rayos, columnas de oro, eclipse, pantalla rota)
		ar("Preludio", arCtx)
		-- 2c) Mítico y Secreto: clímax con luz apagada, levitación, energía concentrada y cámara girando
		do
			local rarC = Config.Rarities[result.pet.rarity] or Config.Rarities.Comun
			if (rarC.tier or 0) >= 4 then
				local okC, errC = pcall(climaxEpico, egg, base, glow, rarC, scene)
				if not okC then
					warn("[TiendaCliente] clímax: " .. tostring(errC))
				end
			end
		end
		-- 3) ¡Revienta! La parte de arriba sale volando y la de abajo se queda un momento
		flash(WHITE, 0.5)
		shake(2.5, 0.35)
		local rar = Config.Rarities[result.pet.rarity] or Config.Rarities.Comun
		local tierR = rar.tier or 0
		local shellColor = egg.PrimaryPart.Color
		burst(egg:GetPivot().Position, shellColor)
		vfxHuevo("EclosionEstallido", egg:GetPivot().Position, eggId)
		ar("Estallido", arCtx)
		-- Huevos vóxel (Blender): la tapa vuela, la base se apaga, trozos y columna de luz (HuevosModelo.Burst)
		local okBurst, hechoBurst = pcall(HuevosModelo.Burst, egg, base, scene)
		if not (okBurst and hechoBurst) then
		local cap = make("Part", { Size = Vector3.new(4, 2.6, 4), Color = shellColor, Material = egg.PrimaryPart.Material, Anchored = true, CanCollide = false,
			CFrame = base * CFrame.new(0, 1.4, 0) }, scene)
		make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, cap)
		local cup = make("Part", { Size = Vector3.new(4, 2.6, 4), Color = shellColor, Material = egg.PrimaryPart.Material, Anchored = true, CanCollide = false,
			CFrame = base * CFrame.new(0, -1.4, 0) }, scene)
		make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, cup)
		egg:Destroy()
		task.spawn(function()
			local c0 = os.clock()
			while cap.Parent and os.clock() - c0 < 1.2 do
				local t = os.clock() - c0
				cap.CFrame = base * CFrame.new(t * 6, 1.4 + t * 18 - 14 * t * t, t * 3) * CFrame.Angles(t * 5, 0, t * 7)
				cap.Transparency = math.max(0, (t - 0.7) / 0.5)
				cup.CFrame = base * CFrame.new(0, -1.4 - t * 2, 0) * CFrame.Angles(0, 0, math.sin(t * 20) * 0.1 * (1 - t))
				cup.Transparency = math.max(0, (t - 0.4) / 0.6)
				task.wait()
			end
			cap:Destroy()
			cup:Destroy()
		end)
		end
		if lines then
			pcall(lines.Fade, 0, 0.4)
			task.delay(0.5, function()
				pcall(lines.Destroy)
			end)
		end
		tween(camera, 0.4, { FieldOfView = 55 })
		tween(nameLbl, 0.3, { TextTransparency = 1 })
		task.delay(0.35, function()
			nameLbl:Destroy()
		end)
		camera.CFrame = CFrame.lookAt(SCENE_POS + Vector3.new(0, 6.5, 19), SCENE_POS + Vector3.new(0, 5, 0))
		local creature, rig, cbase, csize = spawnCreature(result, SCENE_POS + Vector3.new(0, 2.1, 0), tierR)
		if creature and creature.PrimaryPart then
			ar("EntradaFX", creature, tierR, creature.PrimaryPart.CFrame * CFrame.new(0, 4, 0))
		end
		task.wait(0.35 + (ar("DuracionEntrada", tierR) or 0))

		-- 4) Revelado en incógnito (silueta, "1 entre X", pistas) con la cámara rodeando a la criatura:
		--    más amplio y cercano cuanto más rara (Común: un leve acercamiento; Mítico/Secreto: medio giro)
		local orbitOn = creature ~= nil
		local stdCF = CFrame.lookAt(SCENE_POS + Vector3.new(0, 6.5, 19), SCENE_POS + Vector3.new(0, 5, 0))
		if orbitOn then
			task.spawn(function()
				local amp = tierR >= 4 and 0.85 or tierR >= 3 and 0.55 or tierR >= 1 and 0.3 or 0.12
				local push = tierR >= 4 and 5 or tierR >= 3 and 3 or 1.5
				local c0 = os.clock()
				while orbitOn and opening do
					local t = os.clock() - c0
					local w = math.min(1, t / 0.8) -- entra poco a poco desde el plano fijo
					local ang = math.sin(t * 0.5) * amp * w
					local r = 19 - push * math.min(1, t / 3)
					local h = 6.5 - (tierR >= 4 and 1.5 or 0.5) * math.min(1, t / 3)
					camera.CFrame = CFrame.lookAt(SCENE_POS + Vector3.new(math.sin(ang) * r, h, math.cos(ang) * r), SCENE_POS + Vector3.new(0, 5, 0))
					RunService.RenderStepped:Wait()
				end
			end)
		end
		local okRev, errRev = pcall(Revelado.Play, gui, result, creature, { shake = shake, flash = flash })
		if not okRev then
			warn("[Revelado huevo] " .. tostring(errRev))
		end
		orbitOn = false
		vfxHuevo("EclosionRevelar", SCENE_POS + Vector3.new(0, 2.1, 0), result.pet.rarity, result.variant and result.variant.id)
		if tierR >= 4 then
			task.spawn(epicTitle, rar)
			shake(3, 0.5)
			flash(rar.color, 0.5)
		elseif tierR >= 1 then
			task.spawn(rarityBanner, rar)
		end
		-- vuelta suave al plano de la ficha
		RunService.RenderStepped:Wait()
		tween(camera, 0.5, { CFrame = stdCF }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		task.wait(0.5)
		-- Ficha anime con sus características (la misma que tras la carrera)
		if creature and rig then
			local okF, errF = pcall(Presentacion.Ficha, { model = creature, rig = rig, size = csize, endPos = cbase - Vector3.new(0, PetAnimator3D.HoverHeight(rig), 0),
				result = result, gui = gui, camera = camera, c = { shake = shake } })
			if not okF then
				warn("[Ficha huevo] " .. tostring(errF))
			end
		end
		resultCard(result)
		spinConn:Disconnect()
		if creature then
			creature:Destroy()
		end
	end)
	if not ok then
		warn("[TiendaCliente] huevo: " .. tostring(err))
	end
	-- Vuelta al juego con transición
	local fade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 29 }, gui)
	tween(fade, 0.2, { BackgroundTransparency = 0 })
	task.wait(0.22)
	vfxHuevo("EclosionFin")
	ar("Fin")
	local lc = game:GetService("Lighting"):FindFirstChild("HuevoClimax")
	if lc then
		lc:Destroy()
	end
	scene:Destroy()
	camera.CameraType = oldType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or oldType
	camera.FieldOfView = oldFov
	camera.CFrame = oldCF
	if hrp and hrp.Parent then
		hrp.Anchored = wasAnchored or false
	end
	tween(fade, 0.3, { BackgroundTransparency = 1 })
	task.delay(0.32, function()
		fade:Destroy()
	end)
	hud.Visible = true
	for _, g in ipairs(hiddenGuis) do
		g.Enabled = true
	end
	opening = false
	-- libera el bloqueo del servidor (lanzarse / abrir otro) en cuanto termina la escena
	task.spawn(pcall, function()
		TiendaFunc:InvokeServer("huevoFin", result.id)
	end)
	if wasOpen then
		openShop(tabBefore)
	end
end

-- ALPHA 1.4: abrir varios huevos a la vez. Sin escena larga: los huevos tiemblan, revientan y salen todas las criaturas en
-- una cuadrícula, de la más común a la más rara. Lo que toca ya lo decidió el servidor.
function HV.varios(lista, h)
	local w0 = os.clock()
	while opening and os.clock() - w0 < 60 do
		task.wait(0.2)
	end
	if opening or #lista == 0 then
		return
	end
	opening = true
	local wasOpen = shopOpen
	if shopOpen then
		closeShop()
	end
	hud.Visible = false
	local ocultas = {}
	for _, name in ipairs({ "MainUI", "HUDExtra", "BotonJugarGui", "MenuSLOP", "Extras", "EmotesSLOP", "IndiceSLOP" }) do
		local g = player.PlayerGui:FindFirstChild(name)
		if g and g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(ocultas, g)
		end
	end
	local PrioridadUI = require(ReplicatedStorage:WaitForChild("PrioridadUI"))
	PrioridadUI.Bloquear("VariosHuevos", true)
	local ultimo = lista[#lista].id -- el servidor espera el id del último huevo abierto

	local velo = make("Frame", { Active = true, Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.fromRGB(14, 12, 24),
		BackgroundTransparency = 1, ZIndex = 20 }, gui)
	tween(velo, 0.2, { BackgroundTransparency = 0.12 })
	local ok, err = pcall(function()
		local marco = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1000, 600),
			BackgroundTransparency = 1 }, velo)
		local v = camera.ViewportSize
		make("UIScale", { Scale = math.clamp(math.min(v.X / 1080, v.Y / 640), 0.45, 1.3) }, marco)
		local titulo = label({ Text = h.nombre .. "  x" .. #lista, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 6), TextColor3 = h.color:Lerp(WHITE, 0.4) }, marco)

		-- huevos temblando cada vez más
		local huevos = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, marco)
		local n = math.min(#lista, 3)
		local vistas = {}
		for i = 1, n do
			local vf = eggViewport(huevos, h.id, UDim2.fromOffset(260, 260), UDim2.fromOffset(500 - 130 + (i - (n + 1) / 2) * 250, 170))
			vf:FindFirstChildOfClass("Camera").FieldOfView = 46
			vistas[i] = vf
		end
		local t0 = os.clock()
		while os.clock() - t0 < 1.3 do
			local a = (os.clock() - t0) / 1.3
			for i, vf in ipairs(vistas) do
				vf.Rotation = math.sin(os.clock() * (18 + a * 30) + i) * (3 + a * 13)
			end
			task.wait()
		end
		huevos:Destroy()
		flash(WHITE, 0.4)

		local orden = table.clone(lista)
		local function tier(r)
			return (Config.Rarities[r.pet.rarity] or Config.Rarities.Comun).tier or 0
		end
		table.sort(orden, function(a, b)
			if tier(a) ~= tier(b) then
				return tier(a) < tier(b)
			elseif a.income ~= b.income then
				return a.income < b.income
			end
			return a.id < b.id
		end)
		local cols = #orden <= 3 and #orden or #orden <= 10 and 5 or 10
		local cw = #orden <= 10 and 176 or 92
		local ch = #orden <= 10 and 206 or 84
		local filas = math.ceil(#orden / cols)
		local x0 = 500 - (cols * cw + (cols - 1) * 6) / 2
		local y0 = 284 - (filas * ch + (filas - 1) * 6) / 2
		local guardadas, monedas = 0, 0
		for i, r in ipairs(orden) do
			if r.added then
				guardadas += 1
			end
			monedas += r.sold or 0
			local col = rarityColor(r.pet.rarity)
			local rar = Config.Rarities[r.pet.rarity] or Config.Rarities.Comun
			local c = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(cw, ch), BackgroundColor3 = WHITE,
				Position = UDim2.fromOffset(x0 + ((i - 1) % cols) * (cw + 6) + cw / 2, y0 + ((i - 1) // cols) * (ch + 6) + ch / 2) }, marco)
			corner(c, 12)
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new(col:Lerp(DARK, 0.25), DARK) }, c)
			stroke(c, r.variant.id ~= "Normal" and r.variant.color or col, r.variant.id ~= "Normal" and 4 or 2.5)
			local sc = make("UIScale", { Scale = 0 }, c)
			local grande = ch > 100
			label({ Text = (r.variant.icono ~= "" and r.variant.icono .. " " or "") .. r.pet.name, Size = UDim2.new(1, -8, 0, grande and 22 or 15),
				Position = UDim2.new(0, 4, 1, grande and -48 or -19), ZIndex = 3 }, c)
			if grande then
				label({ Text = rar.label, Size = UDim2.new(1, -8, 0, 17), Position = UDim2.new(0, 4, 1, -24), TextColor3 = col, ZIndex = 3 }, c)
			end
			local plantilla = Modelos3D and Modelos3D.Get(r.pet.name, 1)
			if plantilla then
				local vf = PetVisuals3D.Viewport(plantilla, { Size = UDim2.new(1, -4, 1, grande and -52 or -20), Position = UDim2.fromOffset(2, 2) }, "Normal")
				if r.variant.id ~= "Normal" then -- teñida: el cristal del Diamante se ve roto en miniatura
					vf.ImageColor3 = r.variant.color
				end
				vf.Parent = c
			else
				label({ Text = r.pet.icon or "🐾", Size = UDim2.new(1, 0, 1, -54), ZIndex = 2 }, c)
			end
			tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			if (rar.tier or 0) >= 4 then
				flash(col, 0.35)
				task.wait(0.35)
			end
			task.wait(#orden > 10 and 0.03 or 0.12)
		end
		titulo.Text = "¡" .. #lista .. " criaturas!"
		label({ Text = "🎒 " .. guardadas .. " guardadas" .. (monedas > 0 and ("  ·  💰 " .. (#lista - guardadas) .. " vendidas por " .. Formulas.Abbrev(monedas)) or ""),
			Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 512), TextColor3 = Color3.fromRGB(225, 215, 245) }, marco)
		local listo = false
		button(marco, "¡Genial!", GREEN, UDim2.fromOffset(220, 48), UDim2.fromOffset(390, 544), function()
			listo = true
		end)
		local w1 = os.clock()
		while not listo and os.clock() - w1 < 25 do
			task.wait(0.1)
		end
	end)
	if not ok then
		warn("[TiendaCliente] varios huevos: " .. tostring(err))
	end
	velo:Destroy()
	hud.Visible = true
	for _, g in ipairs(ocultas) do
		g.Enabled = true
	end
	PrioridadUI.Bloquear("VariosHuevos", false)
	opening = false
	task.spawn(pcall, function()
		TiendaFunc:InvokeServer("huevoFin", ultimo)
	end)
	if wasOpen then
		openShop("Huevos")
	end
end

-- Solo en Studio: prueba visual de la apertura con una rareza elegida (no da nada; el servidor no interviene)
if RunService:IsStudio() then
	local prueba = Instance.new("BindableEvent")
	prueba.Name = "PruebaApertura"
	prueba.Event:Connect(function(result, color)
		task.spawn(openEgg, result, color or Color3.fromRGB(255, 200, 80))
	end)
	prueba.Parent = script
end

-- =====================================================================
-- 🤝 TRADES
-- =====================================================================
local tradeWin = make("Frame", { Name = "Trade", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(780, 500),
	BackgroundColor3 = PANEL, Visible = false, ZIndex = 10 }, gui)
corner(tradeWin, 18)
stroke(tradeWin, Color3.fromRGB(60, 170, 255), 4)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(40, 60, 100), Color3.fromRGB(24, 26, 44)) }, tradeWin)
local tradeScale = make("UIScale", {}, tradeWin)
local tradeTitle = label({ Text = "🤝 TRADE", Size = UDim2.new(1, -140, 0, 44), Position = UDim2.fromOffset(20, 10), TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 11 }, tradeWin)
local tradeClose = button(tradeWin, "X", RED, UDim2.fromOffset(44, 44), UDim2.new(1, -56, 0, 10))
tradeClose.button.ZIndex = 11
local tradeBody = make("Frame", { Size = UDim2.new(1, -40, 1, -70), Position = UDim2.fromOffset(20, 60), BackgroundTransparency = 1, ZIndex = 11 }, tradeWin)

local inTrade = false
local tradeState
local myOffer = {}
local myPets = {}

local function clearBody()
	for _, c in ipairs(tradeBody:GetChildren()) do
		c:Destroy()
	end
end

require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI")).Vigilar("Intercambio", tradeWin)
local function showTradeWin(on)
	if on and not tradeWin.Visible then
		tradeWin.Visible = true
		tradeScale.Scale = fitScale() * 0.6
		tween(tradeScale, 0.3, { Scale = fitScale() }, Enum.EasingStyle.Back)
	elseif not on then
		tradeWin.Visible = false
	end
end

local function petSlot(parent, p, onClick, highlight)
	local col = p and rarityColor(p.rarity) or Color3.fromRGB(80, 80, 100)
	local b = make("TextButton", { BackgroundColor3 = DARK, AutoButtonColor = true, Text = "", ZIndex = 12 }, parent)
	corner(b, 10)
	stroke(b, highlight and GOLD or col, highlight and 3 or 2)
	if p then
		label({ Text = petIcon(p.name), Size = UDim2.new(1, 0, 0.45, 0), Position = UDim2.fromScale(0, 0.04), ZIndex = 13, NoStroke = true }, b)
		label({ Text = (p.icono ~= "" and p.icono .. " " or "") .. p.name, Size = UDim2.new(1, -6, 0.22, 0), Position = UDim2.new(0, 3, 0.5, 0),
			TextColor3 = col, ZIndex = 13 }, b)
		label({ Text = "💰" .. Formulas.Abbrev(p.income) .. "/s", Size = UDim2.new(1, -6, 0.2, 0), Position = UDim2.new(0, 3, 0.75, 0), TextColor3 = GOLD,
			ZIndex = 13 }, b)
	else
		label({ Text = "+", Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromRGB(90, 90, 120), ZIndex = 13, NoStroke = true }, b)
	end
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end

local renderTrade
local function sendOffer()
	local ok, msg = TradeFunc:InvokeServer("poner", myOffer)
	if not ok and msg then
		toast(msg, RED)
	end
end

renderTrade = function()
	clearBody()
	local s = tradeState
	if not s then
		return
	end
	tradeTitle.Text = "🤝 TRADE con " .. s.otro
	local function side(x, titleTxt, list, mine)
		local box = make("Frame", { Size = UDim2.new(0.5, -8, 0, 190), Position = UDim2.new(x, x > 0 and 8 or 0, 0, 0), BackgroundColor3 = DARK,
			BackgroundTransparency = 0.2, ZIndex = 11 }, tradeBody)
		corner(box, 14)
		local ready = mine and s.listoYo or (not mine and s.listoOtro)
		stroke(box, ready and GREEN or Color3.fromRGB(90, 90, 130), 3)
		label({ Text = titleTxt .. (ready and "  ✅" or ""), Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 6),
			TextColor3 = ready and GREEN or WHITE, ZIndex = 12 }, box)
		local slots = make("Frame", { Size = UDim2.new(1, -16, 1, -46), Position = UDim2.fromOffset(8, 40), BackgroundTransparency = 1, ZIndex = 12 }, box)
		make("UIGridLayout", { CellSize = UDim2.new(0.25, -6, 1, 0), CellPadding = UDim2.fromOffset(6, 0) }, slots)
		for i = 1, T.Trade.MaxPorLado do
			local p = list[i]
			petSlot(slots, p, mine and p and function()
				local idx = table.find(myOffer, p.id)
				if idx then
					table.remove(myOffer, idx)
					sendOffer()
				end
			end or nil)
		end
	end
	side(0, "Tú das", s.mia, true)
	side(0.5, s.otro .. " da", s.suya, false)

	-- Tus criaturas (pulsa para añadir/quitar)
	label({ Text = "Tus criaturas (pulsa para ofrecer, máx. " .. T.Trade.MaxPorLado .. ")", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 198),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(200, 210, 240), ZIndex = 12 }, tradeBody)
	local inv = make("ScrollingFrame", { Size = UDim2.new(1, -230, 1, -230), Position = UDim2.fromOffset(0, 226), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 12 }, tradeBody)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(100, 100), CellPadding = UDim2.fromOffset(6, 6) }, inv)
	for _, p in ipairs(myPets) do
		local sel = table.find(myOffer, p.id) ~= nil
		petSlot(inv, p, function()
			local idx = table.find(myOffer, p.id)
			if idx then
				table.remove(myOffer, idx)
			elseif #myOffer < T.Trade.MaxPorLado then
				table.insert(myOffer, p.id)
			else
				toast("Máximo " .. T.Trade.MaxPorLado .. " criaturas", RED)
				return
			end
			sendOffer()
		end, sel)
	end
	-- Estado y botones
	local status = label({ Text = "", Size = UDim2.fromOffset(210, 60), Position = UDim2.new(1, -210, 0, 226), ZIndex = 12 }, tradeBody)
	if s.cuenta then
		status.Text = "⏳ Intercambio en " .. math.ceil(s.cuenta) .. "…"
		status.TextColor3 = GREEN
		local endT = os.clock() + s.cuenta
		task.spawn(function()
			while status.Parent and os.clock() < endT do
				status.Text = "⏳ Intercambio en " .. math.ceil(endT - os.clock()) .. "…"
				task.wait(0.1)
			end
		end)
	elseif s.listoYo then
		status.Text = "Esperando a " .. s.otro .. "…"
	else
		status.Text = "Revisa la oferta y pulsa Listo"
	end
	local readyBtn = button(tradeBody, s.listoYo and "↩ Quitar listo" or "✅ Listo", s.listoYo and Color3.fromRGB(255, 160, 40) or GREEN,
		UDim2.fromOffset(210, 52), UDim2.new(1, -210, 0, 292), function()
			TradeFunc:InvokeServer("listo", not s.listoYo)
		end)
	readyBtn.button.ZIndex = 12
	local cancelBtn = button(tradeBody, "❌ Cancelar", RED, UDim2.fromOffset(210, 44), UDim2.new(1, -210, 0, 352), function()
		TradeFunc:InvokeServer("cancelar")
	end)
	cancelBtn.button.ZIndex = 12
end

local function renderInvite()
	clearBody()
	tradeTitle.Text = "🤝 TRADE: elige jugador"
	local list = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 11 }, tradeBody)
	make("UIListLayout", { Padding = UDim.new(0, 8) }, list)
	local any = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			any = true
			local row = make("Frame", { Size = UDim2.new(1, -10, 0, 60), BackgroundColor3 = DARK, ZIndex = 12 }, list)
			corner(row, 12)
			stroke(row, Color3.fromRGB(60, 170, 255), 2)
			label({ Text = "👤 " .. p.DisplayName .. "  (@" .. p.Name .. ")", Size = UDim2.new(0.65, -10, 1, -18), Position = UDim2.fromOffset(12, 9),
				TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 }, row)
			local b = button(row, "Invitar", Color3.fromRGB(60, 170, 255), UDim2.new(0.3, 0, 1, -14), UDim2.new(0.68, 0, 0, 7), function()
				local ok, msg = TradeFunc:InvokeServer("pedir", p.UserId)
				toast(msg or "", ok and GREEN or RED)
			end)
			b.button.ZIndex = 13
		end
	end
	if not any then
		label({ Text = "No hay más jugadores en el servidor.\nInvita a un amigo para hacer trades 🤝", Size = UDim2.new(1, 0, 0, 90),
			TextColor3 = Color3.fromRGB(200, 210, 240), ZIndex = 12 }, list)
	end
end

local function refreshMyPets()
	local ok, list = TiendaFunc:InvokeServer("mascotas")
	if ok then
		myPets = list
	end
end

openTrade = function()
	if tradeWin.Visible then
		if not inTrade then
			showTradeWin(false)
		end
		return
	end
	if inTrade then
		refreshMyPets()
		renderTrade()
	else
		renderInvite()
	end
	showTradeWin(true)
end
tradeClose.button.Activated:Connect(function()
	if inTrade then
		TradeFunc:InvokeServer("cancelar")
	end
	showTradeWin(false)
end)

-- Invitación que llega
local function inviteCard(fromName, fromId)
	local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 130), Size = UDim2.fromOffset(440, 120),
		BackgroundColor3 = DARK, ZIndex = 15 }, gui)
	corner(f, 14)
	stroke(f, Color3.fromRGB(60, 170, 255), 3)
	local sc = make("UIScale", { Scale = 0.4 }, f)
	tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	label({ Text = "🤝 " .. fromName .. " quiere hacer un trade", Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 8), ZIndex = 16 }, f)
	local function answer(a)
		local ok, msg = TradeFunc:InvokeServer(a, fromId)
		if not ok and msg then
			toast(msg, RED)
		end
		f:Destroy()
	end
	local yes = button(f, "Aceptar", GREEN, UDim2.fromOffset(190, 50), UDim2.fromOffset(20, 60), function()
		answer("aceptar")
	end)
	local no = button(f, "Rechazar", RED, UDim2.fromOffset(190, 50), UDim2.fromOffset(230, 60), function()
		answer("rechazar")
	end)
	yes.button.ZIndex = 16
	no.button.ZIndex = 16
	task.delay(30, function()
		if f.Parent then
			f:Destroy()
		end
	end)
end

TradeAviso.OnClientEvent:Connect(function(msg)
	if msg.tipo == "invitacion" then
		inviteCard(msg.de, msg.deId)
	elseif msg.tipo == "estado" then
		if not inTrade then
			inTrade = true
			myOffer = {}
			refreshMyPets()
		end
		tradeState = msg
		myOffer = {}
		for _, p in ipairs(msg.mia) do
			table.insert(myOffer, p.id)
		end
		showTradeWin(true)
		renderTrade()
	elseif msg.tipo == "hecho" then
		toast("🤝 ¡Trade completado! Recibes " .. msg.recibes .. " criatura(s)", GREEN)
		flash(Color3.fromRGB(120, 220, 255), 0.5)
	elseif msg.tipo == "fin" then
		inTrade = false
		tradeState = nil
		showTradeWin(false)
		if msg.msg then
			toast(msg.msg, Color3.fromRGB(255, 170, 80))
		end
	end
end)

-- =====================================================================
-- AVISOS DE LA TIENDA (huevo comprado con Robux, ficha de evento recogida)
-- =====================================================================
TiendaAviso.OnClientEvent:Connect(function(msg)
	if msg.tipo == "abrir" and msg.result then
		task.spawn(openEgg, msg.result, typeof(msg.color) == "Color3" and msg.color or Color3.fromRGB(170, 90, 255))
	elseif msg.tipo == "ficha" then
		fichas = msg.total
		toast("🎉 +1 Huevo de evento (tienes " .. msg.total .. "). Ábrelo en 💎 Tienda+", Color3.fromRGB(255, 160, 80))
	end
end)

DataUpdated.OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then
		return
	end
	if snap.Coins then
		coins = snap.Coins
		coinLbl.Text = "💰 " .. Formulas.Abbrev(coins)
	end
	if snap.Pets then
		HV.mascotas = #snap.Pets -- para avisar si no caben las de una compra de varios huevos
	end
	if snap.FichasEvento then
		fichas = snap.FichasEvento
	end
end)

-- Huevos de evento del lobby: flotan y giran (los pone el servidor)
local function animateEgg(egg)
	task.spawn(function()
		local baseY = egg:GetAttribute("BaseY") or egg.Position.Y
		local x, z = egg.Position.X, egg.Position.Z
		local ph = math.random() * 6
		-- El servidor pone una esfera simple; aquí se ve el huevo Festivo 3D en su lugar
		local model = HuevosModelo.Build("Evento")
		egg.LocalTransparencyModifier = 1
		for _, d in ipairs(egg:GetChildren()) do
			if d:IsA("ParticleEmitter") then
				d.Enabled = false
			end
		end
		-- Haz de luz que lo señala desde lejos
		local beam = make("Part", { Name = "HazHuevo", Size = Vector3.new(0.6, 30, 0.6), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			CastShadow = false, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 170, 80), Transparency = 0.7 }, model)
		model.Parent = workspace
		while egg.Parent do
			local t = os.clock() + ph
			local cf = CFrame.new(x, baseY + 0.6 + math.sin(t * 2.2) * 0.5, z)
			egg.CFrame = cf
			HuevosModelo.Animate(model, t, cf * CFrame.new(0, 0, 0), 0)
			beam.CFrame = CFrame.new(x, baseY + 15, z)
			beam.Transparency = 0.65 + math.sin(t * 3) * 0.15
			task.wait()
		end
		model:Destroy()
	end)
end
CollectionService:GetInstanceAddedSignal("HuevoEvento"):Connect(animateEgg)

-- 🥚 Paneles de las incubadoras: enseñan TU precio (el mismo que cobra el servidor), no el "desde" mínimo
task.spawn(function()
	while true do
		local map = workspace:FindFirstChild("Map")
		local panels = {}
		if map then
			for _, h in ipairs(T.Huevos) do
				local inc = map:FindFirstChild("Incubadora_" .. h.id, true)
				local panel = inc and inc:FindFirstChild("PanelIncubadora")
				local lbl = panel and panel:FindFirstChildWhichIsA("TextLabel", true)
				if lbl then
					panels[h.id] = { lbl = lbl, h = h }
				end
			end
		end
		if next(panels) and not opening then
			refreshInfo()
			if info and info.huevos then
				for id, p in pairs(panels) do
					local n = info.huevos[id]
					if n then
						local of = info.oferta == id and ("  <font color='#FF7A66'>-" .. tostring(info.ofertaPct or 40) .. "%</font>") or ""
						p.lbl.Text = p.h.nombre .. "\n<font size='12' color='#FFE27A'>💰 " .. Formulas.Abbrev(n) .. "</font>" .. of
					end
				end
			end
		end
		task.wait(30)
	end
end)
for _, e in ipairs(CollectionService:GetTagged("HuevoEvento")) do
	animateEgg(e)
end

-- Fase C/D: los edificios del lobby (incubadoras, tienda premium) abren Tienda+ con su ProximityPrompt.
-- El prompt lleva el atributo "AbreTienda" con la pestaña (Huevos, Boosts, Robux...).
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, who)
	local tab = prompt:GetAttribute("AbreTienda")
	if who ~= player or type(tab) ~= "string" then
		return
	end
	if opening then
		return -- durante la apertura de un huevo no se abre la tienda
	end
	eggAccess = tab == "Huevos" or not T.HuevosSoloEnIncubadora
	if shopOpen then
		currentTab = tab
		renderTab()
	else
		openShop(tab)
	end
end)

-- Al empezar un evento, el botón de la tienda avisa
ReplicatedStorage:GetAttributeChangedSignal("Evento"):Connect(function()
	if ReplicatedStorage:GetAttribute("Evento") then
		shopBtn.set(okSlopIconos and "¡Evento!" or "🎉 Tienda+", Color3.fromRGB(255, 140, 60))
	else
		shopBtn.set(okSlopIconos and "Tienda+" or "💎 Tienda+", Color3.fromRGB(150, 90, 255))
	end
end)
