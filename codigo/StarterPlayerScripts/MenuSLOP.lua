-- LocalScript: StarterPlayerScripts.MenuSLOP
-- Remodelación F5 (nota 82): menú agrupado del HUD. Sustituye a los 13 botones sueltos (columna derecha, barra de abajo,
-- Tienda+/Trade, engranaje y emotes) por un dock de 5 categorías con iconos 3D hechos en Blender.
-- No abre nada por su cuenta: cada script registra en SlopUI.Menu lo que ya sabía abrir y aquí solo se llama.
-- Si una acción no está registrada (un script tardó o falló), su fila no sale. Menu.AGRUPADO = false lo desactiva.
-- También trae el panel ESTADÍSTICAS: solo lee los datos que manda el servidor (DataUpdated/GetData), no calcula nada nuevo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Menu = require(ReplicatedStorage:WaitForChild("SlopUI"):WaitForChild("Menu"))
if not Menu.AGRUPADO then
	return
end

local ATLAS = "rbxassetid://83054365358569"
local CELDA = 200
local ICONO = {
	cat_tienda = 0, cat_mascotas = 1, cat_personal = 2, cat_mejoras = 3, cat_stats = 4,
	tienda = 5, tienda_plus = 6, codigos = 7, regalo = 8, mascotas = 9,
	intercambio = 10, granja = 11, emotes = 12, musica = 13, ajustes = 14,
	rebirth = 15, auto = 16, biomas = 17, misiones = 18, trofeo = 19,
}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local TINTA = rgb(8, 8, 10)
local PANEL = rgb(32, 32, 38)
local PANEL2 = rgb(44, 44, 52)
local ORO = rgb(255, 205, 90)
local TEXTO = rgb(255, 248, 236)
local GRIS = rgb(170, 170, 186)
local ROJO = rgb(235, 64, 64)
local TITULO = Enum.Font.FredokaOne
local CUERPO = Enum.Font.GothamBold

-- Categorías y sus acciones (id = lo que registró cada script)
local CATS = {
	{ id = "Tienda", nombre = "TIENDA", corto = "Tienda", icono = "cat_tienda", color = rgb(255, 176, 60), items = {
		{ id = "TiendaPlus", nombre = "Tienda+", sub = "Huevos, boosts y ofertas", icono = "tienda_plus" },
		{ id = "Diario", nombre = "Regalo diario", sub = "Recompensa de cada día", icono = "regalo" },
		{ id = "Codigos", nombre = "Códigos", sub = "Canjea un código", icono = "codigos" },
	} },
	{ id = "Mascotas", nombre = "MASCOTAS", corto = "Mascotas", icono = "cat_mascotas", color = rgb(255, 120, 170), items = {
		{ id = "Mascotas", nombre = "Mis mascotas", sub = "Equipa, evoluciona y vende", icono = "mascotas" },
		{ id = "Indice", nombre = "Índice", sub = "Todas las que has descubierto", icono = "cat_mascotas", emoji = "📖" },
		{ id = "Trade", nombre = "Intercambio", sub = "Cambia mascotas con amigos", icono = "intercambio" },
		{ id = "Granja", nombre = "Mi granja", sub = "Viaja a tu parcela", icono = "granja" },
	} },
	{ id = "Personal", nombre = "PERSONALIZACIÓN", corto = "Estilo", icono = "cat_personal", color = rgb(190, 120, 255), items = {
		{ id = "Emotes", nombre = "Bailes", sub = "Elige un emote", icono = "emotes" },
		{ id = "Musica", nombre = "Música", sub = "Activar o quitar", icono = "musica" },
		{ id = "Ajustes", nombre = "Ajustes", sub = "Gráficos, sonido y más", icono = "ajustes" },
	} },
	{ id = "Mejoras", nombre = "MEJORAS", corto = "Mejoras", icono = "cat_mejoras", color = rgb(110, 220, 110), items = {
		{ id = "Rebirth", nombre = "Rebirth", sub = "Renace con más poder", icono = "rebirth" },
		{ id = "Auto", nombre = "Auto", sub = "Entrena y lanza solo", icono = "auto" },
		{ id = "Biomas", nombre = "Biomas", sub = "Cambia de mundo", icono = "biomas" },
	} },
	{ id = "Stats", nombre = "ESTADÍSTICAS", corto = "Stats", icono = "cat_stats", color = rgb(90, 180, 255), items = {
		{ id = "Estadisticas", nombre = "Mis estadísticas", sub = "Todo tu progreso", icono = "cat_stats" },
		{ id = "Misiones", nombre = "Misiones y logros", sub = "Retos de hoy", icono = "misiones" },
	} },
}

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
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function texto(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = TITULO, TextColor3 = TEXTO, TextScaled = true }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end
local function icono(nombre, props, parent)
	local i = ICONO[nombre] or 0
	local im = make("ImageLabel", { BackgroundTransparency = 1, Image = ATLAS, ImageRectSize = Vector2.new(CELDA, CELDA),
		ImageRectOffset = Vector2.new((i % 5) * CELDA, (i // 5) * CELDA), ScaleType = Enum.ScaleType.Fit }, parent)
	for k, v in pairs(props or {}) do
		im[k] = v
	end
	return im
end

local gui = make("ScreenGui", { Name = "MenuSLOP", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 8,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

-- Escala común (1280x720 de referencia, igual que el resto del HUD)
local escalas = {}
local function escalado(f)
	table.insert(escalas, make("UIScale", {}, f))
	return f
end
local function actualizarEscala()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = cam.ViewportSize
	local s = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.25)
	for _, sc in ipairs(escalas) do
		sc.Scale = s
	end
end

-- =====================================================================
-- DOCK (columna derecha con las 5 categorías)
-- =====================================================================
local B = 66
local dock = escalado(make("Frame", { Name = "Dock", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.45, 0),
	Size = UDim2.fromOffset(B, #CATS * B + (#CATS - 1) * 10), BackgroundTransparency = 1 }, gui))
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, dock)

local botones = {} -- [catId] = { btn, puntoFrame, sel, escala, icono }
local abierta = nil
local flyout, flyLista, flyTitulo, flyIcono, flyStroke, flyEsc

-- El desplegable va justo a la izquierda del dock; el dock encoge con la escala, así que se calcula cada vez
local function posFly(d)
	local s = escalas[1] and escalas[1].Scale or 1
	return UDim2.new(1, -(12 + (B + d) * s), 0.45, 0)
end

local function pintarSeleccion()
	for id, b in pairs(botones) do
		local on = id == abierta
		tween(b.sel, 0.15, { Transparency = on and 0 or 1 })
		tween(b.borde, 0.15, { Color = on and ORO or TINTA })
	end
end

local function cerrarFly()
	if not abierta then
		return
	end
	abierta = nil
	pintarSeleccion()
	flyout.Visible = false
end

local function avisoCat(cat)
	for _, it in ipairs(cat.items) do
		if Menu.TieneAviso(it.id) then
			return true
		end
	end
	return false
end

local filas = {} -- [actionId] = { punto, estado }
local function refrescarFila(id)
	local f = filas[id]
	if not f then
		return
	end
	f.punto.Visible = Menu.TieneAviso(id)
	local info = Menu.Info(id)
	if info and info.estado then
		local on = info.estado()
		f.estado.Visible = true
		f.estado.Text = on and "ON" or "OFF"
		f.estado.BackgroundColor3 = on and rgb(70, 190, 100) or rgb(110, 110, 124)
	end
end

local function abrirCat(cat)
	if abierta == cat.id then
		cerrarFly()
		return
	end
	abierta = cat.id
	pintarSeleccion()
	flyTitulo.Text = cat.nombre
	flyStroke.Color = cat.color
	flyIcono.ImageRectOffset = Vector2.new((ICONO[cat.icono] % 5) * CELDA, (ICONO[cat.icono] // 5) * CELDA)
	for _, c in ipairs(flyLista:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	table.clear(filas)
	local n = 0
	for i, it in ipairs(cat.items) do
		if Menu.Existe(it.id) then
			n += 1
			local fila = make("TextButton", { Name = it.id, Text = "", AutoButtonColor = false, LayoutOrder = i,
				Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = PANEL2 }, flyLista)
			corner(fila, 14)
			local fs = stroke(fila, TINTA, 2.5)
			local ic = icono(it.icono, { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(4, 4) }, fila)
			if it.emoji then -- acción sin dibujo en el atlas
				ic.Image = ""
				texto({ Text = it.emoji, Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4) }, ic)
			end
			texto({ Text = it.nombre, Size = UDim2.new(1, -120, 0, 24), Position = UDim2.fromOffset(60, 8),
				TextXAlignment = Enum.TextXAlignment.Left }, fila)
			texto({ Text = it.sub, Font = CUERPO, TextColor3 = GRIS, Size = UDim2.new(1, -120, 0, 15), Position = UDim2.fromOffset(60, 34),
				TextXAlignment = Enum.TextXAlignment.Left }, fila)
			local punto = make("Frame", { Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
				BackgroundColor3 = ROJO, Visible = false }, fila)
			corner(punto, 10)
			stroke(punto, TEXTO, 2)
			texto({ Text = "!", Size = UDim2.fromScale(1, 1) }, punto)
			local estado = texto({ Text = "", Size = UDim2.fromOffset(46, 24), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
				BackgroundTransparency = 0, Visible = false, TextColor3 = TEXTO }, fila)
			corner(estado, 12)
			make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, estado)
			filas[it.id] = { punto = punto, estado = estado }
			refrescarFila(it.id)
			-- hover y pulsación
			fila.MouseEnter:Connect(function()
				tween(fila, 0.12, { BackgroundColor3 = PANEL2:Lerp(cat.color, 0.25) })
				tween(fs, 0.12, { Color = cat.color })
				tween(ic, 0.18, { Rotation = 8, Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(2, 2) }, Enum.EasingStyle.Back)
			end)
			fila.MouseLeave:Connect(function()
				tween(fila, 0.15, { BackgroundColor3 = PANEL2 })
				tween(fs, 0.15, { Color = TINTA })
				tween(ic, 0.15, { Rotation = 0, Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(4, 4) })
			end)
			fila.Activated:Connect(function()
				tween(fila, 0.06, { BackgroundColor3 = cat.color })
				local info = Menu.Info(it.id)
				Menu.Abrir(it.id)
				if info and info.estado then
					task.delay(0.1, function()
						refrescarFila(it.id)
						tween(fila, 0.2, { BackgroundColor3 = PANEL2 })
					end)
				else
					cerrarFly()
				end
			end)
			-- entra escalonada
			local pad = make("UIScale", { Scale = 0.85 }, fila)
			task.delay(0.03 * n, function()
				tween(pad, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
	end
	local alto = 56 + n * 58 + math.max(0, n - 1) * 8 + 12
	flyout.Size = UDim2.fromOffset(280, alto)
	flyout.Visible = true
	flyout.Position = posFly(-20)
	local s = escalas[1] and escalas[1].Scale or 1
	flyEsc.Scale = s * 0.88
	tween(flyout, 0.22, { Position = posFly(12) }, Enum.EasingStyle.Back)
	tween(flyEsc, 0.22, { Scale = s }, Enum.EasingStyle.Back)
end

for i, cat in ipairs(CATS) do
	local btn = make("TextButton", { Name = cat.id, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(B, B),
		BackgroundColor3 = rgb(40, 40, 46), LayoutOrder = i }, dock)
	corner(btn, 18)
	local borde = stroke(btn, TINTA, 4)
	local interior = make("Frame", { Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), BackgroundColor3 = rgb(28, 28, 33) }, btn)
	corner(interior, 14)
	stroke(interior, rgb(70, 70, 82), 2)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), cat.color:Lerp(Color3.new(1, 1, 1), 0.55)) }, interior)
	local sel = make("UIStroke", { Color = ORO, Thickness = 3, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, interior)
	local ic = icono(cat.icono, { Size = UDim2.fromOffset(46, 46), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2) }, btn)
	local lbl = texto({ Text = cat.corto, Size = UDim2.new(1, 14, 0, 20), Position = UDim2.new(0, -7, 1, -19),
		TextColor3 = cat.color:Lerp(rgb(255, 240, 170), 0.45) }, btn)
	stroke(lbl, TINTA, 2.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local punto = make("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -15, 0, -7), BackgroundColor3 = ROJO,
		Visible = false, ZIndex = 4 }, btn)
	corner(punto, 11)
	stroke(punto, TEXTO, 2)
	texto({ Text = "!", Size = UDim2.fromScale(1, 1), ZIndex = 5 }, punto)
	local sc = make("UIScale", {}, btn)
	botones[cat.id] = { btn = btn, punto = punto, sel = sel, borde = borde, escala = sc, icono = ic }
	btn.MouseEnter:Connect(function()
		tween(sc, 0.15, { Scale = 1.08 }, Enum.EasingStyle.Back)
		tween(ic, 0.2, { Rotation = -8 }, Enum.EasingStyle.Back)
	end)
	btn.MouseLeave:Connect(function()
		tween(sc, 0.15, { Scale = 1 })
		tween(ic, 0.2, { Rotation = 0 })
	end)
	btn.MouseButton1Down:Connect(function()
		tween(sc, 0.08, { Scale = 0.9 })
	end)
	btn.MouseButton1Up:Connect(function()
		tween(sc, 0.18, { Scale = 1.05 }, Enum.EasingStyle.Back)
	end)
	btn.Activated:Connect(function()
		abrirCat(cat)
	end)
end

-- Panel desplegable a la izquierda del dock
flyout = escalado(make("Frame", { Name = "Desplegable", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(B + 24), 0.45, 0),
	Size = UDim2.fromOffset(280, 200), BackgroundColor3 = PANEL, Visible = false }, gui))
flyEsc = escalas[#escalas]
corner(flyout, 18)
flyStroke = stroke(flyout, ORO, 3)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(52, 52, 62), PANEL) }, flyout)
flyIcono = icono("cat_tienda", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 6) }, flyout)
flyTitulo = texto({ Text = "", Size = UDim2.new(1, -110, 0, 28), Position = UDim2.fromOffset(56, 12), TextXAlignment = Enum.TextXAlignment.Left }, flyout)
local cerrar = make("TextButton", { Text = "X", Font = TITULO, TextScaled = true, TextColor3 = TEXTO, AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = rgb(70, 70, 82), AutoButtonColor = true }, flyout)
corner(cerrar, 10)
make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, cerrar)
cerrar.Activated:Connect(cerrarFly)
flyLista = make("Frame", { Position = UDim2.fromOffset(10, 54), Size = UDim2.new(1, -20, 1, -62), BackgroundTransparency = 1 }, flyout)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, flyLista)

-- Puntos rojos: categoría = alguna acción con aviso. Late para que se note sin molestar.
local function refrescarAvisos()
	for _, cat in ipairs(CATS) do
		local b = botones[cat.id]
		local on = avisoCat(cat)
		if on and not b.punto.Visible then
			b.punto.Visible = true
			local ps = b.punto:FindFirstChildOfClass("UIScale") or make("UIScale", {}, b.punto)
			ps.Scale = 0.2
			tween(ps, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		elseif not on then
			b.punto.Visible = false
		end
	end
end
Menu.Cambio:Connect(function(id)
	refrescarAvisos()
	refrescarFila(id)
end)
refrescarAvisos()
task.spawn(function()
	local t = 0
	while gui.Parent do
		t += task.wait(0.05)
		local k = 1 + math.max(0, math.sin(t * 4)) * 0.12
		for _, b in pairs(botones) do
			if b.punto.Visible then
				local ps = b.punto:FindFirstChildOfClass("UIScale")
				if ps and ps.Scale > 0.95 then
					ps.Scale = k
				end
			end
		end
	end
end)

-- Cerrar con clic fuera o con Escape/B
UserInputService.InputBegan:Connect(function(input, gp)
	if not abierta then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
		cerrarFly()
		return
	end
	if gp then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		cerrarFly()
	end
end)
-- Atajos de teclado 1-5 abren cada categoría (no se pisan con el chat: gp = true mientras escribes)
local TECLAS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
UserInputService.InputBegan:Connect(function(input, gp)
	if gp or UserInputService:GetFocusedTextBox() then
		return
	end
	for i, k in ipairs(TECLAS) do
		if input.KeyCode == k and input:IsModifierKeyDown(Enum.ModifierKey.Shift) then
			abrirCat(CATS[i])
		end
	end
end)

-- =====================================================================
-- PANEL ESTADÍSTICAS (solo lectura)
-- =====================================================================
do
	local Config = require(ReplicatedStorage:WaitForChild("Config"))
	local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
	local A = Formulas.Abbrev
	local okHV, HUDVivo = pcall(require, script.Parent:WaitForChild("HUDVivo", 10))
	if not okHV then
		HUDVivo = nil
	end
	local Remotes = ReplicatedStorage:WaitForChild("Remotes")
	local state

	local win = escalado(make("Frame", { Name = "Estadisticas", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(520, 470), BackgroundColor3 = PANEL, Visible = false }, gui))
	corner(win, 20)
	stroke(win, TINTA, 5)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(50, 50, 60), PANEL) }, win)
	local winEsc = escalas[#escalas]
	local cab = make("Frame", { Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = rgb(90, 180, 255) }, win)
	corner(cab, 18)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(120, 200, 255), rgb(60, 120, 230)) }, cab)
	icono("cat_stats", { Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(10, 4) }, cab)
	local tt = texto({ Text = "ESTADÍSTICAS", Size = UDim2.new(1, -300, 0, 34), Position = UDim2.fromOffset(62, 10),
		TextXAlignment = Enum.TextXAlignment.Left }, cab)
	stroke(tt, TINTA, 3).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local x = make("TextButton", { Text = "X", Font = TITULO, TextScaled = true, TextColor3 = TEXTO, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 9), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = rgb(235, 70, 80) }, cab)
	corner(x, 10)
	stroke(x, TINTA, 2.5)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, x)

	-- nivel de jugador (Progresion: Level, XP y XPNext del snapshot)
	local chipNivel = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -56, 0, 8), Size = UDim2.fromOffset(180, 38),
		BackgroundColor3 = rgb(30, 60, 120) }, cab)
	corner(chipNivel, 12)
	stroke(chipNivel, TINTA, 2.5)
	local vNivel = texto({ Text = "Nivel -", Size = UDim2.new(1, -12, 0, 18), Position = UDim2.fromOffset(6, 2) }, chipNivel)
	stroke(vNivel, TINTA, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local xpFondo = make("Frame", { Size = UDim2.new(1, -16, 0, 10), Position = UDim2.fromOffset(8, 23), BackgroundColor3 = rgb(15, 20, 35) }, chipNivel)
	corner(xpFondo, 5)
	local xpBarra = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = rgb(110, 230, 140) }, xpFondo)
	corner(xpBarra, 5)

	local cuerpo = make("Frame", { Position = UDim2.fromOffset(14, 66), Size = UDim2.new(1, -28, 1, -78), BackgroundTransparency = 1 }, win)

	-- fila de 4 tarjetas grandes
	local function tarjeta(ic, titulo, col, pos)
		local f = make("Frame", { Size = UDim2.new(0.25, -6, 0, 84), Position = UDim2.new(pos * 0.25, pos * 2, 0, 0), BackgroundColor3 = PANEL2 }, cuerpo)
		corner(f, 14)
		stroke(f, col, 2.5)
		icono(ic, { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(6, 4) }, f)
		texto({ Text = titulo, Font = CUERPO, TextColor3 = GRIS, Size = UDim2.new(1, -50, 0, 14), Position = UDim2.fromOffset(46, 14),
			TextXAlignment = Enum.TextXAlignment.Left }, f)
		local v = texto({ Text = "-", TextColor3 = col:Lerp(TEXTO, 0.35), Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 46) }, f)
		stroke(v, TINTA, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		return v
	end
	local vDinero = tarjeta("tienda", "Dinero", rgb(255, 200, 70), 0)
	local vRecord = tarjeta("trofeo", "Récord", rgb(255, 170, 60), 1)
	local vRebirth = tarjeta("rebirth", "Rebirths", rgb(180, 120, 255), 2)
	local vMascotas = tarjeta("mascotas", "Mascotas", rgb(255, 120, 170), 3)

	-- entrenamiento: 3 barras con valor y efecto
	local filasStat = {}
	local COL = { Fuerza = rgb(255, 120, 70), Agilidad = rgb(255, 214, 60), Dureza = rgb(110, 170, 255) }
	local EFE = { Fuerza = "Distancia", Agilidad = "Velocidad", Dureza = "Golpes" }
	for i, st in ipairs({ "Fuerza", "Agilidad", "Dureza" }) do
		local f = make("Frame", { Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 96 + (i - 1) * 52), BackgroundColor3 = PANEL2 }, cuerpo)
		corner(f, 12)
		stroke(f, COL[st], 2)
		texto({ Text = st:upper(), TextColor3 = COL[st], Size = UDim2.fromOffset(110, 22), Position = UDim2.fromOffset(12, 4),
			TextXAlignment = Enum.TextXAlignment.Left }, f)
		local val = texto({ Text = "0", Size = UDim2.fromOffset(110, 18), Position = UDim2.fromOffset(12, 25), TextXAlignment = Enum.TextXAlignment.Left }, f)
		texto({ Text = EFE[st], Font = CUERPO, TextColor3 = GRIS, Size = UDim2.fromOffset(110, 13), Position = UDim2.fromOffset(130, 6),
			TextXAlignment = Enum.TextXAlignment.Left }, f)
		local efe = texto({ Text = "-", Size = UDim2.fromOffset(110, 20), Position = UDim2.fromOffset(130, 21), TextXAlignment = Enum.TextXAlignment.Left }, f)
		texto({ Text = "Máquinas", Font = CUERPO, TextColor3 = GRIS, Size = UDim2.fromOffset(200, 13), Position = UDim2.new(1, -212, 0, 6),
			TextXAlignment = Enum.TextXAlignment.Right }, f)
		local rango = texto({ Text = "-", Size = UDim2.fromOffset(200, 20), Position = UDim2.new(1, -212, 0, 21), TextXAlignment = Enum.TextXAlignment.Right }, f)
		filasStat[st] = { val = val, efe = efe, rango = rango }
	end

	-- progreso hasta el siguiente Rebirth (la misma cuenta que el punto rojo de Rebirth: Fuerza + Agilidad + Dureza)
	local pr = make("Frame", { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 256), BackgroundColor3 = PANEL2 }, cuerpo)
	corner(pr, 12)
	stroke(pr, rgb(180, 120, 255), 2)
	texto({ Text = "Entrenamiento para el próximo Rebirth", Font = CUERPO, TextColor3 = GRIS, Size = UDim2.new(1, -24, 0, 14),
		Position = UDim2.fromOffset(12, 6), TextXAlignment = Enum.TextXAlignment.Left }, pr)
	local barraFondo = make("Frame", { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 26), BackgroundColor3 = rgb(20, 20, 26) }, pr)
	corner(barraFondo, 11)
	stroke(barraFondo, TINTA, 2)
	local barra = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = rgb(180, 120, 255) }, barraFondo)
	corner(barra, 11)
	make("UIGradient", { Color = ColorSequence.new(rgb(140, 90, 255), rgb(230, 150, 255)) }, barra)
	local barraTxt = texto({ Text = "", Size = UDim2.new(1, 0, 1, -4), Position = UDim2.fromOffset(0, 2), ZIndex = 3 }, barraFondo)
	stroke(barraTxt, TINTA, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual

	-- datos sueltos
	local otros = make("Frame", { Size = UDim2.new(1, 0, 0, 62), Position = UDim2.fromOffset(0, 322), BackgroundTransparency = 1 }, cuerpo)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 28), CellPadding = UDim2.fromOffset(8, 6), SortOrder = Enum.SortOrder.LayoutOrder }, otros)
	local function dato(ic, orden)
		local f = make("Frame", { BackgroundColor3 = PANEL2, LayoutOrder = orden }, otros)
		corner(f, 10)
		icono(ic, { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(2, 1) }, f)
		return texto({ Text = "-", Font = CUERPO, Size = UDim2.new(1, -36, 0, 16), Position = UDim2.fromOffset(32, 6),
			TextXAlignment = Enum.TextXAlignment.Left }, f)
	end
	local dBioma = dato("biomas", 1)
	local dNivel = dato("mascotas", 2)
	local dGranja = dato("granja", 3)
	local dSuerte = dato("regalo", 4)
	local dRotura = dato("ajustes", 5)
	local dEntreno = dato("cat_mejoras", 6)

	local function num(label, v, fmt)
		if HUDVivo then
			HUDVivo.Numero(label, v or 0, fmt)
		else
			label.Text = fmt(v or 0)
		end
	end
	local function render()
		if not (state and win.Visible) then
			return
		end
		num(vDinero, state.Coins, function(v)
			return "$" .. A(v)
		end)
		vRecord.Text = A(state.BestHeight or 0) .. " m"
		vRebirth.Text = tostring(state.Rebirths or 0)
		vMascotas.Text = string.format("%d/%d", #(state.Pets or {}), Config.MaxInventory)
		for st, f in pairs(filasStat) do
			num(f.val, state[st], A)
			local r = Config.Maquinas.Rangos[math.clamp((state.Maquinas and state.Maquinas[st]) or 1, 1, #Config.Maquinas.Rangos)]
			f.rango.Text = r and r.nombre or "-"
			if r then
				f.rango.TextColor3 = r.color:Lerp(TEXTO, 0.3)
			end
		end
		filasStat.Fuerza.efe.Text = "Más lejos" -- ALPHA 1.3: sin metros
		filasStat.Agilidad.efe.Text = string.format("x%.2f", state.RideSpeed or Formulas.RideSpeed(state.Agilidad or 0))
		filasStat.Dureza.efe.Text = tostring(state.MaxHits or Formulas.MaxHits(state.Dureza or 0))
		local suma = (state.Fuerza or 0) + (state.Agilidad or 0) + (state.Dureza or 0)
		local coste = state.RebirthCost or 1
		local p = math.clamp(suma / math.max(1, coste), 0, 1)
		tween(barra, 0.4, { Size = UDim2.fromScale(math.max(p, 0.04), 1) })
		barraTxt.Text = p >= 1 and "¡Listo para Rebirth!" or string.format("%s / %s  (%d%%)", A(suma), A(coste), math.floor(p * 100))
		local b = Formulas.GetBiome(game:GetService("Players").LocalPlayer:GetAttribute("BiomaVisual") or state.Biome)
		dBioma.Text = "Bioma: " .. ((b and b.nombre) or tostring(state.Biome or "-"))
		local nivel = 0
		local eq = {}
		for _, id in ipairs(state.Equipped or {}) do
			eq[id] = true
		end
		for _, pet in ipairs(state.Pets or {}) do
			if eq[pet.id] then
				nivel = math.max(nivel, Formulas.Level(pet))
			end
		end
		dNivel.Text = nivel > 0 and ("Nivel mascota: " .. nivel) or "Sin mascota equipada"
		dGranja.Text = string.format("Granja: %d/%d", #(state.FarmPets or {}), state.FarmCapacity or (Config.PetFarm and Config.PetFarm.BaseCapacity) or 0)
		dSuerte.Text = string.format("Suerte: x%.2f", state.Luck or 1)
		dRotura.Text = string.format("Rotura: x%.2f", state.BreakFactor or 1)
		dEntreno.Text = string.format("Entreno: x%.2f", state.TrainMult or 1)
		if state.Level then
			vNivel.Text = "Nivel " .. state.Level
			local px = (state.XPNext and state.XPNext > 0) and math.clamp((state.XP or 0) / state.XPNext, 0, 1) or 1
			tween(xpBarra, 0.4, { Size = UDim2.fromScale(math.max(px, 0.03), 1) })
		else
			chipNivel.Visible = false
		end
	end

	local function abrir()
		if win.Visible then
			win.Visible = false
			return
		end
		win.Visible = true
		local sc = winEsc.Scale
		winEsc.Scale = sc * 0.85
		tween(winEsc, 0.22, { Scale = sc }, Enum.EasingStyle.Back)
		render()
	end
	x.Activated:Connect(function()
		win.Visible = false
	end)
	Menu.Registrar("Estadisticas", abrir)

	Remotes:WaitForChild("DataUpdated").OnClientEvent:Connect(function(snap)
		if snap and snap.Pets == nil and state then
			snap.Pets = state.Pets
		end
		state = snap
		render()
	end)
	task.spawn(function()
		local ok, s = pcall(function()
			return Remotes:WaitForChild("GetData"):InvokeServer()
		end)
		if ok and s and not state then
			state = s
			render()
		end
	end)
end

local PrioridadUI = require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI"))
PrioridadUI.Vigilar("MenuSLOP", flyout)
PrioridadUI.Vigilar("Estadisticas", gui:FindFirstChild("Estadisticas", true))
actualizarEscala()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(actualizarEscala)
