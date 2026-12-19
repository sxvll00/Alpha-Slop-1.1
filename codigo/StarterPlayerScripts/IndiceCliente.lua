-- LocalScript: StarterPlayerScripts/IndiceCliente  (ALPHA 1.4)
-- 📖 ÍNDICE DE CRIATURAS: ventana grande con todas las especies por zona. Las que no has tenido salen en silueta y con "???".
-- Pestañas a la derecha: todas las especies y, aparte, las que has tenido en Gold, Diamante, Shiny y Festiva.
-- Se abre desde el menú del costado (Mascotas > Índice). Solo lee: lo descubierto y los premios los lleva el servidor (Misiones).
-- Rendimiento: solo existen las tarjetas que se ven; las miniaturas 3D se montan de una en una y se borran al alejarse.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local X = require(ReplicatedStorage:WaitForChild("ExtrasConfig"))
local Menu = require(ReplicatedStorage:WaitForChild("SlopUI"):WaitForChild("Menu"))
local PrioridadUI = require(ReplicatedStorage:WaitForChild("PrioridadUI"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local estadoF = Remotes:WaitForChild("IndiceEstado", 60)
local cambiaE = Remotes:WaitForChild("IndiceCambia", 60)
if not (estadoF and cambiaE) then
	warn("[Índice] faltan los remotos del servidor")
	return
end
local M3D = ReplicatedStorage:WaitForChild("Mascotas3D", 30)
local Modelos = M3D and require(M3D:WaitForChild("Modelos"))
local PetVisuals = M3D and require(M3D:WaitForChild("PetVisuals"))

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local TINTA, PANEL, PANEL2, FONDO = rgb(8, 8, 10), rgb(32, 32, 38), rgb(44, 44, 52), rgb(22, 22, 28)
local TEXTO, GRIS, ORO, ROJO, VERDE = rgb(255, 248, 236), rgb(170, 170, 186), rgb(255, 205, 90), rgb(235, 70, 80), rgb(80, 210, 110)
local ROSA, MORADO = rgb(255, 120, 170), rgb(150, 80, 235)
local FUENTE = Enum.Font.FredokaOne

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function corner(o, r)
	return make("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end
local function stroke(o, c, t)
	return make("UIStroke", { Color = c, Thickness = t, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round }, o)
end
local function degradado(o, a, b, rot)
	return make("UIGradient", { Rotation = rot or 90, Color = ColorSequence.new(a, b) }, o)
end
local function texto(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = FUENTE, TextColor3 = TEXTO, TextScaled = true }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	make("UIStroke", { Color = TINTA, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Round }, l)
	return l
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local ARCOIRIS = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 90, 110)), ColorSequenceKeypoint.new(0.25, rgb(255, 200, 70)),
	ColorSequenceKeypoint.new(0.5, rgb(90, 220, 120)), ColorSequenceKeypoint.new(0.75, rgb(80, 170, 255)), ColorSequenceKeypoint.new(1, rgb(200, 100, 255)) })

-- Libro dibujado con marcos (no hace falta subir ninguna imagen)
local function libro(parent, pos, color)
	local f = make("Frame", { Position = pos, Size = UDim2.fromOffset(50, 56), BackgroundTransparency = 1, Rotation = -10 }, parent)
	local hojas = make("Frame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(44, 50), BackgroundColor3 = TEXTO }, f)
	corner(hojas, 6)
	stroke(hojas, TINTA, 3)
	local tapa = make("Frame", { Size = UDim2.fromOffset(44, 50), BackgroundColor3 = color, ZIndex = 2 }, f)
	corner(tapa, 7)
	stroke(tapa, TINTA, 3)
	local lomo = make("Frame", { Size = UDim2.new(0, 8, 1, 0), BackgroundColor3 = color:Lerp(TINTA, 0.4), BorderSizePixel = 0, ZIndex = 3 }, tapa)
	corner(lomo, 7)
	local huella = make("TextLabel", { BackgroundTransparency = 1, Text = "🐾", TextScaled = true, Font = FUENTE, Size = UDim2.fromOffset(26, 26),
		Position = UDim2.fromOffset(13, 11), ZIndex = 4 }, tapa)
	huella.Name = "Huella"
	return f
end

-- =====================================================================
-- DATOS: todas las especies por zona (y al final las de evento)
-- =====================================================================
local secciones = {} -- { nombre, icono, color, zona = n o nil, pets = { { name, rarity, n } } }
local totalEspecies = 0
for i, b in ipairs(Config.Biomes) do
	table.insert(secciones, { nombre = b.nombre or b.id, icono = b.icon, color = b.color, zona = i, lista = b.pets })
end
for _, b in ipairs(Config.EventBiomes or {}) do
	table.insert(secciones, { nombre = b.nombre or b.id, icono = b.icon, color = b.color, evento = true, lista = b.pets })
end
for _, s in ipairs(secciones) do
	s.pets = {}
	for _, p in ipairs(s.lista) do
		totalEspecies += 1
		table.insert(s.pets, { pet = p, n = totalEspecies })
	end
end

local PESTANAS = { { id = "Normal", nombre = "ESPECIES", a = rgb(255, 150, 190), b = rgb(200, 80, 220) } }
for _, v in ipairs(Config.Variants) do
	if v.id ~= "Normal" then
		table.insert(PESTANAS, { id = v.id, nombre = Formulas.Upper(v.label), icono = v.icono, variante = v, a = v.color:Lerp(WHITE, 0.25), b = v.color:Lerp(TINTA, 0.3) })
	end
end

local estado = { especies = {}, variantes = {}, zonas = {} }
local actual = PESTANAS[1]

local function tiene(nombre, pestana)
	if pestana.id == "Normal" then
		return estado.especies[nombre] == true
	end
	local v = estado.variantes[pestana.id]
	return type(v) == "table" and v[nombre] == true
end
-- Las criaturas de evento no pueden salir en Festiva: en esa pestaña no cuentan
local function cuenta(s, pestana)
	return not (s.evento and pestana.id == "Evento")
end
local function progreso(pestana)
	local tengo, total = 0, 0
	for _, s in ipairs(secciones) do
		if cuenta(s, pestana) then
			for _, e in ipairs(s.pets) do
				total += 1
				if tiene(e.pet.name, pestana) then
					tengo += 1
				end
			end
		end
	end
	return tengo, total
end
local function premioZona(i) -- la misma cuenta que Misiones.PremioZona (el que paga es el servidor)
	local cfg = X.Indice or { Base = 1000, Exp = 1.6 }
	return math.floor(cfg.Base * i ^ cfg.Exp / 100 + 0.5) * 100
end

-- =====================================================================
-- VENTANA
-- =====================================================================
local gui = make("ScreenGui", { Name = "IndiceSLOP", ResetOnSpawn = false, DisplayOrder = 9, ZIndexBehavior = Enum.ZIndexBehavior.Sibling },
	player:WaitForChild("PlayerGui"))
local ANCHO, ALTO = 850, 600
local raiz = make("Frame", { Name = "Indice", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.48, 0.5),
	Size = UDim2.fromOffset(ANCHO + 196, ALTO), BackgroundTransparency = 1, Visible = false }, gui)
local escala = make("UIScale", {}, raiz)
local function medida()
	local v = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(v.X / 1280, v.Y / 720), 0.5, 1.25)
end

local win = make("Frame", { Size = UDim2.fromOffset(ANCHO, ALTO), BackgroundColor3 = PANEL, Active = true }, raiz)
corner(win, 22)
stroke(win, TINTA, 6)
local cab = make("Frame", { Size = UDim2.new(1, 0, 0, 72), BackgroundColor3 = WHITE }, win)
corner(cab, 20)
degradado(cab, ROSA, MORADO, 12)
-- huellas de fondo en la cabecera
for i = 0, 7 do
	make("TextLabel", { BackgroundTransparency = 1, Text = "🐾", TextTransparency = 0.82, TextScaled = true, Font = FUENTE, Rotation = (i % 2 == 0) and 18 or -14,
		Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(250 + i * 62, (i % 2 == 0) and 6 or 32) }, cab)
end
libro(cab, UDim2.fromOffset(18, 7), rgb(90, 170, 255))
texto({ Text = "ÍNDICE", Size = UDim2.fromOffset(240, 46), Position = UDim2.fromOffset(82, 13), TextXAlignment = Enum.TextXAlignment.Left }, cab)
local cerrarB = make("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = ROJO, AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(46, 46) }, cab)
corner(cerrarB, 13)
stroke(cerrarB, TINTA, 4)
texto({ Text = "X", Size = UDim2.new(1, -14, 1, -14), Position = UDim2.fromOffset(7, 7) }, cerrarB)

local lista = make("ScrollingFrame", { Position = UDim2.fromOffset(12, 82), Size = UDim2.new(1, -24, 1, -176), BackgroundColor3 = FONDO,
	BorderSizePixel = 0, ScrollBarThickness = 10, ScrollBarImageColor3 = ROSA, CanvasSize = UDim2.new(),
	ScrollingDirection = Enum.ScrollingDirection.Y }, win)
corner(lista, 14)

-- pie: barra de progreso y siguiente premio
local pie = make("Frame", { Position = UDim2.new(0, 12, 1, -84), Size = UDim2.new(1, -24, 0, 72), BackgroundColor3 = PANEL2 }, win)
corner(pie, 16)
stroke(pie, TINTA, 3)
libro(pie, UDim2.fromOffset(12, 7), VERDE)
local barraF = make("Frame", { Position = UDim2.fromOffset(76, 15), Size = UDim2.fromOffset(440, 42), BackgroundColor3 = FONDO }, pie)
corner(barraF, 14)
stroke(barraF, TINTA, 3)
local barra = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE }, barraF)
corner(barra, 14)
local barraG = degradado(barra, rgb(150, 240, 120), rgb(60, 190, 90))
local barraT = texto({ Text = "", Size = UDim2.new(1, -20, 1, -14), Position = UDim2.fromOffset(10, 7), ZIndex = 3 }, barraF)
local premio = make("Frame", { Position = UDim2.fromOffset(532, 8), Size = UDim2.new(1, -542, 1, -16), BackgroundColor3 = FONDO }, pie)
corner(premio, 12)
local premioA = texto({ Text = "", Size = UDim2.new(1, -16, 0, 19), Position = UDim2.fromOffset(8, 7), TextColor3 = rgb(150, 235, 140) }, premio)
local premioB = texto({ Text = "", Size = UDim2.new(1, -16, 0, 23), Position = UDim2.fromOffset(8, 28), TextColor3 = ORO }, premio)

-- =====================================================================
-- TARJETAS (solo existen las que se ven)
-- =====================================================================
local COLS, CW, CH, HUECO, MARGEN, CABZ = 5, 152, 164, 9, 11, 46
local entradas = {} -- { x, y, s, e, card = nil }
local altoLienzo = 0
local vivas = {}
local cola = {} -- miniaturas pendientes
local encima = nil -- tarjeta con el ratón encima (gira)

local function quitar(en)
	if en.card then
		en.card:Destroy()
		en.card = nil
	end
	if encima == en then
		encima = nil
	end
	en.cam, en.version = nil, (en.version or 0) + 1
	vivas[en] = nil
end

local function crear(en)
	local pet = en.e.pet
	local rar = Config.Rarities[pet.rarity] or Config.Rarities.Comun
	local ok = tiene(pet.name, actual)
	local conocida = estado.especies[pet.name] == true
	local c = make("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(en.x, en.y), Size = UDim2.fromOffset(CW, CH),
		BackgroundColor3 = WHITE }, lista)
	corner(c, 14)
	degradado(c, ok and rar.color:Lerp(PANEL, 0.35) or rgb(70, 70, 84), ok and rar.color:Lerp(FONDO, 0.78) or rgb(38, 38, 48))
	local borde = stroke(c, ok and rar.color or rar.color:Lerp(TINTA, 0.62), 3)
	if pet.rarity == "Secreto" and ok then
		borde.Color = WHITE
		make("UIGradient", { Color = ARCOIRIS, Rotation = 35 }, borde)
	end
	local sc = make("UIScale", {}, c)
	texto({ Text = conocida and pet.name or "???", Size = UDim2.new(1, -14, 0, 20), Position = UDim2.fromOffset(7, 7), ZIndex = 4 }, c)
	texto({ Text = rar.label, Size = UDim2.new(1, -14, 0, 16), Position = UDim2.fromOffset(7, 27), ZIndex = 4,
		TextColor3 = rar.color }, c)
	texto({ Text = string.format("#%03d", en.e.n), Size = UDim2.fromOffset(50, 17), Position = UDim2.new(0, 8, 1, -23), ZIndex = 4,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = ok and TEXTO or GRIS }, c)
	if ok then
		texto({ Text = actual.icono and actual.icono ~= "" and actual.icono or "✅", Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -29, 1, -28), ZIndex = 4 }, c)
	end
	en.card, en.ok = c, ok
	vivas[en] = true
	table.insert(cola, { en = en, version = en.version })
	c.MouseEnter:Connect(function()
		encima = en
		tween(sc, 0.15, { Scale = 1.05 }, Enum.EasingStyle.Back)
	end)
	c.MouseLeave:Connect(function()
		if encima == en then
			encima = nil
		end
		tween(sc, 0.15, { Scale = 1 })
	end)
end

local function miniatura(it)
	local en = it.en
	local pet = en.e.pet
	local plantilla = Modelos and Modelos.Get(pet.name, 1) -- puede tardar la primera vez
	if not en.card or en.version ~= it.version then
		return
	end
	if plantilla then
		local vf, _, cam, centro, r = PetVisuals.Viewport(plantilla, nil, "Normal")
		if en.ok and actual.variante then
			vf.ImageColor3 = actual.variante.color -- teñida del color de la variante
		end
		vf.Size = UDim2.new(1, -16, 0, 104)
		vf.Position = UDim2.fromOffset(8, 44)
		vf.ZIndex = 2
		if not en.ok then
			vf.ImageColor3 = rgb(14, 14, 20) -- silueta
		end
		vf.Parent = en.card
		en.cam, en.centro, en.r = cam, centro, r
	else
		texto({ Text = en.ok and (pet.icon or "🐾") or "❓", Size = UDim2.fromOffset(70, 70), Position = UDim2.new(0.5, -35, 0, 58), ZIndex = 2 }, en.card)
	end
end

local abierta = false
local function limpiar()
	for en in pairs(table.clone(vivas)) do
		quitar(en)
	end
	table.clear(cola)
end

local function visibles()
	local lienzo = lista.AbsoluteCanvasSize.Y
	if altoLienzo <= 0 or lienzo <= 0 then
		return
	end
	local k = lienzo / altoLienzo -- px de pantalla por px de diseño (UIScale)
	local desde = lista.CanvasPosition.Y / k
	local alto = lista.AbsoluteWindowSize.Y / k
	for _, en in ipairs(entradas) do
		local dentro = en.y + CH > desde - 100 and en.y < desde + alto + 100
		if dentro and not en.card then
			crear(en)
		elseif en.card and (en.y + CH < desde - 500 or en.y > desde + alto + 500) then
			quitar(en)
		end
	end
end

local function montarLista()
	limpiar()
	for _, c in ipairs(lista:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	table.clear(entradas)
	local y = 10
	for _, s in ipairs(secciones) do
		if cuenta(s, actual) then
			local n = 0
			for _, e in ipairs(s.pets) do
				if tiene(e.pet.name, actual) then
					n += 1
				end
			end
			local completa = n == #s.pets
			local f = make("Frame", { Position = UDim2.fromOffset(MARGEN, y), Size = UDim2.fromOffset(COLS * CW + (COLS - 1) * HUECO, 36),
				BackgroundColor3 = WHITE }, lista)
			corner(f, 12)
			stroke(f, TINTA, 3)
			degradado(f, s.color, s.color:Lerp(TINTA, 0.55), 0)
			texto({ Text = (s.icono or "🌍") .. " " .. s.nombre .. (s.evento and "  · de evento" or ""), Size = UDim2.new(0.55, 0, 0, 24),
				Position = UDim2.fromOffset(12, 6), TextXAlignment = Enum.TextXAlignment.Left }, f)
			local der = n .. "/" .. #s.pets
			if actual.id == "Normal" and s.zona then
				der = (estado.zonas[tostring(s.zona)] and "✅ cobrado" or "💰 " .. Formulas.Abbrev(premioZona(s.zona))) .. "   " .. der
			end
			texto({ Text = der, Size = UDim2.new(0.42, 0, 0, 22), Position = UDim2.new(0.58, -12, 0, 7), TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = completa and rgb(170, 255, 150) or TEXTO }, f)
			y += CABZ
			for i, e in ipairs(s.pets) do
				table.insert(entradas, { s = s, e = e, x = MARGEN + ((i - 1) % COLS) * (CW + HUECO), y = y + ((i - 1) // COLS) * (CH + HUECO) })
			end
			y += math.ceil(#s.pets / COLS) * (CH + HUECO) + 10
		end
	end
	altoLienzo = y
	lista.CanvasSize = UDim2.fromOffset(0, y)
end

-- =====================================================================
-- PESTAÑAS (columna de la derecha)
-- =====================================================================
local columna = make("Frame", { Position = UDim2.fromOffset(ANCHO + 16, 78), Size = UDim2.fromOffset(180, 460), BackgroundTransparency = 1 }, raiz)
make("UIListLayout", { Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder }, columna)

local function pintarPie()
	for _, p in ipairs(PESTANAS) do
		local n, total = progreso(p)
		if p.contador then
			p.contador.Text = n .. "/" .. total
			p.borde.Color = p == actual and ORO or TINTA
			p.borde.Thickness = p == actual and 5 or 3
			tween(p.boton, 0.15, { Size = UDim2.fromOffset(p == actual and 180 or 164, 62) })
		end
	end
	local n, total = progreso(actual)
	barraT.Text = string.format("%d / %d DESCUBIERTAS", n, total) .. (actual.variante and " (" .. actual.nombre .. ")" or "")
	barra.Visible = n > 0
	tween(barra, 0.35, { Size = UDim2.fromScale(math.max(n / math.max(total, 1), 0.05), 1) })
	barraG.Color = actual.id == "Shiny" and ARCOIRIS or ColorSequence.new(actual.variante and actual.a or rgb(150, 240, 120), actual.variante and actual.b or rgb(60, 190, 90))
	if actual.id == "Normal" then
		-- la primera zona sin cobrar
		local mejor, faltan
		for _, s in ipairs(secciones) do
			if not mejor and s.zona and not estado.zonas[tostring(s.zona)] then
				local f = 0
				for _, e in ipairs(s.pets) do
					if not estado.especies[e.pet.name] then
						f += 1
					end
				end
				mejor, faltan = s, f
			end
		end
		if mejor then
			premioA.Text = "COMPLETA " .. Formulas.Upper(mejor.nombre) .. " · FALTAN " .. faltan
			premioB.Text = "💰 +" .. Formulas.Abbrev(premioZona(mejor.zona)) .. " monedas"
		else
			premioA.Text, premioB.Text = "¡TODAS LAS ZONAS!", "🏆 Índice completo"
		end
	elseif actual.id == "Evento" then
		premioA.Text, premioB.Text = "CÓMO SE CONSIGUE", "🎉 Huevos de evento"
	else
		local suma = 0
		for _, v in ipairs(Config.Variants) do
			suma += v.peso
		end
		premioA.Text = "CÓMO SE CONSIGUE"
		premioB.Text = string.format("🍀 %g %% · más en huevos", actual.variante.peso / suma * 100)
	end
end

for i, p in ipairs(PESTANAS) do
	local b = make("TextButton", { Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.fromOffset(164, 62), BackgroundColor3 = WHITE }, columna)
	corner(b, 16)
	p.boton, p.borde = b, stroke(b, TINTA, 3)
	local g = degradado(b, p.a, p.b)
	if p.id == "Shiny" then
		g.Color, g.Rotation = ARCOIRIS, 20
	end
	texto({ Text = (p.icono and p.icono ~= "" and p.icono .. " " or "📖 ") .. p.nombre, Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 23) }, b)
	local chip = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -10), Size = UDim2.fromOffset(78, 26), BackgroundColor3 = PANEL }, b)
	corner(chip, 9)
	stroke(chip, TINTA, 3)
	p.contador = texto({ Text = "", Size = UDim2.new(1, -10, 1, -8), Position = UDim2.fromOffset(5, 4), TextColor3 = p.a }, chip)
	b.Activated:Connect(function()
		if actual ~= p then
			actual = p
			lista.CanvasPosition = Vector2.zero
			montarLista()
			pintarPie()
		end
	end)
end

-- =====================================================================
-- ABRIR, CERRAR Y DATOS
-- =====================================================================
local function aplicar(s)
	if type(s) ~= "table" then
		return
	end
	estado = { especies = type(s.especies) == "table" and s.especies or {}, variantes = type(s.variantes) == "table" and s.variantes or {},
		zonas = type(s.zonas) == "table" and s.zonas or {} }
	if abierta then
		montarLista() -- conserva por dónde ibas
		pintarPie()
	end
end

local function cerrar()
	if not abierta then
		return
	end
	abierta = false
	raiz.Visible = false
	limpiar()
end

local function abrir()
	if abierta then
		cerrar()
		return
	end
	abierta = true
	raiz.Visible = true
	escala.Scale = medida() * 0.8
	tween(escala, 0.25, { Scale = medida() }, Enum.EasingStyle.Back)
	montarLista()
	pintarPie()
	task.spawn(function()
		local ok, s = pcall(estadoF.InvokeServer, estadoF)
		if ok then
			aplicar(s)
		end
	end)
	task.spawn(function()
		while abierta do
			visibles()
			local it = table.remove(cola, 1)
			while it and (not it.en.card or it.en.version ~= it.version) do
				it = table.remove(cola, 1)
			end
			if it then
				local ok, err = pcall(miniatura, it)
				if not ok then
					warn("[Índice] " .. tostring(err))
				end
			end
			RunService.Heartbeat:Wait()
		end
	end)
end
cerrarB.Activated:Connect(cerrar)
Menu.Registrar("Indice", abrir)
PrioridadUI.Vigilar("Indice", raiz)
cambiaE.OnClientEvent:Connect(aplicar)

task.spawn(function() -- para que la primera vez ya salga con lo tuyo
	for _ = 1, 20 do
		local ok, s = pcall(estadoF.InvokeServer, estadoF)
		if ok and type(s) == "table" then
			aplicar(s)
			break
		end
		task.wait(2)
	end
end)
task.spawn(function() -- si abres la tienda, el índice se quita (si no, quedaría encima)
	local tg = player.PlayerGui:WaitForChild("TiendaGui", 60)
	for _, n in ipairs(tg and { "Tienda", "Trade" } or {}) do
		local f = tg:WaitForChild(n, 60)
		if f then
			f:GetPropertyChangedSignal("Visible"):Connect(function()
				if f.Visible then
					cerrar()
				end
			end)
		end
	end
end)

task.spawn(function() -- y si despliegas el menú del costado, también
	local mg = player.PlayerGui:WaitForChild("MenuSLOP", 60)
	local f = mg and mg:WaitForChild("Desplegable", 60)
	if f then
		f:GetPropertyChangedSignal("Visible"):Connect(function()
			if f.Visible then
				cerrar()
			end
		end)
	end
end)

-- la criatura que señalas gira
RunService.RenderStepped:Connect(function()
	local en = encima
	if abierta and en and en.cam and en.cam.Parent then
		local a = os.clock() * 1.6
		en.cam.CFrame = CFrame.lookAt(en.centro + Vector3.new(math.sin(a), 0.3, -math.cos(a)).Unit * en.r * 2.2, en.centro)
	end
end)

-- nunca encima de una carrera, de un huevo ni de otra ventana
Lighting:GetAttributeChangedSignal("Cinematica"):Connect(function()
	if Lighting:GetAttribute("Cinematica") then
		cerrar()
	end
end)
player:GetAttributeChangedSignal("VentanaAbierta"):Connect(function()
	if player:GetAttribute("VentanaAbierta") then
		cerrar()
	end
end)
workspace.ChildAdded:Connect(function(c)
	if c.Name == "EscenaHuevo" then
		cerrar()
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonB then
		cerrar()
	end
end)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	escala.Scale = medida()
end)
