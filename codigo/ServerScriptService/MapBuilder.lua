-- ModuleScript: ServerScriptService/MapBuilder
-- Construye por código toda la granja, dividida en 4 zonas (ver el dibujo en Config.Map):
--   🏠 LOBBY (centro arriba)        spawn, plaza, caminos con luces y piedras de viaje a cada zona
--   🏪 MERCADO (arriba izquierda)   puestos de tienda, rebirth, gamepasses y biomas + ranking global
--   🏋️ ENTRENAMIENTO (derecha)      💪 gimnasio (izquierda) · 🛡️ cascada (fondo, centro) · ⚡ agilidad (derecha)
--   🐾 GRANJAS (abajo)              una parcela por jugador, donde viven sus mascotas
-- Todo son Parts básicas para poder probar ya; cuando tengas modelos bonitos, sustitúyelos
-- manteniendo los nombres y atributos que se explican abajo.
--
-- Aparatos de entrenamiento (workspace.Map.Equipment): Model con
--   Atributos: Stat ("Fuerza"/"Agilidad"/"Dureza"), Label (texto), Anim ("run"/"climb"/"sit"/"idle"),
--              Rep (efecto de cada repetición: "bob", "barbell", "tire", "step", "breathe", "splash", "stick", "wobble")
--   Una Part "Spot" invisible: dónde se coloca tu personaje (posición y orientación) y donde está el ProximityPrompt.
-- Puestos del Mercado (y el cartel de aforo de cada parcela): su ProximityPrompt lleva el atributo OpenWindow
--   ("Tienda", "Rebirth", "Auto", "Biomas", "Mascotas") y el cliente abre esa ventana al usarlo.
-- Piedras de viaje (workspace.Map.Teleports): Model con atributo Teleport ("Mercado", "Entrenamiento",
--   "Lobby" o "Granja") y un ProximityPrompt. El servidor te lleva al destino.
-- Parcelas (workspace.Map.Granjas.ParcelaN): atributo Plot = N, y las piezas "Entrada" (dónde apareces),
--   "ZonaMascotas" (por dónde pasean), "CartelDueño" y "CartelAforo" (carteles que actualiza PetFarms).

-- AMBIENTE (v0.5): el suelo es terreno con hierba animada, hay luz de día y de noche y muchas cosas se mueven.
-- Las animaciones las hace el cliente (StarterPlayerScripts/AmbientFX) leyendo etiquetas de CollectionService:
--   "Anim"          Model con atributos: Girar (rad/s) + Eje (CFrame: gira alrededor de su LookVector),
--                   Flotar (studs de subida y bajada), Balanceo (grados) + Pivote (CFrame: oscila en su eje Z) + VelBalanceo
--   "LuzNoche"      Light que se enciende de noche (atributo Brillo = brillo máximo)
--   "BombillaNoche" Part que es Neon de noche y cristal apagado de día
--   "Parpadeo"      Light que tiembla como una llama
--   "Pulso"         Part de neón que late (transparencia)
--   "LuzCamino"     luces de los caminos: se encienden en ola hacia el destino (atributos Orden y Total)
--   "Luciernagas"   ParticleEmitter que solo emite de noche (atributo Rate)
--   "NPC"           Model de persona: gira la cabeza hacia ti, respira y saluda (atributo Saluda)
--   "Mariposas"     Part invisible: el cliente crea mariposas alrededor de día (atributos Radio y Cantidad)
-- El terreno (hierba, caminos, estanque y colinas) lo pone ServerScriptService/AmbienteMapa al final de Build().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Ambiente = require(script.Parent:WaitForChild("AmbienteMapa"))

local MapBuilder = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- ---------- Ambiente: etiquetas, pavimento y luces ----------
local PAVED = {}     -- suelos bajo los que el terreno pierde la hierba
local PONDS = {}     -- estanques hundidos de agua de verdad
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local WARM = Color3.fromRGB(255, 184, 110) -- tungsteno ~2700 K: farolas, farolillos, linternas

local function tag(inst, name)
	CollectionService:AddTag(inst, name)
	return inst
end

-- Model animado por el cliente (ver arriba)
local function anim(model, attrs)
	for k, v in pairs(attrs) do
		model:SetAttribute(k, v)
	end
	return tag(model, "Anim")
end

local function pave(cf, sizeXZ, mat)
	table.insert(PAVED, { cf = cf, size = sizeXZ, mat = mat or Enum.Material.Ground })
end
local function paveRound(pos, radius, mat)
	table.insert(PAVED, { cf = CFrame.new(pos), radius = radius, mat = mat or Enum.Material.Ground })
end

-- Luz que se enciende al anochecer (y opcionalmente tiembla como una llama)
local function nightLight(className, parent, props, flicker)
	local l = Instance.new(className)
	for k, v in pairs(props) do
		l[k] = v
	end
	l:SetAttribute("Brillo", l.Brightness)
	l.Parent = parent
	tag(l, "LuzNoche")
	if flicker then
		tag(l, "Parpadeo")
	end
	return l
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Parent = parent
	return e
end

local function attachment(parent, pos)
	local a = Instance.new("Attachment")
	a.Position = pos or Vector3.zero
	a.Parent = parent
	return a
end

-- Luciérnagas: puntitos cálidos que flotan de noche alrededor de un punto
local function fireflies(parent, pos, size, rate)
	local box = Instance.new("Part")
	box.Name = "Luciernagas"
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.Transparency = 1
	box.Size = size
	box.CFrame = CFrame.new(pos)
	box.Parent = parent
	local e = emitter(box, {
		Texture = TEX_SPARK, Color = ColorSequence.new(rgb(255, 240, 120), rgb(170, 255, 120)), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.1), Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.3, 1.2),
		SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-30, 30), Rate = 0,
		Acceleration = Vector3.new(0, 0.15, 0), Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, LightInfluence = 0,
	})
	e:SetAttribute("Rate", rate or 6)
	tag(e, "Luciernagas")
	return box
end

-- Punto alrededor del cual el cliente pone mariposas de día
local function butterflies(parent, pos, radius, count)
	local p = Instance.new("Part")
	p.Name = "Mariposas"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	p:SetAttribute("Radio", radius)
	p:SetAttribute("Cantidad", count)
	p.Parent = parent
	tag(p, "Mariposas")
end

local VERTICAL = CFrame.Angles(0, 0, math.rad(90)) -- los cilindros van en el eje X; esto los pone de pie
local WOOD = rgb(140, 95, 55)
local DARK_WOOD = rgb(110, 75, 40)
local DIRT = rgb(170, 135, 90)
local HEDGE = rgb(70, 140, 60)
local HAY = rgb(225, 190, 90)

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- Cuña (triángulo rectángulo): para sectores de la ruleta, banderines y la flecha
local function wedge(parent, props)
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- Herramientas para construir dentro de un "marco" (CFrame): así una zona entera se gira o se mueve
-- cambiando solo su marco. Dentro de cada zona, -Z es "al fondo" y +Z es "hacia la entrada".
local function tools(F)
	local t = {}
	-- Caja apoyada en el suelo: pos = centro de la base (en coordenadas del marco)
	function t.block(parent, name, size, pos, color, material, extra)
		local props = { Name = name, Size = size, CFrame = F * CFrame.new(pos + Vector3.new(0, size.Y / 2, 0)),
			Color = color, Material = material or Enum.Material.SmoothPlastic }
		for k, v in pairs(extra or {}) do
			props[k] = v
		end
		return part(parent, props)
	end
	function t.cyl(parent, name, height, diameter, basePos, color, material)
		return part(parent, { Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
			CFrame = F * CFrame.new(basePos + Vector3.new(0, height / 2, 0)) * VERTICAL, Color = color,
			Material = material or Enum.Material.SmoothPlastic })
	end
	-- Part con el CFrame en coordenadas del marco
	function t.part(parent, props)
		props.CFrame = F * props.CFrame
		return part(parent, props)
	end
	function t.cf(cf)
		return F * cf
	end
	function t.at(x, y, z)
		return F * CFrame.new(x, y, z)
	end
	function t.lookAt(a, b)
		return F * CFrame.lookAt(a, b)
	end
	function t.p(v)
		return F:PointToWorldSpace(v)
	end
	return t
end

local W = tools(CFrame.new()) -- coordenadas del mundo

-- Cartel. texts: un texto (en las dos caras) o una tabla { [Enum.NormalId.X] = "texto", ... } para textos distintos por cara.
local function sign(parent, texts, cframe, size, bg, textColor)
	local board = part(parent, { Name = "Cartel", Size = size, CFrame = cframe, Color = bg or rgb(120, 80, 45),
		Material = Enum.Material.WoodPlanks })
	if typeof(texts) == "string" then
		texts = { [Enum.NormalId.Front] = texts, [Enum.NormalId.Back] = texts }
	end
	for face, text in pairs(texts) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 40
		sg.LightInfluence = 0.35 -- legible de noche sin parecer una pantalla de día
		sg.Parent = board
		local l = Instance.new("TextLabel")
		l.Name = "Texto"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Text = text
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = textColor or Color3.new(1, 1, 1)
		l.TextStrokeTransparency = 0
		l.Parent = sg
	end
	return board
end

-- Texto flotante (siempre mira a la cámara)
local function floatingLabel(adornee, text, color, height, width)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Etiqueta"
	bb.Size = UDim2.fromScale(width or 10, 2.2)
	bb.StudsOffset = Vector3.new(0, height or 4, 0)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.Parent = adornee
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	l.Parent = bb
	return bb
end

-- Arco de entrada (dos postes + cartel). cf: centro del arco en el suelo; los postes van en su eje X.
local function arch(parent, text, cf, color, width)
	local half = (width or 16) / 2
	for _, x in ipairs({ -half, half }) do
		W.block(parent, "Poste", Vector3.new(1.4, 13, 1.4), (cf * CFrame.new(x, 0, 0)).Position, DARK_WOOD, Enum.Material.Wood)
	end
	return sign(parent, text, cf * CFrame.new(0, 12.5, 0), Vector3.new(half * 2 + 2, 3.6, 0.6), color, Color3.new(1, 1, 1))
end

-- Seto (separador bajo entre zonas) a lo largo de X (con z fijo) o de Z (con x fijo), dejando huecos { {a, b}, ... }.
local function hedgeLine(parent, axis, fixed, from, to, gaps)
	local segments = { { from, to } }
	for _, g in ipairs(gaps or {}) do
		local nextSegs = {}
		for _, s in ipairs(segments) do
			if g[2] <= s[1] or g[1] >= s[2] then
				table.insert(nextSegs, s)
			else
				if g[1] > s[1] then
					table.insert(nextSegs, { s[1], g[1] })
				end
				if g[2] < s[2] then
					table.insert(nextSegs, { g[2], s[2] })
				end
			end
		end
		segments = nextSegs
	end
	for _, s in ipairs(segments) do
		local len, mid = s[2] - s[1], (s[1] + s[2]) / 2
		if len > 0.5 then
			if axis == "X" then
				W.block(parent, "Seto", Vector3.new(len, 3.2, 2.4), Vector3.new(mid, 0, fixed), HEDGE, Enum.Material.LeafyGrass)
			else
				W.block(parent, "Seto", Vector3.new(2.4, 3.2, len), Vector3.new(fixed, 0, mid), HEDGE, Enum.Material.LeafyGrass)
			end
		end
	end
end

-- Valla de madera rectangular con una puerta en el lado norte (-Z).
local function fenceRect(parent, c, sx, sz, gateWidth)
	local hx, hz = sx / 2, sz / 2
	local gate = (gateWidth or 0) / 2
	local function post(x, z)
		W.block(parent, "Valla", Vector3.new(0.8, 4, 0.8), Vector3.new(x, 0, z), WOOD, Enum.Material.Wood)
	end
	local function rail(a, b)
		local mid, d = (a + b) / 2, b - a
		for _, y in ipairs({ 1.6, 3.2 }) do
			part(parent, { Name = "Tabla", Size = Vector3.new(math.max(math.abs(d.X), 0.35), 0.4, math.max(math.abs(d.Z), 0.35)),
				CFrame = CFrame.new(mid.X, y, mid.Z), Color = WOOD, Material = Enum.Material.Wood })
		end
	end
	rail(Vector3.new(c.X - hx, 0, c.Z - hz), Vector3.new(c.X - gate, 0, c.Z - hz))
	rail(Vector3.new(c.X + gate, 0, c.Z - hz), Vector3.new(c.X + hx, 0, c.Z - hz))
	rail(Vector3.new(c.X - hx, 0, c.Z + hz), Vector3.new(c.X + hx, 0, c.Z + hz))
	rail(Vector3.new(c.X - hx, 0, c.Z - hz), Vector3.new(c.X - hx, 0, c.Z + hz))
	rail(Vector3.new(c.X + hx, 0, c.Z - hz), Vector3.new(c.X + hx, 0, c.Z + hz))
	for x = -hx, hx, 6 do
		if math.abs(x) >= gate then
			post(c.X + x, c.Z - hz)
		end
		post(c.X + x, c.Z + hz)
	end
	for z = -hz, hz, 6 do
		post(c.X - hx, c.Z + z)
		post(c.X + hx, c.Z + z)
	end
	post(c.X - gate, c.Z - hz)
	post(c.X + gate, c.Z - hz)
end

-- Árbol con balanceo al viento. kind: nil (al azar entre frondoso y pino) o "sakura" (rosa, con pétalos cayendo)
local WIND_AXIS -- eje de balanceo: horizontal y perpendicular al viento
local function windPivot(base)
	if not WIND_AXIS then
		local w = Config.Ambiente.Viento
		local flat = Vector3.new(w.X, 0, w.Z)
		WIND_AXIS = flat.Magnitude > 0.01 and flat.Unit:Cross(Vector3.yAxis) or Vector3.xAxis
	end
	return CFrame.lookAt(base, base + WIND_AXIS)
end

local function tree(parent, pos, rng, i, kind)
	local m = Instance.new("Model")
	m.Name = "Arbol" .. i
	m.Parent = parent
	local h = rng:NextNumber(7, 11)
	local bark = rgb(96, 66, 42):Lerp(rgb(120, 86, 56), rng:NextNumber())
	kind = kind or ((rng:NextNumber() < 0.3) and "pino" or "frondoso")
	local function canopy(name, shape, size, cf, color)
		return part(m, { Name = name, Shape = shape, Size = size, CFrame = cf, Color = color,
			Material = Enum.Material.Grass, CanCollide = false })
	end
	if kind == "pino" then
		h = h * 0.7
		part(m, { Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h + 4, 1.4, 1.4),
			CFrame = CFrame.new(pos + Vector3.new(0, (h + 4) / 2, 0)) * VERTICAL, Color = bark, Material = Enum.Material.Wood })
		local green = rgb(46, 104, 66):Lerp(rgb(70, 130, 80), rng:NextNumber())
		for k = 0, 3 do
			local d = 10 - k * 2.4
			canopy("Copa", Enum.PartType.Cylinder, Vector3.new(3.2, d, d),
				CFrame.new(pos + Vector3.new(0, h + k * 2.6, 0)) * VERTICAL, green:Lerp(rgb(110, 160, 90), k * 0.08))
		end
		-- apartado 21: antes iba a h + 11 y quedaba flotando 0,4 por encima del último piso (que acaba en h + 9,4)
		canopy("Copa", Enum.PartType.Ball, Vector3.one * 2.4, CFrame.new(pos + Vector3.new(0, h + 10.2, 0)), green)
	else
		-- Tronco en dos tramos (más ancho abajo) y copa de 4 bolas de tonos distintos: lee como volumen, no como bola
		part(m, { Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h * 0.55, 2.2, 2.2),
			CFrame = CFrame.new(pos + Vector3.new(0, h * 0.275, 0)) * VERTICAL, Color = bark, Material = Enum.Material.Wood })
		part(m, { Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h * 0.6, 1.6, 1.6),
			CFrame = CFrame.new(pos + Vector3.new(0, h * 0.75, 0)) * VERTICAL, Color = bark, Material = Enum.Material.Wood })
		local leafA, leafB = rgb(70, 140, 60), rgb(120, 180, 80)
		if kind == "sakura" then
			leafA, leafB = rgb(240, 150, 190), rgb(255, 205, 225)
		end
		local top = pos + Vector3.new(0, h + 2, 0)
		local main = rng:NextNumber(8.5, 11)
		canopy("Copa", Enum.PartType.Ball, Vector3.one * main, CFrame.new(top), leafA:Lerp(leafB, 0.35))
		for k = 1, 3 do
			local a = k * 2.1 + rng:NextNumber(-0.4, 0.4)
			local off = Vector3.new(math.cos(a) * main * 0.38, rng:NextNumber(-1.5, 1.8), math.sin(a) * main * 0.38)
			canopy("Copa", Enum.PartType.Ball, Vector3.one * main * rng:NextNumber(0.55, 0.72), CFrame.new(top + off),
				leafA:Lerp(leafB, rng:NextNumber()))
		end
		if kind == "sakura" then
			local att = attachment(m:FindFirstChild("Copa"), Vector3.zero)
			emitter(att, { Texture = TEX_SPARK, Color = ColorSequence.new(rgb(255, 190, 215)), LightEmission = 0.2,
				Size = NumberSequence.new(0.25), Lifetime = NumberRange.new(5, 8), Rate = 4, Speed = NumberRange.new(0.5, 1.5),
				SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -1.2, 0), RotSpeed = NumberRange.new(-90, 90),
				Rotation = NumberRange.new(0, 360), Drag = 1, WindAffectsDrag = true,
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1),
					NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1) }) })
		end
	end
	anim(m, { Balanceo = rng:NextNumber(0.9, 1.8), VelBalanceo = rng:NextNumber(0.7, 1.2), Pivote = windPivot(pos) })
	return m
end

-- Farola de granja: poste, brazo y farol colgado con una llama cálida. Se enciende al anochecer.
local function lamp(parent, pos, color, shadows)
	color = color or WARM
	local m = Instance.new("Model")
	m.Name = "Farola"
	m.Parent = parent
	local iron = rgb(48, 46, 52)
	W.block(m, "Base", Vector3.new(1.4, 0.8, 1.4), pos, iron, Enum.Material.Metal)
	W.cyl(m, "Poste", 9, 0.55, pos + Vector3.new(0, 0.8, 0), iron, Enum.Material.Metal)
	W.block(m, "Brazo", Vector3.new(2.4, 0.3, 0.3), pos + Vector3.new(1, 9.3, 0), iron, Enum.Material.Metal)
	W.block(m, "Tapa", Vector3.new(1.6, 0.4, 1.6), pos + Vector3.new(2, 8.3, 0), iron, Enum.Material.Metal)
	part(m, { Name = "Cristal", Size = Vector3.new(1.3, 1.6, 1.3), CFrame = CFrame.new(pos + Vector3.new(2, 7.5, 0)),
		Color = rgb(255, 240, 210), Material = Enum.Material.Glass, Transparency = 0.55, CanCollide = false })
	-- Se llama "Farol" y no "Bombilla": ese nombre lo controla el script Ambiente
	local bulb = part(m, { Name = "Farol", Size = Vector3.new(0.6, 0.9, 0.6), CFrame = CFrame.new(pos + Vector3.new(2, 7.5, 0)),
		Color = color, Material = Enum.Material.Neon, CanCollide = false })
	tag(bulb, "BombillaNoche")
	nightLight("PointLight", bulb, { Color = color, Range = 22, Brightness = 1.6, Shadows = shadows == true })
	return m
end

-- Camino de tierra de a hasta b + puntos de luz del color de su destino ("sigue las luces").
-- Las luces se encienden en ola hacia el destino (lo anima el cliente).
-- F1 v2: paved = true → losa de piedra clara con bordillos blancos; skipCurb(pos) quita tramos de bordillo (cruces y plaza)
local function trail(parent, name, a, b, width, lightColor, paved, skipCurb)
	local d = b - a
	local len = d.Magnitude
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid + Vector3.new(0, 0.125, 0), b + Vector3.new(0, 0.125, 0))
	part(parent, { Name = name, Size = Vector3.new(width, 0.25, len), CFrame = cf, Color = paved and rgb(204, 198, 188) or DIRT,
		Material = paved and Enum.Material.Slate or Enum.Material.Ground })
	pave(cf, Vector3.new(width + 2, 0, len + 2), Enum.Material.Ground)
	if paved then
		local pieces = math.max(1, math.floor(len / 6))
		local pl = len / pieces
		for i = 1, pieces do
			for _, sx in ipairs({ -1, 1 }) do
				local pcf = cf * CFrame.new(sx * (width / 2 + 0.4), 0.15, -len / 2 + pl * (i - 0.5))
				if not (skipCurb and skipCurb(pcf.Position)) then
					part(parent, { Name = "Bordillo", Size = Vector3.new(0.8, 0.55, pl), CFrame = pcf, Color = rgb(238, 234, 228),
						Material = Enum.Material.SmoothPlastic })
				end
			end
		end
	end
	if lightColor then
		local n = math.floor(len / 6)
		for i = 1, n - 1 do
			local p = a + d * (i / n)
			local l = part(parent, { Name = "Luz" .. name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1.2, 1.2),
				CFrame = CFrame.new(p + Vector3.new(0, 0.3, 0)) * VERTICAL, Color = lightColor, Material = Enum.Material.Neon,
				CanCollide = false })
			l:SetAttribute("Orden", i)
			l:SetAttribute("Total", n - 1)
			tag(l, "LuzCamino")
		end
	end
end

-- Persona hecha de bloques (el Maestro, los tenderos). Mira hacia -Z de su marco.
-- Va en su propio Model con la etiqueta "NPC": el cliente le gira la cabeza hacia ti, la hace respirar
-- y, si greets = true, te saluda con el brazo derecho al acercarte.
local function person(t, parent, base, robe, skin, hair, withBeard, greets)
	local m = Instance.new("Model")
	m.Name = "Persona"
	m.Parent = parent
	t.block(m, "Pierna", Vector3.new(0.9, 2.4, 0.9), base + Vector3.new(-0.5, 0, 0), robe:Lerp(rgb(30, 30, 40), 0.35), Enum.Material.Fabric)
	t.block(m, "Pierna", Vector3.new(0.9, 2.4, 0.9), base + Vector3.new(0.5, 0, 0), robe:Lerp(rgb(30, 30, 40), 0.35), Enum.Material.Fabric)
	t.block(m, "Zapato", Vector3.new(1, 0.4, 1.3), base + Vector3.new(-0.5, 0, -0.15), rgb(50, 38, 30))
	t.block(m, "Zapato", Vector3.new(1, 0.4, 1.3), base + Vector3.new(0.5, 0, -0.15), rgb(50, 38, 30))
	t.block(m, "Tunica", Vector3.new(2.4, 2.8, 1.4), base + Vector3.new(0, 2.4, 0), robe, Enum.Material.Fabric)
	t.block(m, "Cinturon", Vector3.new(2.5, 0.4, 1.5), base + Vector3.new(0, 2.6, 0), rgb(200, 170, 80), Enum.Material.Metal)
	if not withBeard then
		t.block(m, "Delantal", Vector3.new(1.8, 1.9, 0.15), base + Vector3.new(0, 2.5, -0.75), rgb(245, 240, 225), Enum.Material.Fabric)
	end
	t.block(m, "Cuello", Vector3.new(0.7, 0.2, 0.7), base + Vector3.new(0, 5.1, 0), skin)
	t.block(m, "Cabeza", Vector3.new(1.4, 1.4, 1.4), base + Vector3.new(0, 5.2, 0), skin)
	for _, x in ipairs({ -0.32, 0.32 }) do
		t.block(m, "Ojo", Vector3.new(0.2, 0.26, 0.06), base + Vector3.new(x, 5.85, -0.72), rgb(30, 25, 30))
	end
	t.block(m, "Nariz", Vector3.new(0.24, 0.3, 0.2), base + Vector3.new(0, 5.6, -0.78), skin:Lerp(rgb(200, 120, 100), 0.25))
	if withBeard then
		t.block(m, "Barba", Vector3.new(1.2, 1.3, 0.4), base + Vector3.new(0, 4.4, -0.75), rgb(240, 240, 240))
		t.block(m, "Ceja", Vector3.new(1.1, 0.16, 0.08), base + Vector3.new(0, 6.15, -0.72), rgb(240, 240, 240))
	end
	t.block(m, "Pelo", Vector3.new(1.5, 0.35, 1.5), base + Vector3.new(0, 6.6, 0), hair)
	t.block(m, "BrazoIzq", Vector3.new(0.7, 2.4, 0.7), base + Vector3.new(-1.55, 2.6, 0), robe, Enum.Material.Fabric)
	t.block(m, "BrazoDer", Vector3.new(0.7, 2.4, 0.7), base + Vector3.new(1.55, 2.6, 0), robe, Enum.Material.Fabric)
	t.block(m, "ManoIzq", Vector3.new(0.6, 0.5, 0.6), base + Vector3.new(-1.55, 2.15, 0), skin)
	t.block(m, "ManoDer", Vector3.new(0.6, 0.5, 0.6), base + Vector3.new(1.55, 2.15, 0), skin)
	m:SetAttribute("Saluda", greets == true)
	-- Marco del personaje (mira a -Z): el cliente lo usa para girar la cabeza y los brazos
	m:SetAttribute("Marco", t.at(base.X, base.Y, base.Z))
	tag(m, "NPC")
	return m
end

local function prompt(parent, action, object, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 9
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- Crea un aparato: devuelve el Model. spotCF = dónde y cómo se coloca el jugador (en el mundo).
local equipmentFolder
local function equipment(name, stat, label, anim, rep, spotCF, actionText)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Stat", stat)
	model:SetAttribute("Label", label)
	model:SetAttribute("Anim", anim)
	model:SetAttribute("Rep", rep)
	local spot = part(model, { Name = "Spot", Size = Vector3.new(2, 2, 1), CFrame = spotCF, Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false })
	prompt(spot, actionText, label .. "  (x" .. tostring(Config.Training.EquipmentMult) .. ")")
	model.Parent = equipmentFolder
	return model
end

-- Piedra de viaje: plataforma brillante + cristal flotante + ProximityPrompt.
-- destination = clave de Config.Map.Teleports o "Granja" (tu parcela).
local teleportFolder
local teleportCount = 0
local function teleportStone(destination, label, pos, color)
	teleportCount += 1
	local model = Instance.new("Model")
	model.Name = "Viaje" .. teleportCount .. "_" .. destination
	model:SetAttribute("Teleport", destination)
	W.cyl(model, "Base", 0.5, 7, pos, rgb(120, 120, 130), Enum.Material.Slate)
	local ring = W.cyl(model, "Anillo", 0.55, 5.6, pos, color, Enum.Material.Neon)
	tag(ring, "Pulso")
	-- Halo de "escudo" (el material ForceField es un shader animado de Roblox) y chispas que suben
	local halo = W.cyl(model, "Halo", 5, 5.4, pos + Vector3.new(0, 0.3, 0), color, Enum.Material.ForceField)
	halo.CanCollide = false
	halo.CanQuery = false
	halo.CastShadow = false
	emitter(ring, { Texture = TEX_SPARK, Color = ColorSequence.new(color, Color3.new(1, 1, 1)),
		LightEmission = 1, Size = NumberSequence.new(0.35, 0), Lifetime = NumberRange.new(1.2, 2),
		Speed = NumberRange.new(2, 4), Rate = 10, EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(8, 8),
		Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Transparency = NumberSequence.new(0.1, 1), LightInfluence = 0 })
	-- El cristal flota y gira (sub-Model "Flotante": el cliente lo anima)
	local float = Instance.new("Model")
	float.Name = "Flotante"
	float.Parent = model
	local crystal = part(float, { Name = "Cristal", Size = Vector3.new(1.6, 3, 1.6), Color = color, Material = Enum.Material.Neon,
		CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, math.rad(45), math.rad(45)), CanCollide = false })
	anim(float, { Girar = 0.9, Flotar = 0.45, Eje = CFrame.lookAt(pos, pos + Vector3.yAxis, Vector3.xAxis) })
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = 14
	pl.Brightness = 1.4
	pl.Parent = crystal
	paveRound(pos, 5, Enum.Material.Pavement)
	floatingLabel(crystal, label, color, 3, 12)
	prompt(crystal, "Viajar", label, 10)
	model.Parent = teleportFolder
	return model
end

-- Colores de cada zona (caminos, piedras y carteles)
local COLOR = {
	Mercado = rgb(255, 190, 50),
	Entrenamiento = rgb(255, 95, 70),
	Granjas = rgb(90, 220, 110),
	Lobby = rgb(120, 190, 255),
}
local function darker(c, k)
	return c:Lerp(rgb(0, 0, 0), k or 0.25)
end

-- =====================================================================
-- CONTORNO: valla perimetral, setos entre zonas y árboles
-- =====================================================================
local function buildOutline(map)
	local f = Instance.new("Folder")
	f.Name = "Contorno"
	f.Parent = map
	local hx, hz = Config.Map.HalfX, Config.Map.HalfZ

	-- Valla perimetral
	for x = -hx, hx, 10 do
		W.block(f, "Valla", Vector3.new(1, 4.5, 1), Vector3.new(x, 0, -hz), WOOD, Enum.Material.Wood)
		W.block(f, "Valla", Vector3.new(1, 4.5, 1), Vector3.new(x, 0, hz), WOOD, Enum.Material.Wood)
	end
	for z = -hz, hz, 10 do
		W.block(f, "Valla", Vector3.new(1, 4.5, 1), Vector3.new(-hx, 0, z), WOOD, Enum.Material.Wood)
		W.block(f, "Valla", Vector3.new(1, 4.5, 1), Vector3.new(hx, 0, z), WOOD, Enum.Material.Wood)
	end
	for _, y in ipairs({ 1.8, 3.6 }) do
		part(f, { Name = "Tabla", Size = Vector3.new(hx * 2, 0.5, 0.4), CFrame = CFrame.new(0, y, -hz), Color = WOOD, Material = Enum.Material.Wood })
		part(f, { Name = "Tabla", Size = Vector3.new(hx * 2, 0.5, 0.4), CFrame = CFrame.new(0, y, hz), Color = WOOD, Material = Enum.Material.Wood })
		part(f, { Name = "Tabla", Size = Vector3.new(0.4, 0.5, hz * 2), CFrame = CFrame.new(-hx, y, 0), Color = WOOD, Material = Enum.Material.Wood })
		part(f, { Name = "Tabla", Size = Vector3.new(0.4, 0.5, hz * 2), CFrame = CFrame.new(hx, y, 0), Color = WOOD, Material = Enum.Material.Wood })
	end

	-- Setos entre zonas (con huecos donde pasan los caminos)
	hedgeLine(f, "Z", -55, -hz, 0, { { -56, -44 } })   -- Mercado | Lobby (camino oeste, z = -50)
	hedgeLine(f, "Z", 60, -hz, hz, { { -34, -22 } })   -- Lobby y Granjas | Entrenamiento (camino este, z = -28)
	hedgeLine(f, "X", -1, -hx, -55, { { -108, -92 } }) -- Mercado | camino de las granjas
	hedgeLine(f, "X", -1, -55, 60, { { -4, 9 } })      -- Lobby | camino de las granjas (camino sur, x = 2.5)

	-- Árboles: por fuera de la valla y en algunas esquinas libres
	local rng = Random.new(42)
	local i = 200 -- (los números 51-58 son de los árboles sueltos de abajo: Remodelacion busca Arbol53 por su nombre)
	for x = -hx + 5, hx - 5, 22 do
		for _, z in ipairs({ -hz - 9, hz + 9 }) do
			i += 1
			tree(f, Vector3.new(x + rng:NextNumber(-4, 4), 0, z + rng:NextNumber(-3, 3)), rng, i)
		end
	end
	for z = -hz + 5, hz - 5, 22 do
		for _, x in ipairs({ -hx - 9, hx + 9 }) do
			i += 1
			tree(f, Vector3.new(x + rng:NextNumber(-3, 3), 0, z + rng:NextNumber(-4, 4)), rng, i)
		end
	end
	for k, p in ipairs({
		Vector3.new(-50, 0, -114), Vector3.new(-48, 0, -9), Vector3.new(52, 0, -9), Vector3.new(50, 0, -60), -- lobby
		Vector3.new(-144, 0, -114), Vector3.new(-62, 0, -114), Vector3.new(-144, 0, -8), Vector3.new(-62, 0, -8), -- mercado
	}) do
		tree(f, p, rng, 50 + k)
	end
	-- Segunda fila de bosque (más pinos) para que el borde tenga silueta y profundidad
	for x = -hx - 10, hx + 10, 17 do
		for _, z in ipairs({ -hz - 26, hz + 26 }) do
			i += 1
			tree(f, Vector3.new(x + rng:NextNumber(-5, 5), 0, z + rng:NextNumber(-5, 5)), rng, i,
				rng:NextNumber() < 0.6 and "pino" or nil)
		end
	end
	for z = -hz - 10, hz + 10, 17 do
		for _, x in ipairs({ -hx - 26, hx + 26 }) do
			i += 1
			tree(f, Vector3.new(x + rng:NextNumber(-5, 5), 0, z + rng:NextNumber(-5, 5)), rng, i,
				rng:NextNumber() < 0.6 and "pino" or nil)
		end
	end
	-- Rocas y arbustos sueltos junto a la valla (rompen la línea recta)
	for k = 1, 40 do
		local side = k % 4
		local along = rng:NextNumber(-1, 1)
		local p = side == 0 and Vector3.new(along * hx, 0, -hz - rng:NextNumber(3, 6))
			or side == 1 and Vector3.new(along * hx, 0, hz + rng:NextNumber(3, 6))
			or side == 2 and Vector3.new(-hx - rng:NextNumber(3, 6), 0, along * hz)
			or Vector3.new(hx + rng:NextNumber(3, 6), 0, along * hz)
		if k % 3 == 0 then
			part(f, { Name = "Roca", Size = Vector3.new(rng:NextNumber(2, 4), rng:NextNumber(1.2, 2.4), rng:NextNumber(2, 4)),
				CFrame = CFrame.new(p) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)),
				Color = rgb(125, 122, 128):Lerp(rgb(95, 92, 100), rng:NextNumber()), Material = Enum.Material.Slate })
		else
			part(f, { Name = "Arbusto", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(2.5, 4),
				CFrame = CFrame.new(p + Vector3.new(0, 0.6, 0)), Color = rgb(70, 130, 55):Lerp(rgb(110, 165, 70), rng:NextNumber()),
				Material = Enum.Material.Grass, CanCollide = false })
		end
	end
	-- Flores silvestres dentro de los setos (salpican color sobre la hierba)
	local wild = { rgb(255, 120, 160), rgb(255, 230, 90), rgb(180, 140, 255), rgb(255, 255, 255), rgb(255, 150, 70) }
	for k = 1, 70 do
		local x = rng:NextNumber(-hx + 3, hx - 3)
		local z = (k % 2 == 0) and rng:NextNumber(-hz + 2, -hz + 6) or rng:NextNumber(hz - 6, hz - 2)
		W.block(f, "FlorSilvestre", Vector3.new(0.6, 0.6, 0.6), Vector3.new(x, 0, z), wild[k % #wild + 1])
	end
	-- Fila de setos: pavimento no (la hierba alrededor queda bonita); luciérnagas en las esquinas del bosque
	fireflies(f, Vector3.new(-hx - 15, 4, -hz - 15), Vector3.new(30, 6, 30), 5)
	fireflies(f, Vector3.new(hx + 15, 4, hz + 15), Vector3.new(30, 6, 30), 5)
	fireflies(f, Vector3.new(-hx - 15, 4, hz + 15), Vector3.new(30, 6, 30), 5)

	-- Fase K: el mapa sigue hacia el sur hasta SurZ (segunda fila de granjas). Lo que estaba por fuera del borde sur
	-- (bosque, rocas, luciérnagas) se desplaza al nuevo borde; el seto Granjas | Entrenamiento se alarga y el rincón
	-- sureste (detrás del entrenamiento) queda como un bosquecillo.
	local hzS = Config.Map.SurZ or hz
	local ext = hzS - hz
	if ext > 0 then
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("Model") and c:GetPivot().Position.Z > hz + 1 then
				c:PivotTo(c:GetPivot() + Vector3.new(0, 0, ext))
			elseif c:IsA("BasePart") and c.Position.Z > hz + 1 then
				c.CFrame += Vector3.new(0, 0, ext)
			end
		end
		local zPaseo = 12 + (Config.PetFarm.FilaZ or 120) - ((Config.PetFarm.FilaZ or 120) - 105) / 2 -- centro del paseo entre filas
		hedgeLine(f, "Z", 60, hz, hzS, { { zPaseo - 8.5, zPaseo + 8.5 } })
		-- ALPHA 1.3: arboledas en las dos franjas nuevas (oeste del mercado y este del entrenamiento)
		for z = -hz + 14, -14, 20 do
			i += 1
			tree(f, Vector3.new(-hx + rng:NextNumber(9, 28), 0, z + rng:NextNumber(-5, 5)), rng, i, rng:NextNumber() < 0.5 and "pino" or nil)
		end
		for z = -hz + 14, hzS - 14, 22 do
			i += 1
			tree(f, Vector3.new(hx - rng:NextNumber(9, 28), 0, z + rng:NextNumber(-6, 6)), rng, i, rng:NextNumber() < 0.5 and "pino" or nil)
		end
		for z = hz + 6, hzS - 6, 15 do
			for _, x in ipairs({ -hx - 9, hx + 9, -hx - 26, hx + 26 }) do
				i += 1
				tree(f, Vector3.new(x + rng:NextNumber(-4, 4), 0, z + rng:NextNumber(-4, 4)), rng, i, rng:NextNumber() < 0.6 and "pino" or nil)
			end
		end
		for k = 1, 14 do
			i += 1
			tree(f, Vector3.new(rng:NextNumber(72, hx - 8), 0, rng:NextNumber(hz + 18, hzS - 8)), rng, i,
				rng:NextNumber() < 0.5 and "pino" or nil)
		end
	end
end

-- =====================================================================
-- 🎡 RULETA DE LA SUERTE (lobby). La lógica está en ServerScriptService/Progresion y la animación en
-- StarterPlayerScripts/RuletaCliente. La rueda (Model "Rueda") gira alrededor del eje Z de su marco.
-- =====================================================================
local function buildRuleta(parent, center, lookAtPos)
	local premios = Config.Progresion.Premios
	local n = #premios
	local R = 9 -- radio de la rueda
	local m = Instance.new("Model")
	m.Name = "Ruleta"
	m:SetAttribute("Angulo", 0)
	m.Parent = parent
	local ground = Vector3.new(center.X, 0, center.Z)
	local dir = Vector3.new(lookAtPos.X - center.X, 0, lookAtPos.Z - center.Z).Unit
	local hubPos = ground + Vector3.new(0, R + 3.6, 0)
	local F = CFrame.lookAt(hubPos, hubPos + dir) -- -Z del marco mira al público
	local t = tools(F)
	local wood, gold = rgb(95, 62, 38), rgb(255, 200, 60)

	-- Plataforma redonda con escalón y alfombra
	W.cyl(m, "Plataforma", 0.6, 17, ground, rgb(120, 115, 125), Enum.Material.Cobblestone)
	W.cyl(m, "Alfombra", 0.65, 13, ground, rgb(170, 40, 60), Enum.Material.Carpet)
	paveRound(ground, 9, Enum.Material.Pavement)
	-- Soporte en A detrás de la rueda
	for _, sgn in ipairs({ -1, 1 }) do
		t.part(m, { Name = "Pata", Size = Vector3.new(1.3, R + 5, 1.3), Color = wood, Material = Enum.Material.Wood,
			CFrame = CFrame.new(sgn * 3.4, -(R + 3.6) / 2 + 0.3, 2.2) * CFrame.Angles(0, 0, sgn * 0.33) })
	end
	t.part(m, { Name = "Travesano", Size = Vector3.new(9, 1, 1), Color = wood, Material = Enum.Material.Wood,
		CFrame = CFrame.new(0, -R + 1.5, 2.2) })
	t.part(m, { Name = "EjeFijo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.2, 1.2, 1.2), Color = rgb(70, 70, 76),
		Material = Enum.Material.Metal, CFrame = CFrame.new(0, 0, 1.4) * CFrame.Angles(0, math.rad(90), 0) })
	-- Disco trasero (marco oscuro)
	t.part(m, { Name = "Marco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, R * 2 + 1.6, R * 2 + 1.6),
		Color = rgb(60, 38, 30), Material = Enum.Material.WoodPlanks, CFrame = CFrame.new(0, 0, 0.75) * CFrame.Angles(0, math.rad(90), 0) })

	-- ===== Rueda que gira =====
	local wheel = Instance.new("Model")
	wheel.Name = "Rueda"
	wheel.Parent = m
	local sector = 2 * math.pi / n
	local h = R * math.cos(sector / 2)
	local w = R * math.sin(sector / 2)
	for i, prize in ipairs(premios) do
		-- El sector i tiene su centro a 90º - (i-1)*sector: el 1 empieza arriba, bajo la flecha
		local theta = math.pi / 2 - (i - 1) * sector
		local u = Vector3.new(math.cos(theta), math.sin(theta), 0)   -- hacia fuera
		local v = Vector3.new(-math.sin(theta), math.cos(theta), 0)  -- tangente
		local col = prize.color
		if i % 2 == 0 then
			col = col:Lerp(Color3.new(1, 1, 1), 0.12)
		end
		-- Cada sector = 2 cuñas (triángulos rectángulos) que juntas forman un triángulo con el vértice en el centro
		for _, side in ipairs({ 1, -1 }) do
			local xAxis = Vector3.new(0, 0, -side)
			local yAxis = v * side
			local cf = F * CFrame.fromMatrix(Vector3.new(0, 0, -0.1), xAxis, yAxis) * CFrame.new(0, w / 2, h / 2)
			wedge(wheel, { Name = "Sector" .. i, Size = Vector3.new(0.5, w, h), CFrame = cf, Color = col,
				Material = Enum.Material.SmoothPlastic })
		end
		-- Separador dorado en el borde del sector
		local edge = theta + sector / 2
		local eu = Vector3.new(math.cos(edge), math.sin(edge), 0)
		part(wheel, { Name = "Separador", Size = Vector3.new(0.35, 0.35, R), Color = gold, Material = Enum.Material.Metal,
			CFrame = F * CFrame.lookAt(eu * R / 2 + Vector3.new(0, 0, -0.42), eu * R + Vector3.new(0, 0, -0.42)), CanCollide = false })
		-- Etiqueta: icono grande + nombre, leyendo hacia fuera
		local labelPos = u * R * 0.6 + Vector3.new(0, 0, -0.42)
		local label = part(wheel, { Name = "Etiqueta" .. i, Size = Vector3.new(4.2, 3.6, 0.05), Transparency = 1, CanCollide = false,
			CanQuery = false, CFrame = F * CFrame.fromMatrix(labelPos, -v, u) })
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 50
		sg.LightInfluence = 0.2
		sg.Parent = label
		local ic = Instance.new("TextLabel")
		ic.BackgroundTransparency = 1
		ic.Size = UDim2.fromScale(1, 0.62)
		ic.Text = prize.icono
		ic.TextScaled = true
		ic.Font = Enum.Font.FredokaOne
		ic.Parent = sg
		local nm = Instance.new("TextLabel")
		nm.BackgroundTransparency = 1
		nm.Position = UDim2.fromScale(0, 0.62)
		nm.Size = UDim2.fromScale(1, 0.34)
		nm.Text = prize.nombre
		nm.TextScaled = true
		nm.Font = Enum.Font.FredokaOne
		nm.TextColor3 = Color3.new(1, 1, 1)
		nm.TextStrokeTransparency = 0
		nm.Parent = sg
	end
	-- Buje central dorado con estrella
	local hub = part(wheel, { Name = "Buje", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 3.4, 3.4), Color = gold,
		Material = Enum.Material.Metal, Reflectance = 0.2, CFrame = F * CFrame.new(0, 0, -0.55) * CFrame.Angles(0, math.rad(90), 0) })
	part(wheel, { Name = "BujeCentro", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Color = rgb(255, 90, 110),
		Material = Enum.Material.Neon, CFrame = F * CFrame.new(0, 0, -1.0), CanCollide = false })
	-- Aro de luces (giran con la rueda; el cliente las hace "perseguirse" y parpadear al ganar)
	local lights = 32
	for k = 1, lights do
		local a = (k - 1) / lights * 2 * math.pi
		local bulb = part(wheel, { Name = "LuzRuleta", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6),
			Color = (k % 2 == 0) and rgb(255, 230, 120) or rgb(255, 255, 255), Material = Enum.Material.Neon, CanCollide = false,
			CFrame = F * CFrame.new(math.cos(a) * (R + 0.45), math.sin(a) * (R + 0.45), -0.35) })
		bulb:SetAttribute("Orden", k)
		tag(bulb, "LuzRuleta")
	end
	t.part(wheel, { Name = "Aro", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, R * 2 + 0.3, R * 2 + 0.3),
		Color = rgb(250, 240, 220), Material = Enum.Material.SmoothPlastic, CFrame = CFrame.new(0, 0, 0.05) * CFrame.Angles(0, math.rad(90), 0) })
	wheel:SetAttribute("Eje", F)
	tag(wheel, "RuedaRuleta")

	-- Flecha fija arriba (apunta hacia abajo, al sector ganador)
	local arrow = Instance.new("Model")
	arrow.Name = "Flecha"
	arrow.Parent = m
	-- Banderín invertido: borde ancho arriba y punta abajo, tocando el aro de luces
	local arrowCF = F * CFrame.new(0, R + 0.9, -0.9) * CFrame.Angles(0, math.rad(90), 0)
	for _, side in ipairs({ 1, -1 }) do
		wedge(arrow, { Name = "Punta", Size = Vector3.new(0.5, 2.6, 1.3), Color = rgb(230, 40, 60), Material = Enum.Material.SmoothPlastic,
			CFrame = arrowCF * CFrame.Angles(0, side == 1 and 0 or math.pi, 0) * CFrame.new(0, 0, 0.65) * CFrame.Angles(math.pi, 0, 0) })
	end
	part(arrow, { Name = "Remache", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), Color = gold,
		Material = Enum.Material.Metal, CFrame = F * CFrame.new(0, R + 2.2, -0.9) })
	arrow:SetAttribute("Pivote", F * CFrame.new(0, R + 2.2, -0.9))
	tag(arrow, "FlechaRuleta")

	-- Cartel con el nombre y la cuenta atrás (el texto lo actualiza cada cliente con SU tiempo de espera)
	local sign = t.part(m, { Name = "CartelRuleta", Size = Vector3.new(14, 3, 0.5), Color = rgb(150, 30, 60),
		Material = Enum.Material.WoodPlanks, CFrame = CFrame.new(0, R + 5.2, 0.6) })
	tag(sign, "CartelRuleta")
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.2
	sg.Parent = sign
	local title = Instance.new("TextLabel")
	title.Name = "Titulo"
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 0.58)
	title.Text = "🎡 RULETA DE LA SUERTE"
	title.TextScaled = true
	title.Font = Enum.Font.FredokaOne
	title.TextColor3 = rgb(255, 220, 90)
	title.TextStrokeTransparency = 0
	title.Parent = sg
	local timer = Instance.new("TextLabel")
	timer.Name = "Tiempo"
	timer.BackgroundTransparency = 1
	timer.Position = UDim2.fromScale(0, 0.58)
	timer.Size = UDim2.fromScale(1, 0.4)
	timer.Text = "¡Tirada GRATIS!"
	timer.TextScaled = true
	timer.Font = Enum.Font.FredokaOne
	timer.TextColor3 = Color3.new(1, 1, 1)
	timer.TextStrokeTransparency = 0
	timer.Parent = sg
	-- Bombillas del cartel
	for k = -6, 6, 2 do
		local b = t.part(m, { Name = "BombillaCartel", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5),
			Color = rgb(255, 230, 140), Material = Enum.Material.Neon, CFrame = CFrame.new(k, R + 6.9, 0.3), CanCollide = false })
		tag(b, "Pulso")
	end

	-- Palanca/atril para girar (con el ProximityPrompt)
	local lever = t.part(m, { Name = "Atril", Size = Vector3.new(2.6, 3.6, 1.4), Color = wood, Material = Enum.Material.WoodPlanks,
		CFrame = CFrame.new(0, -(R + 3.6) + 1.8 + 0.6, -5.5) })
	local btn = t.part(m, { Name = "Boton", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 1.6, 1.6),
		Color = rgb(230, 40, 60), Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, -(R + 3.6) + 3.85 + 0.6, -5.5) * CFrame.Angles(0, 0, math.rad(90)) })
	tag(btn, "Pulso")
	local pr = prompt(lever, "Girar la ruleta", "🎡 Ruleta de la suerte", 12)
	pr.HoldDuration = 0.3
	-- Focos que iluminan la rueda (de noche más)
	for _, sgn in ipairs({ -1, 1 }) do
		local base = (F * CFrame.new(sgn * 9, 0, -9)).Position
		local pole = Vector3.new(base.X, 0, base.Z)
		W.cyl(m, "PosteFoco", 9, 0.4, pole, rgb(60, 60, 66), Enum.Material.Metal)
		local hood = part(m, { Name = "Foco", Size = Vector3.new(1.2, 0.8, 1.2), Color = rgb(40, 40, 45), Material = Enum.Material.Metal,
			CFrame = CFrame.lookAt(pole + Vector3.new(0, 9.2, 0), hubPos) * CFrame.Angles(math.rad(90), 0, 0) })
		nightLight("SpotLight", hood, { Color = rgb(255, 235, 200), Range = 26, Brightness = 2.4, Angle = 50, Face = Enum.NormalId.Bottom })
	end
	-- Confeti y chispas para el premio (los activa el cliente con :Emit)
	local fx = t.part(m, { Name = "FXRuleta", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false, CanQuery = false,
		CFrame = CFrame.new(0, 0, -2) })
	emitter(fx, { Name = "Confeti", Rate = 0, Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(14, 26),
		SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -18, 0), Drag = 1.2,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 80, 90)), ColorSequenceKeypoint.new(0.33, rgb(255, 220, 60)),
			ColorSequenceKeypoint.new(0.66, rgb(80, 220, 120)), ColorSequenceKeypoint.new(1, rgb(80, 160, 255)) }),
		Size = NumberSequence.new(0.35), RotSpeed = NumberRange.new(-260, 260), Rotation = NumberRange.new(0, 360),
		EmissionDirection = Enum.NormalId.Front })
	emitter(fx, { Name = "Chispas", Texture = TEX_SPARK, Rate = 0, LightEmission = 1, Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(10, 20), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.8, 0),
		Color = ColorSequence.new(rgb(255, 230, 120)), LightInfluence = 0 })
	return m
end

-- Detalles extra del lobby: banderines sobre la plaza, gallinas, carro de heno y jardineras
local function lobbyExtras(f, s)
	-- Banderines en estrella desde un mástil central alto hasta las farolas de la plaza
	local mast = s + Vector3.new(0, 0, 9)
	W.cyl(f, "MastilFiesta", 15, 0.5, mast, rgb(240, 240, 245), Enum.Material.Metal)
	part(f, { Name = "Remate", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), Color = rgb(255, 200, 60),
		Material = Enum.Material.Metal, CFrame = CFrame.new(mast + Vector3.new(0, 15.4, 0)) })
	local colors = { rgb(235, 70, 70), rgb(255, 200, 60), rgb(70, 150, 235), rgb(90, 200, 110), rgb(190, 120, 255), rgb(255, 140, 60) }
	for k, a in ipairs({ 30, 150, 210, 330 }) do
		local r = math.rad(a)
		local target = s + Vector3.new(math.cos(r) * 22.5, 9.4, math.sin(r) * 22.5)
		local from = mast + Vector3.new(0, 14.6, 0)
		local model = Instance.new("Model")
		model.Name = "BanderinesLobby" .. k
		model.Parent = f
		local nFlags = 10
		local prev = from
		for j = 1, nFlags do
			local u = j / (nFlags + 1)
			local p = from:Lerp(target, u) - Vector3.new(0, 2.2 * 4 * u * (1 - u), 0)
			local d = (target - from).Unit
			local fl = Instance.new("Model")
			fl.Name = "Banderin"
			fl.Parent = model
			local flagCF = CFrame.lookAt(p, p + d) * CFrame.new(0, -0.55, 0)
			local col = colors[(j + k) % #colors + 1]
			for _, side in ipairs({ 1, -1 }) do
				wedge(fl, { Name = "Tela", Size = Vector3.new(0.05, 1.1, 0.55), Color = col, Material = Enum.Material.Fabric,
					CFrame = flagCF * CFrame.Angles(0, side == 1 and 0 or math.pi, 0) * CFrame.new(0, 0, 0.275) * CFrame.Angles(math.pi, 0, 0),
					CanCollide = false, CastShadow = false })
			end
			anim(fl, { Balanceo = 12, VelBalanceo = 1.5 + (j % 3) * 0.25, Pivote = CFrame.lookAt(p, p + d) })
			local seg = p - prev
			part(model, { Name = "Cordel", Size = Vector3.new(0.05, 0.05, seg.Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p),
				Color = rgb(240, 235, 220), CanCollide = false, CastShadow = false })
			prev = p
		end
	end
	-- Gallinas que picotean junto al granero (las mueve el cliente)
	local hens = part(f, { Name = "Gallinas", Size = Vector3.one, CFrame = CFrame.new(-8, 0, -84), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false })
	hens:SetAttribute("Radio", 7)
	hens:SetAttribute("Cantidad", 6)
	tag(hens, "Gallinas")
	-- Carro de heno
	local cart = Vector3.new(-48, 0, -70)
	W.block(f, "Carro", Vector3.new(6, 1, 4), cart + Vector3.new(0, 1.4, 0), rgb(120, 80, 50), Enum.Material.WoodPlanks)
	W.block(f, "HenoCarro", Vector3.new(5.4, 1.8, 3.4), cart + Vector3.new(0, 2.4, 0), HAY, Enum.Material.Grass)
	for _, x in ipairs({ -2.2, 2.2 }) do
		for _, z in ipairs({ -2.1, 2.1 }) do
			part(f, { Name = "Rueda", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 2.6, 2.6), Color = rgb(80, 55, 35),
				Material = Enum.Material.Wood, CFrame = CFrame.new(cart + Vector3.new(x, 1.3, z)) * CFrame.Angles(0, math.rad(90), 0) })
		end
	end
	W.block(f, "Lanza", Vector3.new(0.3, 0.3, 5), cart + Vector3.new(0, 1, -4.5), rgb(110, 75, 45), Enum.Material.Wood)
	-- Jardineras con flores en los bordes de la plaza
	local frng = Random.new(21)
	for _, a in ipairs({ 60, 120, 240, 300 }) do
		local r = math.rad(a)
		local p = s + Vector3.new(math.cos(r) * 19, 0, math.sin(r) * 19)
		local box = CFrame.lookAt(p, s)
		part(f, { Name = "Jardinera", Size = Vector3.new(4.5, 1.2, 1.6), CFrame = box * CFrame.new(0, 0.6, 0),
			Color = rgb(130, 85, 55), Material = Enum.Material.WoodPlanks })
		for k = -2, 2 do
			part(f, { Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * frng:NextNumber(0.6, 0.9),
				CFrame = box * CFrame.new(k * 0.85, 1.4, 0), Color = colors[frng:NextInteger(1, #colors)], CanCollide = false })
		end
	end
	-- Puerta del granero con la X blanca clásica y ventana del pajar
	local barnDoor = Vector3.new(-30, 0, -92.5)
	for _, sgn in ipairs({ -1, 1 }) do
		part(f, { Name = "AspaPuerta", Size = Vector3.new(0.5, 13.2, 0.3), Color = rgb(150, 40, 35), Material = Enum.Material.WoodPlanks,
			CFrame = CFrame.new(barnDoor + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, sgn * math.rad(42)) })
	end
end

-- =====================================================================
-- 👑 PLAZA SLOP (fase 1): fuente de tres niveles, Portal SLOP con corona y dos tiendas decorativas
-- Todo va dentro del Model "PlazaSLOP" (así SlopLimpieza, que mira los hijos directos de Lobby, no lo toca).
-- El Portal está delante del borde de despegue del pasillo (z = -110) y deja libre todo su ancho (36).
-- =====================================================================
local PURPLE = rgb(150, 80, 255)
local DEEP_PURPLE = rgb(95, 40, 170)
local ELECTRIC = rgb(70, 170, 255)
local GOLD = rgb(255, 196, 64)
local MARBLE = rgb(244, 242, 250)
local STONE = rgb(196, 192, 205)

-- Portal SLOP: dos columnas de mármol con bandas doradas y neón morado, arco, cartel SLOP y corona flotante
local function slopPortal(m, c)
	local g = Instance.new("Model")
	g.Name = "PortalSLOP"
	g.Parent = m
	local half = 20 -- eje de cada columna; hueco libre de 36
	local beamY = 25.6
	for _, sx in ipairs({ -1, 1 }) do
		local b = c + Vector3.new(sx * half, 0, 0)
		W.block(g, "Zocalo", Vector3.new(6, 2, 6), b, STONE, Enum.Material.Slate)
		W.block(g, "MolduraZocalo", Vector3.new(6.4, 0.4, 6.4), b + Vector3.new(0, 2, 0), GOLD, Enum.Material.Metal)
		W.cyl(g, "Columna", 21.6, 4, b + Vector3.new(0, 2.4, 0), MARBLE, Enum.Material.Marble)
		for _, y in ipairs({ 2.4, 12.6, 23.2 }) do
			W.cyl(g, "BandaDorada", 0.7, 4.5, b + Vector3.new(0, y, 0), GOLD, Enum.Material.Metal)
		end
		-- Tiras de neón en las dos caras (la del lobby y la del pasillo)
		for _, fz in ipairs({ 1, -1 }) do
			local strip = W.block(g, "NeonColumna", Vector3.new(0.5, 8.6, 0.4), b + Vector3.new(0, 3.6, fz * 2.05), PURPLE, Enum.Material.Neon)
			strip.CanCollide = false
			local strip2 = W.block(g, "NeonColumna", Vector3.new(0.5, 8.6, 0.4), b + Vector3.new(0, 13.8, fz * 2.05), ELECTRIC,
				Enum.Material.Neon)
			strip2.CanCollide = false
		end
		W.block(g, "Capitel", Vector3.new(5.6, 1.6, 5.6), b + Vector3.new(0, 24, 0), MARBLE, Enum.Material.Marble)
		-- Estandarte morado con corona colgando de la columna, hacia el lobby
		local banner = W.block(g, "Estandarte", Vector3.new(3.2, 7, 0.2), b + Vector3.new(0, 14.6, 2.35), DEEP_PURPLE, Enum.Material.Fabric)
		banner.CanCollide = false
		W.block(g, "BarraEstandarte", Vector3.new(3.8, 0.3, 0.3), b + Vector3.new(0, 21.7, 2.35), GOLD, Enum.Material.Metal)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 30
		sg.LightInfluence = 0.3
		sg.Parent = banner
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "👑"
		t.TextScaled = true
		t.Parent = sg
		-- Focos que bañan la columna de morado (izquierda) y azul (derecha)
		local up = W.block(g, "FocoSuelo", Vector3.new(1.2, 0.6, 1.2), b + Vector3.new(0, 2.4, 3.6), rgb(40, 40, 48), Enum.Material.Metal)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Top
		spot.Angle = 40
		spot.Range = 26
		spot.Brightness = 3
		spot.Color = (sx < 0) and PURPLE or ELECTRIC
		spot.Parent = up
	end
	-- Viga con molduras doradas
	W.block(g, "Viga", Vector3.new(2 * half + 6, 4, 5), c + Vector3.new(0, beamY, 0), MARBLE, Enum.Material.Marble)
	W.block(g, "MolduraViga", Vector3.new(2 * half + 6.6, 0.5, 5.6), c + Vector3.new(0, beamY - 0.25, 0), GOLD, Enum.Material.Metal)
	W.block(g, "MolduraViga", Vector3.new(2 * half + 6.6, 0.5, 5.6), c + Vector3.new(0, beamY + 4, 0), GOLD, Enum.Material.Metal)
	-- Arco rebajado bajo la viga, con su borde de neón azul
	local rise, base, n = 5.5, beamY - 5.5, 14
	local inner = half - 2
	local prev = Vector3.new(-inner, base, 0)
	for i = 1, n do
		local a = math.pi - math.pi * i / n
		local p = Vector3.new(math.cos(a) * inner, base + math.sin(a) * rise, 0)
		local mid = (p + prev) / 2
		local seg = p - prev
		local cf = CFrame.new(c + mid) * CFrame.Angles(0, 0, math.atan2(seg.Y, seg.X))
		part(g, { Name = "Arco", Size = Vector3.new(seg.Magnitude + 0.15, 1.2, 4.4), CFrame = cf, Color = MARBLE, Material = Enum.Material.Marble })
		local edge = part(g, { Name = "NeonArco", Size = Vector3.new(seg.Magnitude + 0.15, 0.3, 4.6), CFrame = cf * CFrame.new(0, -0.7, 0),
			Color = ELECTRIC, Material = Enum.Material.Neon, CanCollide = false })
		edge.CastShadow = false
		local fillH = beamY - math.min(p.Y, prev.Y)
		if fillH > 0.3 then
			W.block(g, "Tímpano", Vector3.new(math.abs(seg.X) + 0.1, fillH, 4.2), c + Vector3.new(mid.X, beamY - fillH, 0), MARBLE,
				Enum.Material.Marble)
		end
		prev = p
	end
	-- Cartel SLOP sobre la viga (texto real de Roblox, legible por las dos caras)
	local signY = beamY + 4.25
	W.block(g, "MarcoCartel", Vector3.new(31, 8.6, 1.2), c + Vector3.new(0, signY, 0), GOLD, Enum.Material.Metal)
	local board = W.block(g, "CartelSLOP", Vector3.new(29.4, 7.2, 1.4), c + Vector3.new(0, signY + 0.7, 0), DEEP_PURPLE,
		Enum.Material.SmoothPlastic)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 24
		sg.LightInfluence = 0
		sg.Brightness = 1.4
		sg.Parent = board
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Text = "SLOP"
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = rgb(255, 225, 110)
		l.TextStrokeColor3 = rgb(60, 20, 110)
		l.TextStrokeTransparency = 0
		l.Parent = sg
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(rgb(255, 245, 170), rgb(255, 170, 40))
		grad.Rotation = 90
		grad.Parent = l
	end
	nightLight("PointLight", board, { Color = PURPLE, Range = 24, Brightness = 1.6 })
	-- Corona flotante (la anima el cliente: sube, baja y gira despacio)
	local crownPos = c + Vector3.new(0, signY + 11.2, 0)
	local crown = Instance.new("Model")
	crown.Name = "Corona"
	crown.Parent = g
	part(crown, { Name = "Aro", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.4, 8, 8), CFrame = CFrame.new(crownPos) * VERTICAL,
		Color = GOLD, Material = Enum.Material.Metal, CanCollide = false })
	part(crown, { Name = "Terciopelo", Shape = Enum.PartType.Ball, Size = Vector3.new(6.8, 6.8, 6.8),
		CFrame = CFrame.new(crownPos + Vector3.new(0, 1, 0)), Color = DEEP_PURPLE, Material = Enum.Material.Fabric, CanCollide = false })
	local gems = { rgb(255, 70, 90), ELECTRIC, rgb(80, 230, 130), PURPLE, rgb(255, 70, 90) }
	for k = 0, 4 do
		local a = k * math.pi * 2 / 5
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = crownPos + d * 3.6
		part(crown, { Name = "Punta", Size = Vector3.new(1.1, 3.4, 1.1), CFrame = CFrame.lookAt(p + Vector3.new(0, 2.6, 0), p + Vector3.new(0, 2.6, 0) + d)
			* CFrame.Angles(math.rad(-12), 0, 0), Color = GOLD, Material = Enum.Material.Metal, CanCollide = false })
		part(crown, { Name = "Perla", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.3, CFrame = CFrame.new(p + d * 0.4 + Vector3.new(0, 4.5, 0)),
			Color = rgb(255, 245, 220), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		part(crown, { Name = "Joya", Size = Vector3.new(0.9, 0.9, 0.3), CFrame = CFrame.lookAt(crownPos + d * 4.05, crownPos + d * 5),
			Color = gems[k + 1], Material = Enum.Material.Neon, CanCollide = false })
	end
	local crownLight = Instance.new("PointLight")
	crownLight.Color = GOLD
	crownLight.Range = 16
	crownLight.Brightness = 1.2
	crownLight.Parent = crown:FindFirstChild("Aro")
	emitter(crown:FindFirstChild("Aro"), { Texture = TEX_SPARK, Color = ColorSequence.new(rgb(255, 230, 140), PURPLE),
		LightEmission = 1, Size = NumberSequence.new(0.5, 0), Lifetime = NumberRange.new(1, 1.8), Rate = 8,
		Speed = NumberRange.new(1, 2.5), SpreadAngle = Vector2.new(180, 180), LightInfluence = 0 })
	anim(crown, { Girar = 0.35, Flotar = 0.8, Eje = CFrame.lookAt(crownPos, crownPos + Vector3.yAxis, Vector3.xAxis) })
	-- Camino de piedra desde la fuente hasta el borde de despegue, con luces azules
	local pathFrom, pathTo = c + Vector3.new(0, 0, 9), c + Vector3.new(0, 0, -13)
	local mid = (pathFrom + pathTo) / 2
	local len = (pathTo - pathFrom).Magnitude
	part(g, { Name = "CaminoPortal", Size = Vector3.new(14, 0.3, len), CFrame = CFrame.new(mid + Vector3.new(0, 0.15, 0)),
		Color = rgb(205, 200, 212), Material = Enum.Material.Cobblestone })
	pave(CFrame.new(mid), Vector3.new(16, 0, len + 2), Enum.Material.Pavement)
	for _, sx in ipairs({ -1, 1 }) do
		for z = 6, -10, -4 do
			local l = W.block(g, "LuzPortal", Vector3.new(0.8, 0.25, 0.8), c + Vector3.new(sx * 6.4, 0.3, z), (z % 8 == 0) and PURPLE or ELECTRIC,
				Enum.Material.Neon)
			l.CanCollide = false
		end
	end
	return g
end

-- Tienda decorativa del lobby: dos plantas, tejado a dos aguas, escaparates, toldo, cartel y chimenea.
-- cf: centro de la planta en el suelo, con +Z mirando a la plaza.
local function lobbyShop(m, name, title, cf, wall, upper, roof, awningA, awningB, glowColor)
	local s = Instance.new("Model")
	s.Name = name
	s.Parent = m
	local t = tools(cf)
	local W_, D = 20, 12
	t.block(s, "Planta", Vector3.new(W_, 8.5, D), Vector3.zero, wall, Enum.Material.Brick)
	t.block(s, "Zocalo", Vector3.new(W_ + 0.4, 1, D + 0.4), Vector3.zero, STONE, Enum.Material.Slate)
	t.block(s, "Cornisa", Vector3.new(W_ + 1, 0.7, D + 1), Vector3.new(0, 8.5, 0), MARBLE, Enum.Material.SmoothPlastic)
	t.block(s, "PlantaAlta", Vector3.new(W_, 6.5, D), Vector3.new(0, 9.2, 0), upper, Enum.Material.WoodPlanks)
	t.block(s, "Alero", Vector3.new(W_ + 1.2, 0.6, D + 1.2), Vector3.new(0, 15.7, 0), MARBLE, Enum.Material.SmoothPlastic)
	-- Tejado a dos aguas (cumbrera a lo largo de X) y frontones
	for _, side in ipairs({ -1, 1 }) do
		t.part(s, { Name = "Tejado", Size = Vector3.new(W_ + 2, 0.7, 8.2), Color = roof, Material = Enum.Material.RoofShingles,
			CFrame = CFrame.new(0, 18.5, side * 3.3) * CFrame.Angles(side * math.rad(35), 0, 0) })
	end
	for _, x in ipairs({ -W_ / 2 + 0.3, W_ / 2 - 0.3 }) do
		for k = 0, 3 do
			local h = 4.2 - k * 1.05
			t.block(s, "Fronton", Vector3.new(0.6, 1.05, h * 2.6), Vector3.new(x, 16.3 + k * 1.05, 0), upper, Enum.Material.WoodPlanks)
		end
	end
	t.block(s, "Chimenea", Vector3.new(2, 5, 2), Vector3.new(W_ / 2 - 4, 17, -2.5), rgb(150, 80, 70), Enum.Material.Brick)
	t.block(s, "RemateChimenea", Vector3.new(2.6, 0.5, 2.6), Vector3.new(W_ / 2 - 4, 22, -2.5), rgb(70, 65, 70), Enum.Material.Slate)
	-- Fachada: puerta con marco dorado y dos escaparates con su marco
	local fz = D / 2
	t.block(s, "MarcoPuerta", Vector3.new(4.6, 7.2, 0.4), Vector3.new(0, 0, fz + 0.05), GOLD, Enum.Material.Metal)
	t.block(s, "Puerta", Vector3.new(3.8, 6.6, 0.4), Vector3.new(0, 0, fz + 0.2), DARK_WOOD, Enum.Material.WoodPlanks)
	t.block(s, "Pomo", Vector3.new(0.35, 0.35, 0.35), Vector3.new(1.3, 3.2, fz + 0.45), GOLD, Enum.Material.Metal)
	for _, x in ipairs({ -6, 6 }) do
		t.block(s, "MarcoEscaparate", Vector3.new(6, 4.8, 0.4), Vector3.new(x, 1.4, fz + 0.05), MARBLE, Enum.Material.SmoothPlastic)
		local glass = t.block(s, "Escaparate", Vector3.new(5.2, 4, 0.4), Vector3.new(x, 1.8, fz + 0.15), rgb(170, 215, 240),
			Enum.Material.Glass)
		glass.Transparency = 0.35
		local shine = t.block(s, "LuzEscaparate", Vector3.new(4.8, 3.6, 0.1), Vector3.new(x, 2, fz - 0.1), glowColor, Enum.Material.Neon)
		shine.Transparency = 0.55
		tag(shine, "BombillaNoche")
		-- Toldo a rayas sobre cada escaparate
		for i = 0, 3 do
			t.part(s, { Name = "Toldo", Size = Vector3.new(1.55, 0.25, 3), Color = (i % 2 == 0) and awningA or awningB,
				Material = Enum.Material.Fabric, CFrame = CFrame.new(x - 2.33 + i * 1.55, 7.2, fz + 1.3) * CFrame.Angles(math.rad(-22), 0, 0) })
		end
	end
	-- Ventanas de la planta alta con contraventanas y jardinera
	for _, x in ipairs({ -6, 0, 6 }) do
		local win = t.block(s, "Ventana", Vector3.new(2.6, 3, 0.3), Vector3.new(x, 10.6, fz + 0.1), rgb(255, 220, 150), Enum.Material.Glass)
		tag(win, "BombillaNoche")
		for _, sx in ipairs({ -1, 1 }) do
			t.block(s, "Contraventana", Vector3.new(1.2, 3.2, 0.25), Vector3.new(x + sx * 2, 10.5, fz + 0.2), awningA:Lerp(rgb(0, 0, 0), 0.2),
				Enum.Material.WoodPlanks)
		end
		t.block(s, "Jardinera", Vector3.new(3, 0.7, 0.9), Vector3.new(x, 9.9, fz + 0.5), DARK_WOOD, Enum.Material.WoodPlanks)
		for k = -1, 1 do
			t.part(s, { Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7, CFrame = CFrame.new(x + k * 0.9, 10.9, fz + 0.5),
				Color = ({ rgb(255, 120, 160), rgb(255, 230, 90), rgb(180, 140, 255) })[k + 2], CanCollide = false })
		end
	end
	-- Cartel luminoso entre plantas
	local board = sign(s, title, t.at(0, 8.1, fz + 0.75), Vector3.new(13, 2.4, 0.4), awningB, Color3.new(1, 1, 1))
	nightLight("PointLight", board, { Color = glowColor, Range = 12, Brightness = 1.2 })
	pave(cf, Vector3.new(W_ + 4, 0, D + 4), Enum.Material.Pavement)
	return s
end

local function buildPlazaSLOP(lobby, s)
	local m = Instance.new("Model")
	m.Name = "PlazaSLOP"
	m.Parent = lobby
	local fountainPos = Vector3.new(s.X, 0, -77)
	local portalPos = Vector3.new(s.X, 0, -98)
	-- ALPHA 1.3: sin fuente. Queda el suelo despejado entre la plaza y la puerta del lanzador.
	paveRound(fountainPos, 14, Enum.Material.Pavement)
	pave(CFrame.new(s.X, 0, -82), Vector3.new(14, 0, 26), Enum.Material.Pavement)
	slopPortal(m, portalPos)
	-- Dos tiendas decorativas a los lados del portal, mirando a la fuente
	local function facing(pos)
		return CFrame.lookAt(pos, Vector3.new(fountainPos.X, 0, fountainPos.Z)) * CFrame.Angles(0, math.pi, 0)
	end
	lobbyShop(m, "TiendaBatidos", "🥤 BATIDOS SLOP", facing(Vector3.new(-38, 0, -103)), rgb(236, 120, 90), rgb(255, 235, 205),
		rgb(120, 60, 150), rgb(255, 205, 60), rgb(255, 120, 40), rgb(255, 190, 110))
	lobbyShop(m, "TiendaRecuerdos", "🎈 RECUERDOS", facing(Vector3.new(43, 0, -103)), rgb(110, 150, 230), rgb(240, 235, 255),
		rgb(70, 50, 120), rgb(150, 80, 255), rgb(90, 200, 255), rgb(160, 120, 255))
	-- Árboles y setos con flores enmarcando el portal
	local rng = Random.new(33)
	for i, p in ipairs({ Vector3.new(-27, 0, -114), Vector3.new(32, 0, -114), Vector3.new(-52, 0, -88), Vector3.new(56, 0, -88) }) do
		tree(m, p, rng, 100 + i, (i <= 2) and "sakura" or nil)
	end
	for _, sx in ipairs({ -1, 1 }) do
		local p = Vector3.new(s.X + sx * 13, 0, -92)
		W.block(m, "Seto", Vector3.new(3, 2.2, 9), p, HEDGE, Enum.Material.LeafyGrass)
		W.block(m, "BordeSeto", Vector3.new(3.6, 0.6, 9.6), p, STONE, Enum.Material.Slate)
		for z = -3, 3, 2 do
			part(m, { Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = CFrame.new(p + Vector3.new(0, 2.5, z)),
				Color = (z % 4 == 1) and PURPLE or rgb(255, 230, 90), CanCollide = false })
		end
	end
	-- F1 v2: bancos con respaldo y maceteros con farol alrededor de la fuente
	local function bench(cf)
		local b = Instance.new("Model")
		b.Name = "BancoPlaza"
		b.Parent = m
		local wood, iron = rgb(150, 100, 60), rgb(55, 52, 60)
		for _, x in ipairs({ -2.1, 2.1 }) do
			part(b, { Name = "Pata", Size = Vector3.new(0.35, 1.3, 1.5), CFrame = cf * CFrame.new(x, 0.65, 0), Color = iron, Material = Enum.Material.Metal })
			part(b, { Name = "Brazo", Size = Vector3.new(0.3, 0.3, 1.6), CFrame = cf * CFrame.new(x, 2, 0), Color = iron, Material = Enum.Material.Metal })
			part(b, { Name = "Soporte", Size = Vector3.new(0.3, 1.9, 0.3), CFrame = cf * CFrame.new(x, 2.2, 0.7), Color = iron, Material = Enum.Material.Metal })
		end
		for k = 0, 2 do
			part(b, { Name = "Tabla", Size = Vector3.new(5, 0.22, 0.45), CFrame = cf * CFrame.new(0, 1.38, -0.55 + k * 0.52), Color = wood,
				Material = Enum.Material.WoodPlanks })
		end
		for k = 0, 1 do
			part(b, { Name = "Respaldo", Size = Vector3.new(5, 0.4, 0.18), CFrame = cf * CFrame.new(0, 2.1 + k * 0.6, 0.78) * CFrame.Angles(math.rad(-10), 0, 0),
				Color = wood, Material = Enum.Material.WoodPlanks })
		end
	end
	local function planter(pos)
		local pm = Instance.new("Model")
		pm.Name = "MaceteroPlaza"
		pm.Parent = m
		W.cyl(pm, "Maceta", 1.6, 4, pos, MARBLE, Enum.Material.Marble)
		W.cyl(pm, "BordeMaceta", 0.4, 4.6, pos + Vector3.new(0, 1.5, 0), GOLD, Enum.Material.Metal)
		part(pm, { Name = "Arbusto", Shape = Enum.PartType.Ball, Size = Vector3.new(3.6, 2.6, 3.6), CFrame = CFrame.new(pos + Vector3.new(0, 2.6, 0)),
			Color = rgb(80, 160, 70), Material = Enum.Material.LeafyGrass, CanCollide = false })
		for k = 0, 4 do
			local a = k * math.pi * 2 / 5
			part(pm, { Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7,
				CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 1.4, 3.6, math.sin(a) * 1.4)), Color = (k % 2 == 0) and PURPLE or GOLD,
				CanCollide = false })
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		local p = fountainPos + Vector3.new(sx * 17, 0, -2)
		bench(CFrame.lookAt(p, Vector3.new(fountainPos.X, 0, p.Z)) * CFrame.Angles(0, math.pi, 0))
		local p2 = fountainPos + Vector3.new(sx * 13, 0, -12)
		bench(CFrame.lookAt(p2, Vector3.new(fountainPos.X, 0, fountainPos.Z)) * CFrame.Angles(0, math.pi, 0))
		planter(fountainPos + Vector3.new(sx * 17, 0, 6))
		planter(fountainPos + Vector3.new(sx * 17, 0, -9))
	end
	butterflies(m, fountainPos, 14, 4)
	return m
end

-- =====================================================================
-- 🏠 LOBBY: plaza con el spawn, poste de direcciones, caminos con luces y piedras de viaje
-- =====================================================================
local function buildLobby(map)
	local f = Instance.new("Folder")
	f.Name = "Lobby"
	f.Parent = map
	local s = Config.Map.Spawn

	-- Plaza central de tierra con anillo de piedra
	W.cyl(f, "PlazaBorde", 0.28, 46, s, rgb(150, 150, 155), Enum.Material.Cobblestone)
	W.cyl(f, "Plaza", 0.3, 42, s, rgb(214, 208, 198), Enum.Material.Pavement) -- F1 v2: plaza de piedra (antes tierra)
	W.cyl(f, "PlazaAnillo", 0.32, 31, s, rgb(176, 160, 205), Enum.Material.Slate)
	W.cyl(f, "PlazaCentro", 0.34, 28, s, rgb(222, 216, 206), Enum.Material.Pavement)
	paveRound(s, 24, Enum.Material.Ground)

	-- Lleva el SpawnLocation del sitio al centro de la plaza
	local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		spawnLoc.CFrame = CFrame.new(s + Vector3.new(0, 0.8, 0))
		-- F1 v2: el bloque amarillo del spawn no se ve (la plaza de piedra hace de punto de aparición)
		spawnLoc.Transparency = 1
		spawnLoc.CanCollide = false
		for _, d in ipairs(spawnLoc:GetChildren()) do
			if d:IsA("Decal") then
				d.Transparency = 1
			end
		end
	end

	-- Caminos con luces de colores hacia cada zona
	-- F1 v2: caminos de piedra con bordillos (sin bordillo dentro de la plaza ni en los cruces)
	local function nearPlaza(p)
		return (Vector3.new(p.X, 0, p.Z) - Vector3.new(s.X, 0, s.Z)).Magnitude < 23.5
	end
	trail(f, "CaminoMercado", Vector3.new(s.X - 21, 0, -50), Vector3.new(-78, 0, -50), 10, COLOR.Mercado, true, nearPlaza)
	trail(f, "CaminoEntrenamiento", Vector3.new(s.X, 0, -28), Vector3.new(82, 0, -28), 10, COLOR.Entrenamiento, true, function(p)
		return nearPlaza(p) or math.abs(p.X - s.X) < 7
	end)
	trail(f, "CaminoGranjas", Vector3.new(s.X, 0, -29), Vector3.new(s.X, 0, 0), 10, COLOR.Granjas, true, function(p)
		return nearPlaza(p) or p.Z < -21.5
	end)
	trail(f, "CaminoParcelas", Vector3.new(-Config.Map.HalfX + 2, 0, 5), Vector3.new(58, 0, 5), 10, nil) -- delante de las parcelas

	-- Poste de direcciones al norte del spawn (es lo primero que ves al aparecer, mirando al norte)
	local post = Vector3.new(s.X, 0, s.Z - 14)
	W.block(f, "PosteDirecciones", Vector3.new(1, 13, 1), post, DARK_WOOD, Enum.Material.Wood)
	local B, F = Enum.NormalId.Back, Enum.NormalId.Front -- Back mira al spawn (sur), Front al norte
	sign(f, { [B] = "◀ 🏪 MERCADO", [F] = "🏪 MERCADO ▶" }, CFrame.new(post + Vector3.new(0, 11.6, 0.4)),
		Vector3.new(11, 1.8, 0.4), darker(COLOR.Mercado))
	sign(f, { [B] = "🏋️ ENTRENAR ▶", [F] = "◀ 🏋️ ENTRENAR" }, CFrame.new(post + Vector3.new(0, 9.6, 0.4)),
		Vector3.new(11, 1.8, 0.4), darker(COLOR.Entrenamiento))
	sign(f, { [B] = "▼ 🐾 GRANJAS (detrás)", [F] = "▲ 🐾 GRANJAS" }, CFrame.new(post + Vector3.new(0, 7.6, 0.4)),
		Vector3.new(11, 1.8, 0.4), darker(COLOR.Granjas, 0.3))

	-- F1: el cartel de bienvenida de madera se sustituye por la Plaza SLOP (fuente + Portal SLOP con corona + tiendas)
	buildPlazaSLOP(f, s)

	-- Piedras de viaje alrededor del spawn (para ir directo, además de los caminos)
	teleportStone("Mercado", "🏪 Mercado", Vector3.new(s.X - 14, 0.3, s.Z - 4), COLOR.Mercado)
	teleportStone("Entrenamiento", "🏋️ Entrenamiento", Vector3.new(s.X + 14, 0.3, s.Z - 4), COLOR.Entrenamiento)
	teleportStone("Granja", "🐾 Mi granja", Vector3.new(s.X - 14, 0.3, s.Z + 10), COLOR.Granjas)

	-- Farolas alrededor de la plaza (sin tapar los caminos)
	for a = 0, 330, 30 do
		local r = math.rad(a)
		local p = s + Vector3.new(math.cos(r) * 23.5, 0, math.sin(r) * 23.5)
		local onPath = (math.abs(p.Z + 50) < 7 and p.X < s.X) or (math.abs(p.Z + 28) < 7) or (math.abs(p.X - s.X) < 7)
		local blocksWheel = (p - Vector3.new(-40, 0, -71)).Magnitude < 16 -- no tapar la ruleta vista desde el spawn
		if not onPath and not blocksWheel then
			lamp(f, p, nil, true)
		end
	end
	-- Bancos
	W.block(f, "Banco", Vector3.new(5, 1.4, 1.6), Vector3.new(s.X + 12, 0, s.Z + 12), WOOD, Enum.Material.WoodPlanks)
	W.block(f, "Banco", Vector3.new(1.6, 1.4, 5), Vector3.new(s.X + 17, 0, s.Z + 4), WOOD, Enum.Material.WoodPlanks)

	-- Decorado de granja: granero, silo, heno, huerto y pozo
	local barnPos = Vector3.new(-30, 0, -103)
	W.block(f, "Granero", Vector3.new(26, 14, 20), barnPos, rgb(170, 45, 40), Enum.Material.WoodPlanks)
	for _, side in ipairs({ -1, 1 }) do
		part(f, { Name = "Tejado", Size = Vector3.new(20, 1, 15.5), Color = rgb(95, 70, 62), Material = Enum.Material.RoofShingles,
			CFrame = CFrame.new(barnPos + Vector3.new(0, 19, side * 5)) * CFrame.Angles(side * math.rad(-40), 0, 0)
				* CFrame.Angles(0, math.rad(90), 0) })
	end
	part(f, { Name = "Fachada", Size = Vector3.new(0.6, 9, 20), Color = rgb(170, 45, 40), Material = Enum.Material.WoodPlanks,
		CFrame = CFrame.new(barnPos + Vector3.new(0, 16, 0)) * CFrame.Angles(0, math.rad(90), 0) })
	W.block(f, "PuertaGranero", Vector3.new(9, 10, 0.4), barnPos + Vector3.new(0, 0, 10.1), rgb(240, 235, 220), Enum.Material.WoodPlanks)
	W.cyl(f, "Silo", 24, 10, Vector3.new(-8, 0, -108), rgb(185, 190, 196), Enum.Material.CorrodedMetal)
	part(f, { Name = "CupulaSilo", Shape = Enum.PartType.Ball, Size = Vector3.new(10, 10, 10), CFrame = CFrame.new(-8, 24, -108),
		Color = rgb(150, 155, 165), Material = Enum.Material.Metal })
	for i, p in ipairs({ Vector3.new(-46, 0, -86), Vector3.new(-42, 0, -86), Vector3.new(-44, 3, -86), Vector3.new(-16, 0, -90) }) do
		W.block(f, "Heno" .. i, Vector3.new(4, 3, 3), p, HAY, Enum.Material.Grass)
	end
	pave(CFrame.new(barnPos), Vector3.new(28, 0, 22), Enum.Material.Ground)
	-- Farol encima de la puerta del granero (luz motivada para la fachada de noche)
	local barnLamp = W.block(f, "FarolGranero", Vector3.new(0.8, 1, 0.8), barnPos + Vector3.new(0, 11, 10.6), WARM, Enum.Material.Neon)
	tag(barnLamp, "BombillaNoche")
	nightLight("SpotLight", barnLamp, { Color = WARM, Range = 22, Brightness = 2.2, Angle = 100, Face = Enum.NormalId.Bottom,
		Shadows = true })
	-- Veleta en lo alto del granero (oscila con el viento)
	do
		local top = barnPos + Vector3.new(0, 24.4, 0)
		W.cyl(f, "MastilVeleta", 2.2, 0.25, top, rgb(60, 60, 66), Enum.Material.Metal)
		local vane = Instance.new("Model")
		vane.Name = "Veleta"
		vane.Parent = f
		part(vane, { Name = "Flecha", Size = Vector3.new(3.2, 0.15, 0.2), CFrame = CFrame.new(top + Vector3.new(0, 2.2, 0)),
			Color = rgb(60, 60, 66), Material = Enum.Material.Metal })
		part(vane, { Name = "Gallo", Size = Vector3.new(1.2, 1, 0.12), CFrame = CFrame.new(top + Vector3.new(-1.1, 2.8, 0)),
			Color = rgb(60, 60, 66), Material = Enum.Material.Metal })
		anim(vane, { Balanceo = 18, VelBalanceo = 0.25, Pivote = CFrame.lookAt(top, top + Vector3.yAxis, Vector3.xAxis) })
	end

	-- Huerto con filas de cultivos distintos (trigo, zanahorias, calabazas, coles)
	local field = Vector3.new(34, 0, -100)
	W.block(f, "Huerto", Vector3.new(34, 0.3, 22), field, rgb(110, 75, 45), Enum.Material.Ground)
	pave(CFrame.new(field), Vector3.new(36, 0, 24), Enum.Material.Mud)
	local crng = Random.new(11)
	for row = -8, 8, 4 do
		W.block(f, "Surco", Vector3.new(33, 0.35, 1.4), field + Vector3.new(0, 0.3, row), rgb(90, 60, 38), Enum.Material.Ground)
		local kind = (row / 4) % 4
		for col = -15, 15, 3 do
			local p = field + Vector3.new(col + crng:NextNumber(-0.3, 0.3), 0.6, row)
			if kind == 0 then -- trigo
				for k = -1, 1 do
					W.block(f, "Trigo", Vector3.new(0.25, 2.4 + crng:NextNumber(0, 0.6), 0.25), p + Vector3.new(k * 0.45, 0, k * 0.2),
						rgb(225, 190, 90):Lerp(rgb(200, 160, 70), crng:NextNumber()), Enum.Material.Grass)
				end
			elseif kind == 1 then -- zanahoria (solo asoman las hojas)
				W.block(f, "Zanahoria", Vector3.new(0.5, 0.35, 0.5), p, rgb(240, 130, 40))
				W.block(f, "Hoja", Vector3.new(0.6, 0.9, 0.2), p + Vector3.new(0, 0.35, 0), rgb(80, 170, 60), Enum.Material.Grass)
			elseif kind == 2 then -- calabaza
				if col % 2 ~= 0 then
					part(f, { Name = "Calabaza", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8),
						CFrame = CFrame.new(p + Vector3.new(0, 0.6, 0)), Color = rgb(240, 140, 40), Material = Enum.Material.SmoothPlastic })
					W.block(f, "Rabo", Vector3.new(0.2, 0.5, 0.2), p + Vector3.new(0, 1.4, 0), rgb(90, 120, 50))
				else
					W.block(f, "Hoja", Vector3.new(1.4, 0.3, 1.2), p, rgb(70, 150, 60), Enum.Material.Grass)
				end
			else -- col
				part(f, { Name = "Col", Shape = Enum.PartType.Ball, Size = Vector3.new(1.5, 1.2, 1.5),
					CFrame = CFrame.new(p + Vector3.new(0, 0.5, 0)), Color = rgb(140, 200, 110), Material = Enum.Material.Grass })
			end
		end
	end
	-- Espantapájaros (se balancea con el viento)
	do
		local sc = Instance.new("Model")
		sc.Name = "Espantapajaros"
		sc.Parent = f
		local b = Vector3.new(54, 0, -96)
		W.block(sc, "Palo", Vector3.new(0.4, 7, 0.4), b, rgb(110, 80, 50), Enum.Material.Wood)
		W.block(sc, "Travesano", Vector3.new(5, 0.35, 0.35), b + Vector3.new(0, 5, 0), rgb(110, 80, 50), Enum.Material.Wood)
		W.block(sc, "Camisa", Vector3.new(2.2, 2.4, 1), b + Vector3.new(0, 3.4, 0), rgb(70, 110, 170), Enum.Material.Fabric)
		W.block(sc, "Mangas", Vector3.new(4.6, 0.8, 0.8), b + Vector3.new(0, 4.8, 0), rgb(200, 70, 60), Enum.Material.Fabric)
		part(sc, { Name = "CabezaSaco", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6),
			CFrame = CFrame.new(b + Vector3.new(0, 6.6, 0)), Color = rgb(215, 190, 130), Material = Enum.Material.Fabric })
		W.block(sc, "Sombrero", Vector3.new(2.6, 0.2, 2.6), b + Vector3.new(0, 7.2, 0), rgb(200, 170, 90), Enum.Material.Grass)
		W.block(sc, "Copa", Vector3.new(1.3, 0.9, 1.3), b + Vector3.new(0, 7.4, 0), rgb(200, 170, 90), Enum.Material.Grass)
		for _, x in ipairs({ -2.5, 2.5 }) do
			W.block(sc, "Paja", Vector3.new(0.5, 0.6, 0.5), b + Vector3.new(x, 4.3, 0), HAY, Enum.Material.Grass)
		end
		anim(sc, { Balanceo = 3, VelBalanceo = 0.9, Pivote = windPivot(b) })
	end

	-- Pozo con tejadillo, manivela y cubo colgando que se balancea
	local well = Vector3.new(38, 0, -68)
	W.cyl(f, "Pozo", 3, 6, well, rgb(150, 150, 150), Enum.Material.Cobblestone)
	W.cyl(f, "AguaPozo", 2.6, 4.6, well, rgb(40, 100, 140), Enum.Material.Glass)
	for _, x in ipairs({ -2.6, 2.6 }) do
		W.block(f, "PostePozo", Vector3.new(0.5, 7.5, 0.5), well + Vector3.new(x, 0, 0), DARK_WOOD, Enum.Material.Wood)
	end
	for _, side in ipairs({ -1, 1 }) do
		part(f, { Name = "TejadoPozo", Size = Vector3.new(7, 0.3, 3.4), Color = rgb(150, 70, 50), Material = Enum.Material.WoodPlanks,
			CFrame = CFrame.new(well + Vector3.new(0, 8.3, side * 1.4)) * CFrame.Angles(side * math.rad(-32), 0, 0) })
	end
	part(f, { Name = "Rodillo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5.4, 0.6, 0.6),
		CFrame = CFrame.new(well + Vector3.new(0, 6.3, 0)), Color = DARK_WOOD, Material = Enum.Material.Wood })
	do
		local bucket = Instance.new("Model")
		bucket.Name = "Cubo"
		bucket.Parent = f
		W.block(bucket, "Cuerda", Vector3.new(0.1, 2.2, 0.1), well + Vector3.new(0.6, 4, 0), rgb(200, 180, 130))
		W.cyl(bucket, "Cubo", 1, 1, well + Vector3.new(0.6, 3.1, 0), rgb(120, 85, 50), Enum.Material.Wood)
		anim(bucket, { Balanceo = 6, VelBalanceo = 1.3, Pivote = CFrame.lookAt(well + Vector3.new(0.6, 6.3, 0),
			well + Vector3.new(0.6, 6.3, 1)) })
	end
	fireflies(f, well + Vector3.new(0, 3, 0), Vector3.new(16, 5, 16), 4)

	-- MOLINO de viento (gira siempre: es lo primero que se mueve al aparecer)
	do
		local mp = Vector3.new(-38, 0, -20)
		W.cyl(f, "TorreMolino", 16, 8, mp, rgb(235, 225, 205), Enum.Material.Plaster)
		W.cyl(f, "TorreMolino", 4, 6.5, mp + Vector3.new(0, 16, 0), rgb(235, 225, 205), Enum.Material.Plaster)
		part(f, { Name = "TejadoMolino", Shape = Enum.PartType.Ball, Size = Vector3.new(7.4, 7.4, 7.4),
			CFrame = CFrame.new(mp + Vector3.new(0, 20, 0)), Color = rgb(150, 60, 45), Material = Enum.Material.ClayRoofTiles })
		W.block(f, "PuertaMolino", Vector3.new(2.6, 4.5, 0.4), mp + Vector3.new(0, 0, 3.9), rgb(90, 60, 40), Enum.Material.WoodPlanks)
		for _, y in ipairs({ 7, 12 }) do
			local win = W.block(f, "VentanaMolino", Vector3.new(1.4, 1.6, 0.3), mp + Vector3.new(0, y, 3.95), rgb(255, 210, 140),
				Enum.Material.Neon)
			tag(win, "BombillaNoche")
		end
		pave(CFrame.new(mp), Vector3.new(10, 0, 10), Enum.Material.Ground)
		-- Las aspas miran a la plaza del spawn
		local spawnDir = (Vector3.new(s.X, 0, s.Z) - Vector3.new(mp.X, 0, mp.Z)).Unit
		local hub = mp + Vector3.new(0, 17.5, 0) + spawnDir * 4.2
		local hubCF = CFrame.lookAt(hub, hub + spawnDir)
		local blades = Instance.new("Model")
		blades.Name = "AspasMolino"
		blades.Parent = f
		part(blades, { Name = "Eje", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 1.4, 1.4),
			CFrame = hubCF * CFrame.Angles(0, math.rad(90), 0), Color = rgb(70, 60, 55), Material = Enum.Material.Wood })
		for k = 0, 3 do
			local rot = hubCF * CFrame.Angles(0, 0, k * math.pi / 2)
			part(blades, { Name = "Brazo", Size = Vector3.new(0.5, 11, 0.4), CFrame = rot * CFrame.new(0, 5.8, -0.4),
				Color = rgb(110, 80, 50), Material = Enum.Material.Wood })
			part(blades, { Name = "Vela", Size = Vector3.new(2.6, 8.5, 0.12), CFrame = rot * CFrame.new(1.5, 6.8, -0.45),
				Color = rgb(245, 238, 222), Material = Enum.Material.Fabric })
			for y = 3, 10, 2.3 do
				part(blades, { Name = "Listón", Size = Vector3.new(2.8, 0.18, 0.18), CFrame = rot * CFrame.new(1.5, y, -0.6),
					Color = rgb(110, 80, 50), Material = Enum.Material.Wood })
			end
		end
		anim(blades, { Girar = 0.55, Eje = hubCF })
	end

	-- Mariposas por el lobby y luciérnagas entre los árboles
	butterflies(f, s, 30, 7)
	butterflies(f, field + Vector3.new(0, 0, 14), 18, 4)
	-- (18 dic, reparto A) al noreste de la plaza, entre la tienda de lanzables y el templo, mirando al spawn.
	-- Antes en (-40, -71): ese sitio es ahora del Santuario Premium.
	buildRuleta(f, Vector3.new(42.65, 0, -48.25), s)
	lobbyExtras(f, s)
	fireflies(f, Vector3.new(-48, 3, -12), Vector3.new(18, 5, 14), 4)
	-- Flores alrededor de la plaza
	local rng = Random.new(7)
	local flowerColors = { rgb(255, 120, 160), rgb(255, 230, 90), rgb(180, 140, 255), rgb(255, 255, 255) }
	for _ = 1, 50 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(25.5, 31)
		local p = s + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local onPath = (math.abs(p.Z + 50) < 6 and p.X < s.X) or math.abs(p.Z + 28) < 6 or math.abs(p.X - s.X) < 6
		if not onPath then
			W.block(f, "Flor", Vector3.new(0.8, 0.8, 0.8), p, flowerColors[rng:NextInteger(1, 4)])
		end
	end
end

-- =====================================================================
-- 🏪 MERCADO: puestos con ProximityPrompt que abren las ventanas de compra + ranking global
-- =====================================================================
-- cf: centro del mostrador en el suelo, con su LookVector hacia los clientes.
local function stall(parent, name, title, cf, colorA, colorB, windowName, actionText, deco)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	-- En el marco t, +Z es hacia los clientes y -Z hacia el fondo del puesto (como en el resto de zonas)
	local t = tools(cf * CFrame.Angles(0, math.pi, 0))
	t.block(m, "Mostrador", Vector3.new(12, 3.5, 2.5), Vector3.zero, WOOD, Enum.Material.WoodPlanks)
	t.block(m, "Encimera", Vector3.new(12.6, 0.4, 3), Vector3.new(0, 3.5, 0), rgb(200, 160, 110), Enum.Material.Wood)
	for _, x in ipairs({ -6, 6 }) do
		for _, z in ipairs({ 1.2, -5 }) do
			t.block(m, "Poste", Vector3.new(0.7, 9.5, 0.7), Vector3.new(x, 0, z), DARK_WOOD, Enum.Material.Wood)
		end
	end
	t.block(m, "Fondo", Vector3.new(12, 13.5, 0.6), Vector3.new(0, 0, -5.3), DARK_WOOD:Lerp(rgb(255, 255, 255), 0.15),
		Enum.Material.WoodPlanks)
	t.block(m, "Estante", Vector3.new(11, 0.4, 1.6), Vector3.new(0, 5, -4.4), WOOD, Enum.Material.Wood)
	-- Toldo a rayas (más bajo por delante)
	for i = 0, 5 do
		t.part(m, { Name = "Toldo", Size = Vector3.new(2.1, 0.35, 8.6), Color = (i % 2 == 0) and colorA or colorB,
			Material = Enum.Material.Fabric, CFrame = CFrame.new(-5.25 + i * 2.1, 9.8, -1.6) * CFrame.Angles(math.rad(10), 0, 0) })
	end
	sign(m, title, t.at(0, 11.9, -4.9), Vector3.new(12, 2.6, 0.3), colorB, Color3.new(1, 1, 1))
	-- Tendero detrás del mostrador, mirando a los clientes
	person(tools(cf), m, Vector3.new(0, 0, 2.6), colorB, rgb(235, 200, 170), rgb(70, 50, 35), false, true)
	-- Farolillo colgado del toldo (se balancea y se enciende de noche) + luz suave siempre encendida bajo el toldo
	-- para que el tendero no quede en negro a contraluz (trampa verosímil: la "justifica" el farolillo)
	local lantern = Instance.new("Model")
	lantern.Name = "Farolillo"
	lantern.Parent = m
	t.block(lantern, "Cuerda", Vector3.new(0.08, 0.9, 0.08), Vector3.new(0, 8.25, 2.2), rgb(60, 50, 40))
	t.block(lantern, "TapaFarol", Vector3.new(0.9, 0.25, 0.9), Vector3.new(0, 8.0, 2.2), rgb(50, 45, 45), Enum.Material.Metal)
	local core = t.block(lantern, "Llama", Vector3.new(0.6, 0.8, 0.6), Vector3.new(0, 7.2, 2.2), WARM, Enum.Material.Neon)
	t.block(lantern, "BaseFarol", Vector3.new(0.9, 0.2, 0.9), Vector3.new(0, 7.0, 2.2), rgb(50, 45, 45), Enum.Material.Metal)
	tag(core, "BombillaNoche")
	nightLight("PointLight", core, { Color = WARM, Range = 16, Brightness = 1.4, Shadows = true }, true)
	anim(lantern, { Balanceo = 7, VelBalanceo = 1.4, Pivote = t.cf(CFrame.new(0, 8.7, 2.2) * CFrame.Angles(0, math.rad(90), 0)) })
	local fill = Instance.new("PointLight")
	fill.Color = rgb(255, 225, 190)
	fill.Range = 9
	fill.Brightness = 0.5
	fill.Parent = core
	-- Barriles y cajas a los lados del puesto
	t.cyl(m, "Barril", 2.6, 2.2, Vector3.new(-8, 0, -1), rgb(140, 95, 55), Enum.Material.WoodPlanks)
	t.cyl(m, "Aro", 0.25, 2.3, Vector3.new(-8, 0.6, -1), rgb(70, 70, 75), Enum.Material.Metal)
	t.cyl(m, "Aro", 0.25, 2.3, Vector3.new(-8, 1.9, -1), rgb(70, 70, 75), Enum.Material.Metal)
	t.block(m, "Caja", Vector3.new(2, 2, 2), Vector3.new(8, 0, -0.5), rgb(190, 150, 95), Enum.Material.WoodPlanks)
	t.block(m, "Caja", Vector3.new(1.6, 1.6, 1.6), Vector3.new(8.2, 2, -0.6), rgb(175, 135, 85), Enum.Material.WoodPlanks)
	-- Prompt delante del mostrador: el cliente abre la ventana correspondiente
	local spot = t.part(m, { Name = "Interaccion", Size = Vector3.new(4, 1, 1), CFrame = CFrame.new(0, 4.5, 1.8),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	prompt(spot, actionText, title, 12):SetAttribute("OpenWindow", windowName)
	if deco then
		deco(m, t)
	end
	return m
end

local function buildMercado(map)
	local f = Instance.new("Folder")
	f.Name = "Mercado"
	f.Parent = map
	local area = Config.Map.Areas.Mercado
	local c = Vector3.new(-100, 0, -60) -- centro de la plaza del mercado

	W.block(f, "Plaza", Vector3.new(76, 0.3, 90), c, rgb(178, 168, 152), Enum.Material.Cobblestone)
	pave(CFrame.new(c), Vector3.new(78, 0, 92), Enum.Material.Pavement)
	arch(f, "🏪 MERCADO", CFrame.new(area.center.X + area.size.X / 2, 0, -50) * CFrame.Angles(0, math.rad(90), 0),
		darker(COLOR.Mercado, 0.2))

	-- Fuente central
	W.cyl(f, "Fuente", 1.6, 16, c, rgb(160, 160, 170), Enum.Material.Marble)
	W.cyl(f, "AguaFuente", 1.7, 13.5, c, rgb(80, 160, 230), Enum.Material.Glass).Transparency = 0.25
	W.cyl(f, "Pilar", 6, 2, c, rgb(180, 180, 190), Enum.Material.Marble)
	local top = W.cyl(f, "Copa", 0.8, 6, c + Vector3.new(0, 6, 0), rgb(180, 180, 190), Enum.Material.Marble)
	local att = Instance.new("Attachment")
	att.Parent = top
	local water = Instance.new("ParticleEmitter")
	water.Rate = 40
	water.Lifetime = NumberRange.new(0.8, 1.1)
	water.Speed = NumberRange.new(8, 10)
	water.SpreadAngle = Vector2.new(25, 25)
	water.Acceleration = Vector3.new(0, -30, 0)
	water.Color = ColorSequence.new(rgb(190, 230, 255))
	water.Size = NumberSequence.new(0.5, 0.2)
	water.Transparency = NumberSequence.new(0.2, 0.8)
	water.EmissionDirection = Enum.NormalId.Right -- el cilindro está tumbado: su eje X es la vertical
	water.Texture = TEX_SPARK
	water.LightEmission = 0.3
	water.Parent = att
	-- Espuma donde cae el agua + luz bajo el agua de noche (la fuente es el foco de la plaza al anochecer)
	local pool = f:FindFirstChild("AguaFuente")
	emitter(attachment(pool, Vector3.new(0.9, 0, 0)), { Texture = TEX_SMOKE, Color = ColorSequence.new(rgb(235, 248, 255)),
		Size = NumberSequence.new(1, 3.5), Transparency = NumberSequence.new(0.55, 1), Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(80, 80), EmissionDirection = Enum.NormalId.Right, Rate = 14,
		RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360) })
	nightLight("PointLight", pool, { Color = rgb(120, 200, 255), Range = 14, Brightness = 2 })
	-- Banderines cruzando la plaza (de farola a farola), se mecen con el viento
	local function bunting(a, b, sag, colors)
		local n = math.floor((b - a).Magnitude / 2.2)
		local model = Instance.new("Model")
		model.Name = "Banderines"
		model.Parent = f
		local prev = a
		for k = 1, n do
			local u = k / (n + 1)
			local p = a:Lerp(b, u) - Vector3.new(0, sag * 4 * u * (1 - u), 0)
			local dir = (b - a).Unit
			local flagCF = CFrame.lookAt(p, p + dir) * CFrame.new(0, -0.65, 0)
			local col = colors[k % #colors + 1]
			local w, h = 1.3, 1.3
			local flag = Instance.new("Model")
			flag.Name = "Banderin"
			flag.Parent = model
			wedge(flag, { Name = "Tela", Size = Vector3.new(0.05, h, w / 2), Color = col, Material = Enum.Material.Fabric,
				CFrame = flagCF * CFrame.new(0, 0, w / 4) * CFrame.Angles(math.pi, 0, 0), CanCollide = false, CastShadow = false })
			wedge(flag, { Name = "Tela", Size = Vector3.new(0.05, h, w / 2), Color = col, Material = Enum.Material.Fabric,
				CFrame = flagCF * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, w / 4) * CFrame.Angles(math.pi, 0, 0),
				CanCollide = false, CastShadow = false })
			anim(flag, { Balanceo = 14, VelBalanceo = 1.6 + (k % 3) * 0.2, Pivote = CFrame.lookAt(p, p + dir) })
			local seg = p - prev
			part(model, { Name = "Cordel", Size = Vector3.new(0.06, 0.06, seg.Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p),
				Color = rgb(240, 235, 220), CanCollide = false, CastShadow = false })
			prev = p
		end
		local seg = b - prev
		part(model, { Name = "Cordel", Size = Vector3.new(0.06, 0.06, seg.Magnitude), CFrame = CFrame.lookAt((b + prev) / 2, b),
			Color = rgb(240, 235, 220), CanCollide = false, CastShadow = false })
	end
	local flags = { rgb(235, 70, 70), rgb(255, 200, 60), rgb(70, 150, 235), rgb(90, 200, 110), rgb(190, 120, 255) }
	bunting(Vector3.new(-66, 9.6, -104), Vector3.new(-134, 9.6, -16), 1.6, flags)
	bunting(Vector3.new(-134, 9.6, -104), Vector3.new(-66, 9.6, -16), 1.6, flags)
	butterflies(f, c, 28, 5)

	local function facingSquare(pos)
		return CFrame.lookAt(pos, Vector3.new(pos.X, 0, c.Z))
	end

	-- 🛒 Tienda de objetos lanzables (norte, derecha)
	stall(f, "Puesto_Tienda", "🛒 TIENDA", facingSquare(Vector3.new(-82, 0, -98)), rgb(255, 200, 60), rgb(230, 120, 30),
		"Tienda", "Comprar objetos", function(m, t)
			-- Se reparten en el mismo ancho del puesto aunque haya más objetos
			local n = #Config.Throwables
			local step = math.min(2, 8 / math.max(1, n - 1))
			local k = step / 2
			for i, th in ipairs(Config.Throwables) do
				t.part(m, { Name = "Producto", Shape = Enum.PartType.Ball, Size = Vector3.one * math.min(1.4, 1.4 * k), Color = th.color,
					CFrame = CFrame.new(-4 + (i - 1) * step, 6.1, -4.4) })
				t.part(m, { Name = "Producto", Size = Vector3.one * math.min(1.2, 1.2 * k), Color = th.color,
					CFrame = CFrame.new(-4.4 + (i - 1) * step * 1.1, 4.5, 0.3) })
			end
		end)
	-- 🔄 Altar de Rebirth (norte, izquierda)
	stall(f, "Puesto_Rebirth", "🔄 REBIRTH", facingSquare(Vector3.new(-118, 0, -98)), rgb(190, 120, 255), rgb(110, 60, 220),
		"Rebirth", "Hacer rebirth", function(m, t)
			local spin = Instance.new("Model")
			spin.Name = "Flotante"
			spin.Parent = m
			local crystal = t.part(spin, { Name = "CristalRebirth", Size = Vector3.new(1.8, 3.2, 1.8), Color = rgb(190, 120, 255),
				Material = Enum.Material.Neon, CFrame = CFrame.new(0, 7.4, -4.4) * CFrame.Angles(0, math.rad(45), 0) })
			for k = 0, 2 do -- tres esquirlas en órbita
				local a = k * math.pi * 2 / 3
				t.part(spin, { Name = "Esquirla", Size = Vector3.new(0.5, 0.9, 0.5), Color = rgb(220, 170, 255),
					Material = Enum.Material.Neon, CanCollide = false,
					CFrame = CFrame.new(math.cos(a) * 2.2, 7.4, -4.4 + math.sin(a) * 1.2) * CFrame.Angles(0.4, a, 0.3) })
			end
			local c0 = t.p(Vector3.new(0, 7.4, -4.4))
			anim(spin, { Girar = 1.2, Flotar = 0.3, Eje = CFrame.lookAt(c0, c0 + Vector3.yAxis, Vector3.xAxis) })
			local pl = Instance.new("PointLight")
			pl.Color = rgb(190, 120, 255)
			pl.Range = 16
			pl.Brightness = 1.6
			pl.Parent = crystal
			emitter(crystal, { Texture = TEX_SPARK, Color = ColorSequence.new(rgb(220, 170, 255)), LightEmission = 1,
				Size = NumberSequence.new(0.4, 0), Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(0.5, 1.5),
				SpreadAngle = Vector2.new(180, 180), Rate = 8, LightInfluence = 0 })
		end)
	-- 💎 Gamepasses: auto-entrenar y auto-lanzar (sur, derecha)
	stall(f, "Puesto_Auto", "💎 GAMEPASSES", facingSquare(Vector3.new(-82, 0, -22)), rgb(80, 220, 255), rgb(40, 120, 230),
		"Auto", "Ver gamepasses", function(m, t)
			for i = -1, 1 do
				local g = Instance.new("Model")
				g.Name = "Gema"
				g.Parent = m
				t.part(g, { Name = "Gema", Size = Vector3.new(1.2, 1.2, 1.2), Color = rgb(80, 220, 255), Material = Enum.Material.Neon,
					CFrame = CFrame.new(i * 3, 6.4, -4.4) * CFrame.Angles(math.rad(45), 0, math.rad(45)) })
				local gp = t.p(Vector3.new(i * 3, 6.4, -4.4))
				anim(g, { Girar = 1.5 + i * 0.3, Flotar = 0.2, Eje = CFrame.lookAt(gp, gp + Vector3.yAxis, Vector3.xAxis) })
			end
		end)
	-- 🌍 Mapa de biomas (sur, izquierda)
	stall(f, "Puesto_Biomas", "🌍 BIOMAS", facingSquare(Vector3.new(-118, 0, -22)), rgb(120, 220, 120), rgb(40, 150, 90),
		"Biomas", "Elegir bioma", function(m, t)
			t.cyl(m, "Soporte", 1.2, 0.5, Vector3.new(0, 5.4, -4.4), rgb(200, 170, 80))
			local globe = Instance.new("Model")
			globe.Name = "Globo"
			globe.Parent = m
			t.part(globe, { Name = "Globo", Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Color = rgb(70, 150, 230),
				CFrame = CFrame.new(0, 8.1, -4.4), Material = Enum.Material.Glass, Reflectance = 0.1 })
			-- "continentes": manchas verdes y arena sobre el océano
			local lrng = Random.new(3)
			for k = 1, 7 do
				local dir = Vector3.new(lrng:NextNumber(-1, 1), lrng:NextNumber(-0.7, 0.7), lrng:NextNumber(-1, 1)).Unit
				t.part(globe, { Name = "Tierra", Shape = Enum.PartType.Ball, Size = Vector3.one * lrng:NextNumber(0.9, 1.4),
					CFrame = CFrame.new(Vector3.new(0, 8.1, -4.4) + dir * 1.15), Color = (k % 3 == 0) and rgb(220, 200, 140)
						or rgb(80, 170, 80), CanCollide = false })
			end
			local gc = t.p(Vector3.new(0, 8.1, -4.4))
			local axis = (CFrame.Angles(0, 0, math.rad(23)) * CFrame.new(0, 1, 0)).Position
			anim(globe, { Girar = 0.6, Eje = CFrame.lookAt(gc, gc + axis, Vector3.xAxis) })
		end)

	-- 🏆 Ranking global: el panel (LeaderboardGlobal) lo crea GameServer en Config.Leaderboard.Pos; aquí va el marco.
	local lb = Config.Leaderboard
	local lbCF = CFrame.lookAt(Vector3.new(lb.Pos.X, 0, lb.Pos.Z), Vector3.new(lb.LookAt.X, 0, lb.LookAt.Z))
	for _, x in ipairs({ -8.5, 8.5 }) do
		W.block(f, "PosteRanking", Vector3.new(1.6, 22, 1.6), (lbCF * CFrame.new(x, 0, 0)).Position, rgb(60, 50, 70), Enum.Material.Wood)
	end
	sign(f, "🏆 RANKING GLOBAL 🏆", lbCF * CFrame.new(0, 23, 0), Vector3.new(19, 3.2, 0.6), rgb(200, 150, 30))
	-- Podio delante del ranking
	local podium = lbCF * CFrame.new(0, 0, -12)
	W.block(f, "Podio1", Vector3.new(4, 3, 4), podium.Position, rgb(255, 210, 60))
	W.block(f, "Podio2", Vector3.new(4, 2, 4), (podium * CFrame.new(4.2, 0, 0)).Position, rgb(200, 200, 210))
	W.block(f, "Podio3", Vector3.new(4, 1.2, 4), (podium * CFrame.new(-4.2, 0, 0)).Position, rgb(205, 130, 70))
	-- Brillo dorado sobre el primer puesto y focos que iluminan el ranking de noche
	local gold = f:FindFirstChild("Podio1")
	emitter(attachment(gold, Vector3.new(0, 1.6, 0)), { Texture = TEX_SPARK, Color = ColorSequence.new(rgb(255, 220, 90)),
		LightEmission = 1, Size = NumberSequence.new(0.5, 0), Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(40, 40), Rate = 6, EmissionDirection = Enum.NormalId.Top, LightInfluence = 0 })
	for _, x in ipairs({ -6, 6 }) do
		local hood = part(f, { Name = "FocoRanking", Size = Vector3.new(1.2, 0.8, 1.2), Color = rgb(40, 40, 45),
			Material = Enum.Material.Metal, CFrame = lbCF * CFrame.new(x, 21.2, -2.5) * CFrame.Angles(math.rad(-35), 0, 0) })
		nightLight("SpotLight", hood, { Color = rgb(255, 235, 200), Range = 26, Brightness = 2.5, Angle = 55,
			Face = Enum.NormalId.Bottom })
	end

	-- Farolas
	for _, p in ipairs({ Vector3.new(-66, 0, -104), Vector3.new(-66, 0, -16), Vector3.new(-134, 0, -104), Vector3.new(-134, 0, -16),
		Vector3.new(-100, 0, -72), Vector3.new(-100, 0, -48) }) do
		lamp(f, p)
	end
	teleportStone("Lobby", "🏠 Volver al lobby", Vector3.new(-66, 0.3, -36), COLOR.Lobby)
end

-- =====================================================================
-- 🏋️ ZONA DE ENTRENAMIENTO: plaza de entrada + 3 sub-zonas
-- =====================================================================
local function buildEntrenamientoPlaza(map)
	local f = Instance.new("Folder")
	f.Name = "Entrenamiento"
	f.Parent = map
	local area = Config.Map.Areas.Entrenamiento
	local west = area.center.X - area.size.X / 2

	arch(f, "🏋️ ZONA DE ENTRENAMIENTO", CFrame.new(west, 0, -28) * CFrame.Angles(0, math.rad(90), 0),
		darker(COLOR.Entrenamiento, 0.2), 22)
	-- Plaza central (entre el gimnasio, la cascada y la pista)
	W.block(f, "Plaza", Vector3.new(32, 0.3, 84), Vector3.new(81, 0, 0), rgb(200, 185, 150), Enum.Material.Sandstone)
	-- Trofeo gigante en el centro
	W.block(f, "Pedestal", Vector3.new(5, 3, 5), Vector3.new(81, 0, 0), rgb(150, 150, 160), Enum.Material.Marble)
	W.cyl(f, "PieTrofeo", 2.5, 1.2, Vector3.new(81, 3, 0), rgb(255, 200, 40), Enum.Material.Metal)
	pave(CFrame.new(81, 0, 0), Vector3.new(34, 0, 86), Enum.Material.Sand)
	-- La copa gira despacio sobre el pedestal (es el punto focal de la plaza: oro saturado sobre arena apagada)
	local cup = Instance.new("Model")
	cup.Name = "Trofeo"
	cup.Parent = f
	local bowl = part(cup, { Name = "CopaTrofeo", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 3.4, 3.4),
		CFrame = CFrame.new(81, 7, 0), Color = rgb(255, 200, 40), Material = Enum.Material.Metal, Reflectance = 0.25 })
	for _, x in ipairs({ -2.1, 2.1 }) do
		part(cup, { Name = "Asa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.6, 1.6),
			CFrame = CFrame.new(81 + x, 7.3, 0), Color = rgb(255, 200, 40), Material = Enum.Material.Metal, Reflectance = 0.25 })
	end
	part(cup, { Name = "Borde", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 3.6, 3.6),
		CFrame = CFrame.new(81, 8.6, 0) * VERTICAL, Color = rgb(255, 215, 80), Material = Enum.Material.Metal, Reflectance = 0.3 })
	anim(cup, { Girar = 0.35, Eje = CFrame.lookAt(Vector3.new(81, 7, 0), Vector3.new(81, 8, 0), Vector3.xAxis) })
	emitter(bowl, { Texture = TEX_SPARK, Color = ColorSequence.new(rgb(255, 230, 120)), LightEmission = 1,
		Size = NumberSequence.new(0.45, 0), Lifetime = NumberRange.new(0.8, 1.5), Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180), Rate = 7, LightInfluence = 0 })
	-- Foco desde lo alto de un mástil (de noche baña el trofeo)
	W.cyl(f, "MastilFoco", 14, 0.5, Vector3.new(81, 0, -10), rgb(60, 60, 66), Enum.Material.Metal)
	local hood = part(f, { Name = "FocoTrofeo", Size = Vector3.new(1.4, 1, 1.4), Color = rgb(40, 40, 45), Material = Enum.Material.Metal,
		CFrame = CFrame.lookAt(Vector3.new(81, 14.2, -10), Vector3.new(81, 6, 0)) * CFrame.Angles(math.rad(90), 0, 0) })
	nightLight("SpotLight", hood, { Color = rgb(255, 230, 190), Range = 22, Brightness = 3, Angle = 35, Face = Enum.NormalId.Bottom,
		Shadows = true })
	-- Banderas a los lados del arco de entrada, ondeando
	for _, dz in ipairs({ -14, 14 }) do
		local base = Vector3.new(west + 2, 0, -28 + dz)
		W.cyl(f, "Mastil", 16, 0.35, base, rgb(220, 220, 225), Enum.Material.Metal)
		local flag = Instance.new("Model")
		flag.Name = "Bandera"
		flag.Parent = f
		for k = 0, 3 do -- cuatro tiras: cada una oscila un poco más que la anterior (ondea)
			local strip = Instance.new("Model")
			strip.Name = "Tira"
			strip.Parent = flag
			part(strip, { Name = "Tela", Size = Vector3.new(1.2, 3, 0.08), Color = (k % 2 == 0) and COLOR.Entrenamiento or
				rgb(255, 245, 235), Material = Enum.Material.Fabric, CanCollide = false,
				CFrame = CFrame.new(base + Vector3.new(0.6 + k * 1.2, 14.2, 0)) })
			local pivot = base + Vector3.new(0, 14.2, 0)
			anim(strip, { Balanceo = 6 + k * 5, VelBalanceo = 2.2, Fase = k * 0.6,
				Pivote = CFrame.lookAt(pivot, pivot + Vector3.yAxis, Vector3.xAxis) })
		end
	end
	-- Poste de direcciones nada más entrar (lo lees mirando al este: el norte queda a tu izquierda)
	local post = Vector3.new(72, 0, -20)
	W.block(f, "PosteDirecciones", Vector3.new(1, 12, 1), post, DARK_WOOD, Enum.Material.Wood)
	local yaw90 = CFrame.Angles(0, math.rad(90), 0) -- la cara Front mira al oeste
	local Fr = Enum.NormalId.Front
	sign(f, { [Fr] = "◀ 💪 FUERZA" }, CFrame.new(post + Vector3.new(-0.4, 10.8, 0)) * yaw90, Vector3.new(10, 1.6, 0.3), rgb(200, 60, 50))
	sign(f, { [Fr] = "▲ 🛡️ DUREZA" }, CFrame.new(post + Vector3.new(-0.4, 8.9, 0)) * yaw90, Vector3.new(10, 1.6, 0.3), rgb(110, 70, 210))
	sign(f, { [Fr] = "⚡ AGILIDAD ▶" }, CFrame.new(post + Vector3.new(-0.4, 7, 0)) * yaw90, Vector3.new(10, 1.6, 0.3), rgb(30, 160, 130))
	-- Caminos de luces a cada sub-zona
	trail(f, "CaminoFuerza", Vector3.new(81, 0, -6), Vector3.new(87, 0, -46), 6, rgb(255, 90, 70))
	trail(f, "CaminoAgilidad", Vector3.new(81, 0, 6), Vector3.new(87, 0, 46), 6, rgb(40, 220, 160))
	trail(f, "CaminoDureza", Vector3.new(85, 0, 0), Vector3.new(99, 0, 0), 6, rgb(150, 100, 255))
	teleportStone("Lobby", "🏠 Volver al lobby", Vector3.new(70, 0.3, -38), COLOR.Lobby)
	for _, p in ipairs({ Vector3.new(67, 0, -8), Vector3.new(67, 0, 12), Vector3.new(95, 0, -40), Vector3.new(95, 0, 40) }) do
		lamp(f, p)
	end
end

-- 💪 Gimnasio (a la izquierda al entrar): parque de calistenia. Su entrada mira al sur (a la plaza).
-- =====================================================================
-- 🏋️ F2: EDIFICIO DEL GIMNASIO (rodea las máquinas de Fuerza sin moverlas)
-- Model "EdificioGimnasio" dentro de ZonaFuerza. Coordenadas del marco de la zona (+Z = entrada, -Z = fondo).
-- Paredes con ventanales, fachada con entrada amplia alineada con el camino, cartel GYM, tejado con lucernario,
-- neón azul y rojo, taquillas, mostrador, carteles motivacionales y pantallas.
-- =====================================================================
local function gymBuilding(f, t, sx, sz)
	local m = Instance.new("Model")
	m.Name = "EdificioGimnasio"
	m.Parent = f
	local WALL = rgb(236, 238, 244)
	local BASE = rgb(52, 56, 70)
	local STEELG = rgb(150, 156, 170)
	local RED = rgb(235, 60, 60)
	local BLUE = rgb(60, 150, 255)
	local GLASS = rgb(170, 210, 255)
	local X0, X1 = -sx / 2 + 3, sx / 2 - 3 -- paredes laterales
	local ZB, ZF = -sz / 2 + 3, sz / 2 - 3   -- fondo y fachada
	local H = 17                              -- altura de las paredes
	local DOOR_X, DOOR_W = -20, 20            -- entrada alineada con el camino que viene de la plaza

	-- Pared con zócalo, banda de ventanales con montantes y parte alta. a y b en el suelo (marco de la zona).
	local function wall(name, a, b, windows)
		local d = b - a
		local len = d.Magnitude
		local cf = CFrame.lookAt((a + b) / 2, (a + b) / 2 + d) * CFrame.Angles(0, math.rad(90), 0) -- X a lo largo
		local function seg(sname, y, h, color, mat, props)
			local p = t.part(m, { Name = sname, Size = Vector3.new(len, h, 1), CFrame = cf * CFrame.new(0, y + h / 2, 0), Color = color,
				Material = mat })
			for k, v in pairs(props or {}) do
				p[k] = v
			end
			return p
		end
		if windows then
			seg(name .. "Zocalo", 0, 4, BASE, Enum.Material.Concrete)
			seg(name .. "Cristal", 4, 8, GLASS, Enum.Material.Glass, { Transparency = 0.55, Size = Vector3.new(len, 8, 0.4) })
			seg(name .. "Alta", 12, H - 12, WALL, Enum.Material.Concrete)
			local n = math.max(2, math.floor(len / 7))
			for i = 0, n do
				t.part(m, { Name = "Montante", Size = Vector3.new(0.5, 8, 1.1), Color = STEELG, Material = Enum.Material.Metal,
					CFrame = cf * CFrame.new(-len / 2 + len * i / n, 8, 0) })
			end
		else
			seg(name, 0, H, WALL, Enum.Material.Concrete)
		end
		-- franja de neón arriba (azul por fuera)
		t.part(m, { Name = "NeonMuro", Size = Vector3.new(len, 0.5, 1.3), CFrame = cf * CFrame.new(0, H - 1.5, 0), Color = BLUE,
			Material = Enum.Material.Neon, CanCollide = false })
	end

	-- Laterales y fondo con ventanales
	wall("ParedOeste", Vector3.new(X0, 0, ZB), Vector3.new(X0, 0, ZF), true)
	wall("ParedEste", Vector3.new(X1, 0, ZB), Vector3.new(X1, 0, ZF), true)
	wall("ParedFondo", Vector3.new(X0, 0, ZB), Vector3.new(X1, 0, ZB), false)
	-- Fachada: dos tramos con ventanales y la entrada grande
	local dl, dr = DOOR_X - DOOR_W / 2, DOOR_X + DOOR_W / 2
	wall("FachadaIzq", Vector3.new(X0, 0, ZF), Vector3.new(dl, 0, ZF), true)
	wall("FachadaDer", Vector3.new(dr, 0, ZF), Vector3.new(X1, 0, ZF), true)
	-- Dintel sobre la entrada con el cartel GYM
	t.block(m, "Dintel", Vector3.new(DOOR_W, 4, 1.6), Vector3.new(DOOR_X, H - 4, ZF), BASE, Enum.Material.Metal)
	for _, x in ipairs({ dl, dr }) do
		t.block(m, "ColumnaEntrada", Vector3.new(1.6, H + 2, 1.6), Vector3.new(x, 0, ZF + 0.3), RED, Enum.Material.Metal)
		local foco = t.part(m, { Name = "FocoEntrada", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(x, H - 5, ZF + 1.3), Color = RED,
			Material = Enum.Material.Neon, CanCollide = false })
		nightLight("PointLight", foco, { Color = RED, Range = 16, Brightness = 1.4 })
	end
	local gymSign = sign(m, { [Enum.NormalId.Front] = "💪 GYM SLOP" }, t.cf(CFrame.new(DOOR_X, H + 4.2, ZF + 0.9) * CFrame.Angles(0, math.pi, 0)), Vector3.new(DOOR_W + 6, 5.2, 0.8),
		rgb(30, 32, 44), rgb(255, 255, 255))
	gymSign.Material = Enum.Material.Metal
	t.part(m, { Name = "NeonCartel", Size = Vector3.new(DOOR_W + 6.6, 0.35, 0.5), CFrame = CFrame.new(DOOR_X, H + 7, ZF + 1.2), Color = RED,
		Material = Enum.Material.Neon, CanCollide = false })
	t.part(m, { Name = "NeonCartel", Size = Vector3.new(DOOR_W + 6.6, 0.35, 0.5), CFrame = CFrame.new(DOOR_X, H + 1.4, ZF + 1.2), Color = BLUE,
		Material = Enum.Material.Neon, CanCollide = false })
	-- Felpudo y escalón de entrada
	t.block(m, "Felpudo", Vector3.new(DOOR_W - 4, 0.15, 5), Vector3.new(DOOR_X, 0.4, ZF + 3), RED, Enum.Material.Carpet, { CanCollide = false })

	-- Tejado plano con alero y lucernario central de cristal (deja ver el cielo desde dentro)
	local rw, rd = X1 - X0 + 3, ZF - ZB + 3
	local cx, cz = (X0 + X1) / 2, (ZB + ZF) / 2
	for _, side in ipairs({ -1, 1 }) do
		t.block(m, "Cubierta", Vector3.new(rw, 1, rd / 2 - 6), Vector3.new(cx, H, cz + side * (rd / 4 + 3)), rgb(200, 204, 214),
			Enum.Material.DiamondPlate)
	end
	t.block(m, "Lucernario", Vector3.new(rw - 6, 0.4, 12), Vector3.new(cx, H + 0.3, cz), GLASS, Enum.Material.Glass,
		{ Transparency = 0.5, CanCollide = false })
	for x = X0 + 4, X1 - 4, 8 do
		t.block(m, "VigaLucernario", Vector3.new(0.6, 0.8, 12), Vector3.new(x, H + 0.1, cz), STEELG, Enum.Material.Metal)
	end
	t.block(m, "Alero", Vector3.new(rw + 1, 1.2, 1.2), Vector3.new(cx, H + 0.8, ZF + 1.8), RED, Enum.Material.Metal)
	-- Apartado 20.4: el tejado se veía como una losa gris lisa desde arriba. Pretil de color alrededor (rojo delante y
	-- detrás, azul a los lados), máquinas de aire acondicionado, placas solares y "GYM" pintado en el tejado.
	for _, side in ipairs({ -1, 1 }) do
		t.block(m, "Pretil", Vector3.new(rw, 1.4, 0.8), Vector3.new(cx, H + 1, cz + side * (rd / 2 - 0.4)), side > 0 and RED or BLUE, Enum.Material.Metal)
		t.block(m, "Pretil", Vector3.new(0.8, 1.4, rd), Vector3.new(cx + side * (rw / 2 - 0.4), H + 1, cz), BLUE, Enum.Material.Metal)
	end
	for k, x in ipairs({ X0 + 7, X0 + 15, X1 - 15 }) do
		local z = cz - (rd / 4 + 3)
		t.block(m, "AireAcondicionado", Vector3.new(5, 2.6, 4), Vector3.new(x, H + 0.5, z), rgb(215, 220, 228), Enum.Material.Metal)
		t.cyl(m, "Ventilador", 0.3, 3.2, Vector3.new(x, H + 3.1, z), rgb(70, 74, 86), Enum.Material.Metal)
		t.block(m, "Rejilla", Vector3.new(4.4, 1.6, 0.2), Vector3.new(x, H + 1, z + 2.05), rgb(120, 126, 140), Enum.Material.DiamondPlate)
	end
	for k = 0, 3 do
		local x = X1 - 32 + k * 6.5
		local p = t.part(m, { Name = "PlacaSolar", Size = Vector3.new(5.6, 0.3, 4), Color = rgb(40, 60, 120), Material = Enum.Material.Glass,
			CFrame = CFrame.new(x, H + 1.6, cz - (rd / 4 + 3)) * CFrame.Angles(math.rad(-20), 0, 0) })
		p.Reflectance = 0.15
		t.block(m, "PataPlaca", Vector3.new(0.3, 1.2, 0.3), Vector3.new(x, H + 0.5, cz - (rd / 4 + 3) + 1.2), STEELG, Enum.Material.Metal)
	end
	do -- letras GYM pintadas en la mitad delantera del tejado
		local pintura = t.block(m, "PinturaTejado", Vector3.new(30, 0.05, 11), Vector3.new(cx + 8, H + 1.02, cz + (rd / 4 + 3)), BASE,
			Enum.Material.SmoothPlastic, { CanCollide = false })
		pintura.CFrame = pintura.CFrame * CFrame.Angles(0, math.pi, 0) -- que se lea desde la plaza
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 8
		sg.LightInfluence = 1
		local tl = Instance.new("TextLabel")
		-- en la cara de arriba el lienzo queda de 11x30 studs: la etiqueta se gira para leerse a lo largo
		tl.AnchorPoint = Vector2.new(0.5, 0.5)
		tl.Position = UDim2.fromScale(0.5, 0.5)
		tl.Size = UDim2.fromOffset(30 * 8, 11 * 8)
		tl.Rotation = -90
		tl.BackgroundTransparency = 1
		tl.Text = "💪 GYM"
		tl.Font = Enum.Font.FredokaOne
		tl.TextScaled = true
		tl.TextColor3 = rgb(255, 255, 255)
		tl.TextStrokeTransparency = 0
		tl.TextStrokeColor3 = RED
		tl.Parent = sg
		sg.Parent = pintura
	end

	-- Lámparas industriales colgadas del techo (luz blanca fría)
	for x = X0 + 10, X1 - 10, 18 do
		for _, z in ipairs({ ZB + 12, ZF - 14 }) do
			t.block(m, "Cable", Vector3.new(0.15, 3, 0.15), Vector3.new(x, H - 3, z), BASE, Enum.Material.Metal)
			local lampara = t.part(m, { Name = "Lampara", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 3, 3),
				CFrame = CFrame.new(x, H - 3.3, z) * VERTICAL, Color = rgb(245, 248, 255), Material = Enum.Material.Neon, CanCollide = false })
			local luz = Instance.new("PointLight") -- luz de interior: siempre encendida
			luz.Color = rgb(235, 242, 255)
			luz.Range = 30
			luz.Brightness = 2.2
			luz.Shadows = false
			luz.Parent = lampara
		end
	end

	-- Taquillas en la pared oeste (por dentro)
	for i = 0, 7 do
		local z = ZF - 8 - i * 2.4
		local col = (i % 2 == 0) and BLUE or rgb(40, 110, 220)
		t.block(m, "Taquilla", Vector3.new(1.6, 7, 2.2), Vector3.new(X0 + 1.4, 0, z), col, Enum.Material.Metal)
		t.block(m, "Rejilla", Vector3.new(0.1, 0.8, 1.4), Vector3.new(X0 + 2.25, 5.6, z), BASE, Enum.Material.Metal)
		t.block(m, "Tirador", Vector3.new(0.15, 0.6, 0.15), Vector3.new(X0 + 2.3, 3.4, z + 0.7), STEELG, Enum.Material.Metal)
	end
	t.block(m, "BancoVestuario", Vector3.new(2, 1.5, 14), Vector3.new(X0 + 5.5, 0, ZF - 16.5), rgb(160, 110, 70), Enum.Material.WoodPlanks)

	-- Mostrador de recepción junto a la entrada (lado este)
	local deskX, deskZ = DOOR_X + DOOR_W / 2 + 9, ZF - 7
	t.block(m, "Mostrador", Vector3.new(12, 3.6, 2.6), Vector3.new(deskX, 0, deskZ), rgb(40, 44, 58), Enum.Material.SmoothPlastic)
	t.block(m, "EncimeraMostrador", Vector3.new(12.6, 0.4, 3.2), Vector3.new(deskX, 3.6, deskZ), rgb(245, 245, 250), Enum.Material.Marble)
	t.block(m, "NeonMostrador", Vector3.new(12, 0.3, 0.2), Vector3.new(deskX, 1.8, deskZ + 1.35), RED, Enum.Material.Neon, { CanCollide = false })
	sign(m, { [Enum.NormalId.Front] = "RECEPCIÓN" }, t.cf(CFrame.new(deskX, 2.2, deskZ + 1.4) * CFrame.Angles(0, math.pi, 0)), Vector3.new(6, 1.2, 0.1), rgb(40, 44, 58), rgb(255, 255, 255))
	t.block(m, "Monitor", Vector3.new(1.8, 1.2, 0.2), Vector3.new(deskX - 3, 4, deskZ - 0.4), BASE, Enum.Material.Metal)
	t.block(m, "Batidos", Vector3.new(0.6, 1, 0.6), Vector3.new(deskX + 3, 4, deskZ), rgb(255, 120, 200), Enum.Material.Glass, { Transparency = 0.2 })

	-- Carteles motivacionales y pantallas en la pared del fondo (por dentro, mirando a la entrada)
	local posters = {
		{ "💪 ¡SIN DOLOR NO HAY GLORIA!", RED },
		{ "🏆 ENTRENA · LANZA · GANA", BLUE },
		{ "⚡ ¡UNA REPETICIÓN MÁS!", rgb(255, 170, 40) },
	}
	for i, pdata in ipairs(posters) do
		local x = X0 + (X1 - X0) * (i / (#posters + 1))
		sign(m, { [Enum.NormalId.Front] = pdata[1] }, t.cf(CFrame.new(x, 11.5, ZB + 0.8) * CFrame.Angles(0, math.pi, 0)), Vector3.new(14, 3, 0.3), pdata[2], rgb(255, 255, 255))
	end
	for i, txt in ipairs({ "FUERZA\n📈 ENTRENA EN LAS MÁQUINAS", "MEJORA TU MINERAL\n⛏️ HIERRO → DIAMANTE" }) do
		local x = (i == 1) and (X0 + 14) or (X1 - 14)
		t.block(m, "MarcoPantalla", Vector3.new(11, 6.6, 0.5), Vector3.new(x, 2.6, ZB + 0.9), BASE, Enum.Material.Metal)
		local screen = t.part(m, { Name = "Pantalla", Size = Vector3.new(10, 5.6, 0.2), CFrame = CFrame.new(x, 5.9, ZB + 1.25), Color = rgb(10, 20, 40),
			Material = Enum.Material.Glass })
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 30
		sg.LightInfluence = 0
		sg.Parent = screen
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundColor3 = rgb(10, 20, 45)
		l.TextColor3 = rgb(120, 220, 255)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = txt
		l.Parent = sg
		local stroke = Instance.new("UIStroke")
		stroke.Color = BLUE
		stroke.Thickness = 4
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = l
	end

	-- Rack de discos de colores junto a la pared este
	for i = 0, 3 do
		local z = ZB + 8 + i * 4
		t.block(m, "SoporteDiscos", Vector3.new(0.5, 4, 0.5), Vector3.new(X1 - 2.5, 0, z), STEELG, Enum.Material.Metal)
		for k, c in ipairs({ RED, BLUE, rgb(255, 200, 50), rgb(60, 200, 110) }) do
			t.part(m, { Name = "DiscoPared", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 3.4 - k * 0.4, 3.4 - k * 0.4),
				CFrame = CFrame.new(X1 - 2.5 + (k - 2.5) * 0.45, 2.2, z), Color = (k == i + 1) and c or BASE, Material = Enum.Material.SmoothPlastic })
		end
	end
	return m
end

local function buildFuerza(map)
	local z = Config.Zones.Fuerza
	local f = Instance.new("Folder")
	f.Name = "ZonaFuerza"
	f.Parent = map
	local t = tools(CFrame.new(z.center))
	local sx, sz = z.size.X, z.size.Z
	t.block(f, "Suelo", Vector3.new(sx, 0.4, sz), Vector3.zero, rgb(92, 96, 112), Enum.Material.Rubber) -- F2: algo más claro (antes 60, 60, 70)
	pave(t.cf(CFrame.new()), Vector3.new(sx + 2, 0, sz + 2), Enum.Material.Pavement)
	-- Torres de focos de estadio a los lados del fondo (de noche se puede seguir entrenando)
	for _, x in ipairs({ -sx / 2 + 2, sx / 2 - 2 }) do
		t.block(f, "TorreFocos", Vector3.new(0.8, 18, 0.8), Vector3.new(x, 0, -sz / 2 + 2), rgb(60, 60, 66), Enum.Material.Metal)
		local panel = t.part(f, { Name = "Focos", Size = Vector3.new(3.4, 2, 0.6), Color = rgb(235, 240, 255),
			Material = Enum.Material.Neon, CFrame = CFrame.new(x, 18, -sz / 2 + 2.4) * CFrame.Angles(math.rad(30), 0, 0) })
		tag(panel, "BombillaNoche")
		nightLight("SpotLight", panel, { Color = rgb(235, 240, 255), Range = 48, Brightness = 2.2, Angle = 70,
			Face = Enum.NormalId.Back })
	end
	t.block(f, "Borde", Vector3.new(sx + 1, 0.5, 1), Vector3.new(0, 0, sz / 2), rgb(230, 80, 60), Enum.Material.Neon)
	-- F2: el arco de madera "GIMNASIO DE LA GRANJA" lo sustituye la fachada con el cartel GYM SLOP (gymBuilding)

	local steel = rgb(150, 155, 165)
	-- Barras de dominadas (x2)
	for i, dx in ipairs({ -26, -14 }) do
		local base = Vector3.new(dx, 0, -18)
		local m = equipment("Fuerza_Dominadas" .. i, "Fuerza", "Barra de dominadas", "climb", "bob",
			t.at(base.X, 5.8, base.Z), "Hacer dominadas")
		t.block(m, "Poste", Vector3.new(0.8, 10, 0.8), base + Vector3.new(-3.5, 0, 0), steel, Enum.Material.Metal)
		t.block(m, "Poste", Vector3.new(0.8, 10, 0.8), base + Vector3.new(3.5, 0, 0), steel, Enum.Material.Metal)
		t.part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7.8, 0.5, 0.5),
			CFrame = CFrame.new(base + Vector3.new(0, 9.6, 0)), Color = rgb(80, 80, 90), Material = Enum.Material.Metal })
	end
	-- Bancas de press (x2): tumbado boca arriba, cabeza hacia +Z. La pose y la barra las anima el cliente (PosesMaquinas)
	for i, dx in ipairs({ 2, 13 }) do
		local base = Vector3.new(dx, 0, -18)
		local m = equipment(i == 1 and "Fuerza_PressBanca" or ("Fuerza_PressBanca" .. i), "Fuerza", "Banca de press", "pose", "banca",
			t.cf(CFrame.new(base + Vector3.new(0, 2.4, 0)) * CFrame.Angles(math.rad(90), 0, 0)), "Hacer press de banca")
		t.block(m, "Banco", Vector3.new(2.4, 1.6, 6.5), base, rgb(40, 40, 50), Enum.Material.Leather)
		t.part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 0.35, 0.35),
			CFrame = CFrame.new(base + Vector3.new(0, 4.4, 1.2)), Color = steel, Material = Enum.Material.Metal })
	end
	-- Neumático gigante de tractor (muy de granja)
	do
		local base = Vector3.new(20, 0, -6)
		local m = equipment("Fuerza_Neumatico", "Fuerza", "Neumático de tractor", "climb", "tire",
			t.lookAt(base + Vector3.new(0, 3, 7), base + Vector3.new(0, 3, 0)), "Voltear neumático")
		t.part(m, { Name = "Neumatico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 9, 9),
			CFrame = CFrame.new(base + Vector3.new(0, 1.3, 0)) * VERTICAL, Color = rgb(25, 25, 28), Material = Enum.Material.Rubber })
	end
	-- Decoración: rack de mancuernas, discos y balas de heno
	t.block(f, "Rack", Vector3.new(8, 2.5, 2), Vector3.new(-22, 0, 10), rgb(40, 40, 50), Enum.Material.DiamondPlate)
	for i = -3, 3, 2 do
		t.part(f, { Name = "Mancuerna", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.9, 0.9),
			CFrame = CFrame.new(-22 + i, 2.9, 10), Color = rgb(30, 30, 35) })
	end
	t.cyl(f, "Disco", 0.5, 3, Vector3.new(-8, 0.4, 14), rgb(30, 30, 35))
	t.cyl(f, "Disco", 0.5, 3, Vector3.new(-8, 0.9, 14), rgb(200, 50, 50))
	for i, p in ipairs({ Vector3.new(32, 0, -28), Vector3.new(28, 0, -28), Vector3.new(30, 3, -28) }) do
		t.block(f, "Heno" .. i, Vector3.new(4, 3, 3), p, HAY, Enum.Material.Grass)
	end
	gymBuilding(f, t, sx, sz) -- F2: edificio del gimnasio alrededor de las máquinas
end

-- ⚡ Pista de agilidad (a la derecha al entrar). Girada 180º: su entrada mira al norte (a la plaza).
-- =====================================================================
-- 🏃 F3: PARQUE DE RESISTENCIA (alrededor de la pista de agilidad, sin mover sus aparatos)
-- Pista de atletismo roja de 3 calles alrededor del césped, rocódromo, plataformas con escaleras y barras de equilibrio,
-- zona de descanso con fuente de agua y sombrilla, señales deportivas y vegetación. Colores: verde, rojo, azul y amarillo.
-- =====================================================================
local function sportsPark(f, t, sx, sz)
	local m = Instance.new("Model")
	m.Name = "ParqueResistencia"
	m.Parent = f
	local TRACK = rgb(200, 70, 55)
	local LINE = rgb(250, 250, 250)
	local BLUE = rgb(50, 120, 230)
	local YELLOW = rgb(255, 205, 40)
	local GREEN = rgb(70, 175, 85)
	local hx, hz = sx / 2 - 4.5, sz / 2 - 4.5 -- eje de la pista (a 4,5 del borde)
	local W3 = 7                            -- ancho de la pista (3 calles)

	-- Pista: cuatro rectas + esquinas cuadradas, con líneas de calle
	local function strip(name, size, pos, color, mat)
		return t.block(m, name, size, pos, color, mat or Enum.Material.Rubber, { CanCollide = false })
	end
	strip("Pista", Vector3.new(W3, 0.1, hz * 2 + W3), Vector3.new(-hx, 0.4, 0), TRACK)
	strip("Pista", Vector3.new(W3, 0.1, hz * 2 + W3), Vector3.new(hx, 0.4, 0), TRACK)
	strip("Pista", Vector3.new(hx * 2 - W3, 0.1, W3), Vector3.new(0, 0.4, -hz), TRACK)
	strip("Pista", Vector3.new(hx * 2 - W3, 0.1, W3), Vector3.new(0, 0.4, hz), TRACK)
	for k = -1, 1, 2 do
		local off = k * W3 / 6
		strip("LineaCalle", Vector3.new(0.18, 0.12, hz * 2 + W3), Vector3.new(-hx + off, 0.42, 0), LINE, Enum.Material.SmoothPlastic)
		strip("LineaCalle", Vector3.new(0.18, 0.12, hz * 2 + W3), Vector3.new(hx + off, 0.42, 0), LINE, Enum.Material.SmoothPlastic)
		strip("LineaCalle", Vector3.new(hx * 2 - W3, 0.12, 0.18), Vector3.new(0, 0.42, -hz + off), LINE, Enum.Material.SmoothPlastic)
		strip("LineaCalle", Vector3.new(hx * 2 - W3, 0.12, 0.18), Vector3.new(0, 0.42, hz + off), LINE, Enum.Material.SmoothPlastic)
	end
	-- Línea de salida a cuadros y números de calle
	for i = 0, 6 do
		strip("Salida", Vector3.new(W3 / 7, 0.13, 0.9), Vector3.new(hx - W3 / 2 + W3 / 14 + i * W3 / 7, 0.43, 6), (i % 2 == 0) and LINE or rgb(30, 30, 35),
			Enum.Material.SmoothPlastic)
	end
	for lane = 1, 3 do
		local p = t.block(m, "NumeroCalle", Vector3.new(2, 0.14, 2), Vector3.new(hx - W3 / 2 + W3 / 6 + (lane - 1) * W3 / 3, 0.43, 9), TRACK,
			Enum.Material.Rubber, { CanCollide = false })
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 40
		sg.Parent = p
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Text = tostring(lane)
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = LINE
		l.Parent = sg
	end

	-- Rocódromo (fondo izquierda): panel inclinado con presas de colores
	do
		local base = Vector3.new(-26, 0, -27)
		t.block(m, "PieRocodromo", Vector3.new(14, 1, 3), base + Vector3.new(0, 0, 1.5), rgb(60, 64, 80), Enum.Material.Concrete)
		local panel = t.part(m, { Name = "Rocodromo", Size = Vector3.new(14, 14, 1), Color = BLUE, Material = Enum.Material.Wood,
			CFrame = CFrame.new(base + Vector3.new(0, 7.4, 0)) * CFrame.Angles(math.rad(8), 0, 0) })
		local rng = Random.new(5)
		local holds = { YELLOW, rgb(235, 70, 70), GREEN, rgb(255, 140, 40), rgb(190, 90, 230) }
		for i = 1, 26 do
			local hp = panel.CFrame * CFrame.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), 0.7)
			part(m, { Name = "Presa", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.7, 0.7) * rng:NextNumber(0.8, 1.4), CFrame = hp,
				Color = holds[i % #holds + 1], Material = Enum.Material.SmoothPlastic })
		end
		t.block(m, "Colchoneta", Vector3.new(14, 1, 3), base + Vector3.new(0, 0.4, 3.5), BLUE, Enum.Material.Fabric)
		sign(m, { [Enum.NormalId.Front] = "🧗 ROCÓDROMO", [Enum.NormalId.Back] = "🧗 ROCÓDROMO" },
			t.cf(CFrame.new(base + Vector3.new(0, 15.6, -0.8)) * CFrame.Angles(0, math.pi, 0)), Vector3.new(10, 2, 0.4), YELLOW, rgb(40, 40, 50))
	end

	-- Plataformas a dos alturas con escaleras y barra de equilibrio entre ellas (fondo derecha)
	do
		local function platform(pos, h, color)
			t.block(m, "Plataforma", Vector3.new(6, h, 6), pos, color, Enum.Material.SmoothPlastic)
			t.block(m, "BordePlataforma", Vector3.new(6.4, 0.4, 6.4), pos + Vector3.new(0, h, 0), YELLOW, Enum.Material.SmoothPlastic)
			-- escalera hacia la entrada (+Z)
			local steps = math.floor(h / 1)
			for s = 1, steps do
				t.block(m, "Escalon", Vector3.new(4, s * 1, 1.2), pos + Vector3.new(0, 0, 3 + (steps - s) * 1.2 + 0.6), rgb(230, 232, 238),
					Enum.Material.Concrete)
			end
		end
		platform(Vector3.new(18, 0, -25), 4, GREEN)
		platform(Vector3.new(28, 0, -25), 6, rgb(235, 70, 70))
		local a = t.p(Vector3.new(21, 4.4, -25))
		local b = t.p(Vector3.new(25, 6.4, -25))
		part(m, { Name = "BarraEquilibrio", Size = Vector3.new(0.9, 0.5, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b),
			Color = rgb(255, 205, 40), Material = Enum.Material.Wood })
	end

	-- Zona de descanso: bancos, fuente de agua y sombrilla
	do
		local c = Vector3.new(26, 0, 0)
		t.block(m, "SueloDescanso", Vector3.new(12, 0.15, 10), c + Vector3.new(0, 0.4, 0), rgb(205, 200, 190), Enum.Material.Slate,
			{ CanCollide = false })
		for _, dz in ipairs({ -3.2, 3.2 }) do
			t.block(m, "BancoDescanso", Vector3.new(5, 0.4, 1.4), c + Vector3.new(-2.5, 1.4, dz), rgb(150, 100, 60), Enum.Material.WoodPlanks)
			t.block(m, "PataBanco", Vector3.new(4.2, 1.4, 0.4), c + Vector3.new(-2.5, 0, dz), rgb(55, 52, 60), Enum.Material.Metal)
		end
		t.cyl(m, "PieFuente", 3, 1, c + Vector3.new(3.5, 0.4, 0), rgb(200, 205, 215))
		t.block(m, "PilaFuente", Vector3.new(1.8, 0.5, 1.4), c + Vector3.new(3.5, 3.4, 0), rgb(200, 205, 215), Enum.Material.Metal)
		t.block(m, "Agua", Vector3.new(1.4, 0.1, 1), c + Vector3.new(3.5, 3.85, 0), rgb(90, 180, 255), Enum.Material.Glass, { Transparency = 0.3 })
		t.cyl(m, "MastilSombrilla", 8, 0.35, c + Vector3.new(-2.5, 0.4, 0), rgb(240, 240, 240))
		for k = 0, 7 do
			local ang = k * math.pi / 4
			t.part(m, { Name = "Sombrilla", Size = Vector3.new(3.4, 0.2, 2.8),
				CFrame = CFrame.new(c + Vector3.new(-2.5, 8.2, 0)) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -1.6) * CFrame.Angles(math.rad(-18), 0, 0),
				Color = (k % 2 == 0) and YELLOW or BLUE, Material = Enum.Material.Fabric, CanCollide = false })
		end
		sign(m, { [Enum.NormalId.Front] = "💧 DESCANSO", [Enum.NormalId.Back] = "💧 DESCANSO" },
			t.cf(CFrame.new(c + Vector3.new(0, 3, -5.4))), Vector3.new(6, 1.4, 0.3), GREEN, rgb(255, 255, 255))
	end

	-- Gran señal del parque junto a la entrada (dos postes y panel)
	for _, x in ipairs({ 2, 14 }) do
		t.block(m, "PosteParque", Vector3.new(0.8, 9, 0.8), Vector3.new(x, 0, sz / 2 - 9), rgb(55, 52, 60), Enum.Material.Metal)
	end
	sign(m, { [Enum.NormalId.Front] = "⚡ PARQUE DE RESISTENCIA", [Enum.NormalId.Back] = "⚡ PARQUE DE RESISTENCIA" },
		t.at(8, 8, sz / 2 - 9), Vector3.new(14, 2.6, 0.5), GREEN, rgb(255, 255, 255))

	-- Vegetación: setos bajos y árboles dentro del parque (sin tocar la pista)
	local rng = Random.new(77)
	for i, p in ipairs({ Vector3.new(-30, 0, 0), Vector3.new(-30, 0, -12), Vector3.new(30, 0, 14), Vector3.new(-6, 0, -24) }) do
		tree(m, t.p(p), rng, 300 + i)
	end
	for _, p in ipairs({ Vector3.new(-12, 0, 26), Vector3.new(26, 0, 26) }) do
		t.block(m, "SetoParque", Vector3.new(10, 2, 2), p, HEDGE, Enum.Material.LeafyGrass)
		for k = -4, 4, 2 do
			part(m, { Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = CFrame.new(t.p(p + Vector3.new(k, 2.3, 0))),
				Color = (k % 4 == 0) and YELLOW or rgb(235, 70, 70), CanCollide = false })
		end
	end
	return m
end

local function buildAgilidad(map)
	local z = Config.Zones.Agilidad
	local f = Instance.new("Folder")
	f.Name = "ZonaAgilidad"
	f.Parent = map
	local t = tools(CFrame.new(z.center) * CFrame.Angles(0, math.pi, 0))
	local sx, sz = z.size.X, z.size.Z
	t.block(f, "Suelo", Vector3.new(sx, 0.4, sz), Vector3.zero, rgb(96, 170, 82), Enum.Material.Grass) -- F3: césped (antes turquesa)
	pave(t.cf(CFrame.new()), Vector3.new(sx + 2, 0, sz + 2), Enum.Material.Pavement)
	for _, x in ipairs({ -sx / 2 + 2, sx / 2 - 2 }) do
		t.block(f, "TorreFocos", Vector3.new(0.8, 18, 0.8), Vector3.new(x, 0, -sz / 2 + 2), rgb(60, 60, 66), Enum.Material.Metal)
		local panel = t.part(f, { Name = "Focos", Size = Vector3.new(3.4, 2, 0.6), Color = rgb(235, 240, 255),
			Material = Enum.Material.Neon, CFrame = CFrame.new(x, 18, -sz / 2 + 2.4) * CFrame.Angles(math.rad(30), 0, 0) })
		tag(panel, "BombillaNoche")
		nightLight("SpotLight", panel, { Color = rgb(235, 240, 255), Range = 48, Brightness = 2.2, Angle = 70,
			Face = Enum.NormalId.Back })
	end
	t.block(f, "Borde", Vector3.new(sx + 1, 0.5, 1), Vector3.new(0, 0, sz / 2), rgb(40, 220, 160), Enum.Material.Neon)
	arch(f, "⚡ PISTA DE AGILIDAD", t.at(20, 0, sz / 2), rgb(30, 180, 140), 18)

	-- Cintas de correr (x2), mirando al fondo
	for i, dx in ipairs({ -24, -14 }) do
		local base = Vector3.new(dx, 0, -18)
		local m = equipment("Agilidad_Cinta" .. i, "Agilidad", "Cinta de correr", "run", "cinta",
			t.lookAt(base + Vector3.new(0, 4.4, 0.5), base + Vector3.new(0, 4.4, -5)), "Correr en la cinta")
		t.block(m, "Base", Vector3.new(4, 1, 8), base, rgb(50, 50, 60))
		t.block(m, "Cinta", Vector3.new(3, 0.2, 7), base + Vector3.new(0, 1, 0), rgb(20, 20, 25), Enum.Material.Rubber)
		t.block(m, "Columna", Vector3.new(0.5, 4.5, 0.5), base + Vector3.new(-1.7, 1, -3.6), rgb(170, 175, 185), Enum.Material.Metal)
		t.block(m, "Columna", Vector3.new(0.5, 4.5, 0.5), base + Vector3.new(1.7, 1, -3.6), rgb(170, 175, 185), Enum.Material.Metal)
		t.block(m, "Consola", Vector3.new(4, 1.4, 0.8), base + Vector3.new(0, 5.2, -3.6), rgb(40, 40, 50))
		tag(t.block(m, "Pantalla", Vector3.new(2.6, 0.8, 0.1), base + Vector3.new(0, 5.5, -3.15), rgb(40, 230, 160),
			Enum.Material.Neon), "Pulso")
	end
	-- Esterillas de yoga (x2), sentado mirando a la entrada
	for i, dx in ipairs({ 4, 14 }) do
		local base = Vector3.new(dx, 0, -18)
		local color = i == 1 and rgb(230, 110, 170) or rgb(150, 110, 230)
		local m = equipment("Agilidad_Yoga" .. i, "Agilidad", "Esterilla de yoga", "sit", "breathe",
			t.lookAt(base + Vector3.new(0, 1.7, 0), base + Vector3.new(0, 1.7, 5)), "Hacer yoga")
		t.block(m, "Esterilla", Vector3.new(3.2, 0.25, 7), base + Vector3.new(0, 0.4, 0), color, Enum.Material.Fabric)
	end
	-- Escalera de agilidad con conos
	do
		local base = Vector3.new(-4, 0, 8)
		local m = equipment("Agilidad_Escalera", "Agilidad", "Escalera de agilidad", "run", "step",
			t.lookAt(base + Vector3.new(-8, 3.4, 0), base + Vector3.new(8, 3.4, 0)), "Hacer escalera")
		for x = -8, 8, 2 do
			t.block(m, "Peldaño", Vector3.new(0.3, 0.15, 3.4), base + Vector3.new(x, 0.4, 0), rgb(255, 210, 40))
		end
		t.block(m, "Lateral", Vector3.new(17, 0.12, 0.25), base + Vector3.new(0, 0.4, -1.7), rgb(255, 210, 40))
		t.block(m, "Lateral", Vector3.new(17, 0.12, 0.25), base + Vector3.new(0, 0.4, 1.7), rgb(255, 210, 40))
	end
	for _, p in ipairs({ Vector3.new(14, 0, 4), Vector3.new(18, 0, 8), Vector3.new(14, 0, 12), Vector3.new(18, 0, 16) }) do
		t.block(f, "Cono", Vector3.new(1, 1.6, 1), p + Vector3.new(0, 0.4, 0), rgb(255, 130, 30))
	end
	-- Vallas de salto (decoración)
	for i, x in ipairs({ -30, -24, -18 }) do
		t.block(f, "Salto" .. i, Vector3.new(0.4, 2, 0.4), Vector3.new(x, 0.4, 14), rgb(240, 240, 240))
		t.block(f, "Salto" .. i, Vector3.new(0.4, 2, 0.4), Vector3.new(x, 0.4, 18), rgb(240, 240, 240))
		t.block(f, "Salto" .. i, Vector3.new(0.3, 0.4, 4.4), Vector3.new(x, 2.2, 16), rgb(230, 60, 60))
	end
	sportsPark(f, t, sx, sz) -- F3: parque de resistencia alrededor de los aparatos
end

-- 🛡️ Cascada del Maestro (al fondo, en el centro). Girada para que la cascada quede pegada a la valla este
-- y la entrada mire al oeste (a la plaza del entrenamiento).
local function buildDureza(map)
	local z = Config.Zones.Dureza
	local f = Instance.new("Folder")
	f.Name = "ZonaDureza"
	f.Parent = map
	local t = tools(CFrame.new(z.center) * CFrame.Angles(0, math.rad(-90), 0))
	local depth = z.size.X -- girada 90º: la profundidad de la zona es el eje X del mundo
	local width = z.size.Z
	t.block(f, "Borde", Vector3.new(width + 1, 0.5, 1), Vector3.new(0, 0, depth / 2), rgb(150, 100, 255), Enum.Material.Neon)
	arch(f, "🛡️ CASCADA DEL MAESTRO", t.at(0, 0, depth / 2), rgb(120, 80, 220), 18)
	-- Camino de piedras
	for i = 0, 5 do
		t.cyl(f, "Piedra", 0.35, 3, Vector3.new((i % 2 == 0) and -1 or 1, 0, 23 - i * 3.5), rgb(150, 150, 160), Enum.Material.Slate)
	end

	-- Acantilado de roca al fondo + CASCADA GRANDE + estanque
	local rock = rgb(110, 110, 120)
	local darkRock = rock:Lerp(rgb(80, 80, 90), 0.4)
	t.block(f, "Acantilado", Vector3.new(62, 40, 8), Vector3.new(0, 0, -21), rock, Enum.Material.Rock)
	t.block(f, "Roca", Vector3.new(14, 24, 12), Vector3.new(-34, 0, -17), darkRock, Enum.Material.Basalt)
	t.block(f, "Roca", Vector3.new(12, 18, 11), Vector3.new(34, 0, -17), darkRock, Enum.Material.Basalt)
	t.block(f, "RocaAlta", Vector3.new(16, 8, 7), Vector3.new(-18, 40, -21), darkRock, Enum.Material.Basalt)
	t.block(f, "RocaAlta", Vector3.new(12, 6, 7), Vector3.new(18, 40, -21), darkRock, Enum.Material.Basalt)
	local rng = Random.new(5)
	for i, x in ipairs({ -26, 26 }) do
		tree(f, t.p(Vector3.new(x, 40, -22)), rng, 900 + i, i == 1 and "sakura" or nil)
	end
	-- Estanque hundido de agua de verdad (Terrain): lo crea Ambiente al final, con fondo de arena y orilla de barro
	table.insert(PONDS, { cf = t.at(0, 0, -9), size = Vector3.new(44, 0, 16) })
	-- Rocas mojadas en la orilla (rompen el borde recto del estanque)
	local orng = Random.new(8)
	for k = 1, 14 do
		local side = k % 2 == 0 and 1 or -1
		local p = Vector3.new(side * orng:NextNumber(18, 24), 0, orng:NextNumber(-16, 0))
		if k > 8 then
			p = Vector3.new(orng:NextNumber(-20, 20), 0, orng:NextNumber(-0.5, 1.5))
		end
		if math.abs(p.X - 17) > 4 or math.abs(p.Z + 5) > 4 then -- deja libre la roca de meditación
			t.part(f, { Name = "RocaOrilla", Size = Vector3.new(orng:NextNumber(1.5, 3.4), orng:NextNumber(0.8, 1.8),
				orng:NextNumber(1.5, 3)), CFrame = CFrame.new(p) * CFrame.Angles(orng:NextNumber(-0.3, 0.3), orng:NextNumber(0, 6),
				orng:NextNumber(-0.3, 0.3)), Color = rgb(95, 98, 105):Lerp(rgb(70, 85, 75), orng:NextNumber()),
				Material = Enum.Material.Slate, Reflectance = 0.05 })
		end
	end
	-- Nenúfares flotando (suben y bajan con el agua)
	for k, p in ipairs({ Vector3.new(-14, 0, -5), Vector3.new(-9, 0, -3), Vector3.new(9, 0, -4), Vector3.new(-17, 0, -12),
		Vector3.new(11, 0, -13), Vector3.new(6, 0, -2.5) }) do
		local lily = Instance.new("Model")
		lily.Name = "Nenufar"
		lily.Parent = f
		t.cyl(lily, "Hoja", 0.12, 2.2 + (k % 3) * 0.4, p + Vector3.new(0, 0.02, 0), rgb(70, 150, 70), Enum.Material.Grass)
		if k % 2 == 0 then
			part(lily, { Name = "Flor", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.5, 0.7),
				CFrame = t.at(p.X + 0.3, 0.35, p.Z), Color = rgb(255, 190, 220), CanCollide = false })
		end
		anim(lily, { Flotar = 0.08, Girar = 0.05 * ((k % 2 == 0) and 1 or -1), Eje = t.cf(CFrame.lookAt(p, p + Vector3.yAxis,
			Vector3.xAxis)) })
	end
	-- Peces koi nadando en círculos (los crea el cliente)
	local fish = t.part(f, { Name = "Peces", Size = Vector3.one, CFrame = CFrame.new(-12, -1, -9), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false })
	fish:SetAttribute("Radio", 5)
	fish:SetAttribute("Cantidad", 4)
	tag(fish, "Peces")
	local fall = t.part(f, { Name = "Cascada", Size = Vector3.new(16, 39, 1.2), CFrame = CFrame.new(0, 20, -16.4),
		Color = rgb(150, 210, 255), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
	t.part(f, { Name = "Espuma", Size = Vector3.new(17, 1, 2), CFrame = CFrame.new(0, 39.6, -16.8), Color = rgb(235, 245, 255),
		CanCollide = false })
	-- "Shader" de agua cayendo: Beams con textura que se desplaza (TextureSpeed). Tres capas a distinta velocidad
	-- y escala dan sensación de chorro que fluye, no de cristal quieto.
	for k, layer in ipairs({
		{ x = -4.5, w = 7, speed = 1.6, len = 6, tr = 0.35, col = rgb(225, 245, 255) },
		{ x = 4.5, w = 7, speed = 1.9, len = 7, tr = 0.35, col = rgb(225, 245, 255) },
		{ x = 0, w = 12, speed = 1.25, len = 10, tr = 0.55, col = rgb(190, 230, 255) },
		{ x = 0, w = 15, speed = 2.4, len = 4, tr = 0.75, col = rgb(255, 255, 255) },
	}) do
		local a0 = attachment(fall, Vector3.new(layer.x, 19.4, 0.75 + k * 0.05))
		local a1 = attachment(fall, Vector3.new(layer.x, -19.4, 0.75 + k * 0.05))
		local beam = Instance.new("Beam")
		beam.Name = "Chorro" .. k
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Texture = TEX_SMOKE
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = layer.len
		beam.TextureSpeed = -layer.speed -- hacia abajo
		beam.Width0 = layer.w
		beam.Width1 = layer.w * 1.1
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 0.25
		beam.LightInfluence = 0.6
		beam.Color = ColorSequence.new(layer.col)
		beam.Transparency = NumberSequence.new(layer.tr, math.min(layer.tr + 0.1, 1))
		beam.Parent = fall
	end
	-- Espuma que hierve donde cae el agua + luz fría en la base (de noche el agua "brilla" un poco)
	local foam = attachment(fall, Vector3.new(0, -19.2, 2))
	emitter(foam, { Texture = TEX_SMOKE, Color = ColorSequence.new(rgb(240, 250, 255)), Size = NumberSequence.new(2, 6),
		Transparency = NumberSequence.new(0.45, 1), Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(60, 25), EmissionDirection = Enum.NormalId.Top, Rate = 30, RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box })
	nightLight("PointLight", fall, { Color = rgb(120, 200, 255), Range = 20, Brightness = 1.4 })
	fireflies(f, t.p(Vector3.new(0, 3, -6)), Vector3.new(40, 5, 18), 8)
	local mistAtt = Instance.new("Attachment")
	mistAtt.Position = Vector3.new(0, -18.5, 0.8)
	mistAtt.Parent = fall
	local mist = Instance.new("ParticleEmitter")
	mist.Rate = 50
	mist.Lifetime = NumberRange.new(1.2, 2.2)
	mist.Speed = NumberRange.new(3, 8)
	mist.SpreadAngle = Vector2.new(70, 70)
	mist.Color = ColorSequence.new(Color3.new(1, 1, 1))
	mist.Transparency = NumberSequence.new(0.4, 1)
	mist.Size = NumberSequence.new(2, 5)
	mist.Parent = mistAtt
	-- Cortina de gotas cayendo sobre la cascada
	local dropsAtt = Instance.new("Attachment")
	dropsAtt.Position = Vector3.new(0, 19, 0.8)
	dropsAtt.Parent = fall
	local drops = Instance.new("ParticleEmitter")
	drops.Rate = 120
	drops.Lifetime = NumberRange.new(1.3, 1.6)
	drops.Speed = NumberRange.new(22, 26)
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.SpreadAngle = Vector2.new(20, 6)
	drops.Color = ColorSequence.new(rgb(200, 235, 255))
	drops.Transparency = NumberSequence.new(0.2, 0.8)
	drops.Size = NumberSequence.new(0.6, 0.3)
	drops.Parent = dropsAtt

	-- Meditar bajo la cascada
	do
		local base = Vector3.new(0, 0, -13)
		local m = equipment("Dureza_Cascada", "Dureza", "Meditar bajo la cascada", "sit", "splash",
			t.lookAt(base + Vector3.new(0, 3.3, 0), base + Vector3.new(0, 3.3, 5)), "Meditar bajo la cascada")
		t.cyl(m, "RocaPlana", 1.6, 5, base, rgb(120, 120, 130), Enum.Material.Slate)
		t.cyl(m, "Pilar", 5, 4.4, base + Vector3.new(0, -5, 0), rgb(100, 100, 110), Enum.Material.Slate) -- el estanque es hondo
	end
	-- Roca de meditación junto al estanque
	do
		local base = Vector3.new(17, 0, -5)
		local m = equipment("Dureza_Roca", "Dureza", "Roca de meditación", "sit", "breathe",
			t.lookAt(base + Vector3.new(0, 3.3, 0), base + Vector3.new(0, 3.3, 5)), "Meditar en la roca")
		t.cyl(m, "RocaPlana", 1.6, 5, base, rgb(120, 120, 130), Enum.Material.Slate)
		t.cyl(m, "Pilar", 5, 4.4, base + Vector3.new(0, -5, 0), rgb(100, 100, 110), Enum.Material.Slate)
	end
	-- El Maestro del bastón: un anciano sabio que te endurece el abdomen a bastonazos (con cariño)
	do
		local base = Vector3.new(-20, 0, 10)
		local m = equipment("Dureza_Maestro", "Dureza", "Entrenamiento con el Maestro", "idle", "stick",
			t.lookAt(base + Vector3.new(0, 3, -4), base + Vector3.new(0, 3, 0)), "Entrenar con el Maestro")
		person(t, m, base, rgb(90, 95, 120), rgb(235, 200, 170), rgb(240, 240, 240), true)
		-- Bastón: se gira en el cliente en cada repetición
		t.part(m, { Name = "Baston", Size = Vector3.new(0.35, 0.35, 5.5), Color = rgb(120, 80, 40), Material = Enum.Material.Wood,
			CFrame = CFrame.new(base + Vector3.new(1.55, 3.2, -2.4)) })
		sign(f, "🥋 El Maestro", t.at(base.X, 8.5, base.Z), Vector3.new(7, 1.4, 0.3), rgb(90, 60, 140))
	end
	-- Tronco de golpes (makiwara)
	do
		local base = Vector3.new(20, 0, 10)
		local m = equipment("Dureza_Tronco", "Dureza", "Tronco de golpes", "idle", "wobble",
			t.lookAt(base + Vector3.new(0, 3, -3.5), base + Vector3.new(0, 3, 0)), "Golpear el tronco")
		t.block(m, "Tronco", Vector3.new(1.4, 6.5, 1.4), base, rgb(130, 90, 50), Enum.Material.Wood)
		t.block(m, "Paja", Vector3.new(1.6, 1.8, 0.5), base + Vector3.new(0, 3.6, -0.9), rgb(220, 190, 110), Enum.Material.Fabric)
	end
	-- 🏋️ Rack de sentadillas: de pie con la barra a la espalda. La pose y la barra las anima el cliente (PosesMaquinas)
	do
		local base = Vector3.new(8, 0, 15)
		local m = equipment("Dureza_Sentadilla", "Dureza", "Rack de sentadillas", "pose", "sentadilla",
			t.lookAt(base + Vector3.new(0, 3, 0), base + Vector3.new(0, 3, 5)), "Hacer sentadillas")
		t.part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 0.35, 0.35),
			CFrame = CFrame.new(base + Vector3.new(0, 5.2, 0.6)), Color = rgb(150, 155, 165), Material = Enum.Material.Metal })
	end
	-- Linternas de piedra (decoración)
	for _, p in ipairs({ Vector3.new(-30, 0, 18), Vector3.new(30, 0, 18), Vector3.new(-30, 0, 2), Vector3.new(30, 0, 2) }) do
		t.block(f, "Linterna", Vector3.new(1.6, 4, 1.6), p, rgb(140, 140, 150), Enum.Material.Slate)
		local light = t.block(f, "Luz", Vector3.new(1.2, 1.2, 1.2), p + Vector3.new(0, 4, 0), rgb(255, 200, 120), Enum.Material.Neon)
		t.block(f, "TejadoLinterna", Vector3.new(2.4, 0.5, 2.4), p + Vector3.new(0, 5.2, 0), rgb(120, 120, 130), Enum.Material.Slate)
		t.block(f, "Remate", Vector3.new(0.6, 0.6, 0.6), p + Vector3.new(0, 5.7, 0), rgb(120, 120, 130), Enum.Material.Slate)
		tag(light, "BombillaNoche")
		nightLight("PointLight", light, { Color = WARM, Range = 15, Brightness = 1.5 }, true)
	end
	-- Hoguera junto al Maestro: llamas, chispas, humo y luz que tiembla (de día también arde, más tenue)
	do
		local c = Vector3.new(-8, 0, 3)
		local crng = Random.new(4)
		for k = 0, 7 do
			local a = k * math.pi / 4
			t.part(f, { Name = "PiedraHoguera", Size = Vector3.new(1.1, 0.8, 1.1), Color = rgb(110, 108, 112),
				Material = Enum.Material.Slate, CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 2.2, 0.4, math.sin(a) * 2.2))
					* CFrame.Angles(0, crng:NextNumber(0, 6), 0) })
		end
		for k = 0, 2 do
			t.part(f, { Name = "Leña", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 0.5, 0.5), Color = rgb(80, 55, 35),
				Material = Enum.Material.Wood, CFrame = CFrame.new(c + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, k * math.pi / 3, 0.35) })
		end
		local core = t.part(f, { Name = "Brasas", Size = Vector3.new(1.6, 0.3, 1.6), CFrame = CFrame.new(c + Vector3.new(0, 0.4, 0)),
			Color = rgb(255, 120, 40), Material = Enum.Material.Neon, CanCollide = false })
		emitter(attachment(core, Vector3.new(0, 0.2, 0)), { Texture = TEX_FIRE, LightEmission = 1, LightInfluence = 0,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 230, 120)), ColorSequenceKeypoint.new(0.4, rgb(255, 130, 40)),
				ColorSequenceKeypoint.new(1, rgb(200, 50, 20)) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.2) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(2.5, 4.5), SpreadAngle = Vector2.new(12, 12),
			Rate = 40, RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top })
		emitter(attachment(core, Vector3.new(0, 1.5, 0)), { Texture = TEX_SPARK, LightEmission = 1, LightInfluence = 0,
			Color = ColorSequence.new(rgb(255, 190, 90)), Size = NumberSequence.new(0.25, 0), Lifetime = NumberRange.new(1, 2),
			Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(25, 25), Rate = 6, Drag = 1.5, WindAffectsDrag = true,
			EmissionDirection = Enum.NormalId.Top })
		emitter(attachment(core, Vector3.new(0, 3, 0)), { Texture = TEX_SMOKE, Color = ColorSequence.new(rgb(90, 90, 95)),
			Size = NumberSequence.new(1.5, 5), Transparency = NumberSequence.new(0.75, 1), Lifetime = NumberRange.new(3, 5),
			Speed = NumberRange.new(2, 3), SpreadAngle = Vector2.new(10, 10), Rate = 5, Drag = 0.6, WindAffectsDrag = true,
			RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top })
		local fire = Instance.new("PointLight")
		fire.Color = rgb(255, 150, 70)
		fire.Range = 18
		fire.Brightness = 1.8
		fire.Shadows = true
		fire:SetAttribute("Brillo", fire.Brightness)
		fire.Parent = core
		tag(fire, "Parpadeo")
		-- Troncos para sentarse alrededor
		for _, a in ipairs({ 0.3, 1.6, 2.9 }) do
			t.part(f, { Name = "Asiento", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 1.2, 1.2), Color = rgb(110, 78, 48),
				Material = Enum.Material.Wood, CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 4.5, 0.6, math.sin(a) * 4.5))
					* CFrame.Angles(0, -a + math.pi / 2, 0) })
		end
	end
end

-- =====================================================================
-- 🐾 GRANJAS DE MASCOTAS: Config.PetFarm.Plots parcelas en fila, con la puerta hacia el camino
-- =====================================================================
local PLOT_COLORS = { rgb(220, 70, 60), rgb(60, 130, 230), rgb(240, 190, 40), rgb(160, 90, 220), rgb(240, 120, 40), rgb(60, 190, 160),
	rgb(230, 90, 170), rgb(120, 190, 60) }

local function buildGranjas(map)
	local f = Instance.new("Folder")
	f.Name = "Granjas"
	f.Parent = map
	local area = Config.Map.Areas.Granjas
	local n = Config.PetFarm.Plots
	-- Fase K: filas de Columnas parcelas. La fila 1 va del camino (z 12) a la antigua valla sur (z 117); cada fila
	-- siguiente, 120 studs más al sur, con un pasillo de tierra delante (z 117..132) que se cruza por los huecos.
	local cols = Config.PetFarm.Columnas or n
	local x0 = area.center.X - area.size.X / 2
	local plotW = area.size.X / cols
	local ROW = Config.PetFarm.FilaZ or 120
	local sz = 105
	local sx = Config.PetFarm.AnchoParcela or (plotW - 6) -- la parcela no crece: lo que sobra es separación
	local hueco = (ROW - sz) / 2 -- mitad del paseo entre filas
	local rows = math.ceil(n / cols)
	for r = 2, rows do
		local zc = 12 + (r - 1) * ROW - hueco
		trail(f, "CaminoParcelas" .. r, Vector3.new(x0 + 2, 0, zc), Vector3.new(x0 + area.size.X - 2, 0, zc), 10, nil)
		for k = 1, cols - 1 do -- huecos entre parcelas de la fila de arriba
			local gx = x0 + plotW * k
			trail(f, "PasoParcelas", Vector3.new(gx, 0, 12 + (r - 2) * ROW - 2), Vector3.new(gx, 0, zc), 4, nil)
			lamp(f, Vector3.new(gx - 1, 0, zc - 5))
		end
	end

	for i = 1, n do
		local row, colN = math.floor((i - 1) / cols), (i - 1) % cols + 1
		local cx = x0 + plotW * (colN - 0.5)
		local cz = 12 + row * ROW + sz / 2
		local color = PLOT_COLORS[(i - 1) % #PLOT_COLORS + 1]
		local m = Instance.new("Model")
		m.Name = "Parcela" .. i
		m:SetAttribute("Plot", i)
		m.Parent = f
		local center = Vector3.new(cx, 0, cz)
		local north = cz - sz / 2

		-- El suelo es la hierba animada del terreno. Solo un sendero corto de tierra desde la puerta.
		local pathCF = CFrame.lookAt(Vector3.new(cx, 0.1, north + 1), Vector3.new(cx, 0.1, north + 14))
		local pathLen = 13
		part(m, { Name = "Sendero", Size = Vector3.new(4, 0.2, pathLen), CFrame = pathCF * CFrame.new(0, 0, -pathLen / 2),
			Color = DIRT, Material = Enum.Material.Ground, CanCollide = false })
		pave(pathCF * CFrame.new(0, 0, -pathLen / 2), Vector3.new(5, 0, pathLen), Enum.Material.Ground)
		fenceRect(m, center, sx, sz, 10)
		-- Puerta con el nombre del dueño (lo pone PetFarms)
		local owner = arch(m, "🐾 Parcela libre", CFrame.new(cx, 0, north), darker(color, 0.2), 12)
		owner.Name = "CartelDueño"
		-- Número de parcela y aforo, junto al camino
		W.block(m, "PosteNumero", Vector3.new(0.8, 3.6, 0.8), Vector3.new(cx - 10, 0, north - 1.5), DARK_WOOD, Enum.Material.Wood)
		sign(m, "🐾 " .. i, CFrame.new(cx - 10, 4.6, north - 1.5), Vector3.new(3, 2, 0.3), color)
		-- F6: mejorar el aforo de la granja (solo el dueño; lo valida GameServer)
		prompt(m:FindFirstChild("PosteNumero"), "Mejorar granja", "⬆️ Aforo", 10):SetAttribute("MejorarGranja", i)
		local capPost = W.block(m, "PosteAforo", Vector3.new(0.8, 3.6, 0.8), Vector3.new(cx + 10, 0, north - 1.5), DARK_WOOD,
			Enum.Material.Wood)
		-- Abre la ventana de Mascotas (en modo Granja metes y sacas mascotas de tu parcela)
		prompt(capPost, "Gestionar mascotas", "🏡 Granja", 10):SetAttribute("OpenWindow", "Mascotas")
		local cap = sign(m, "🐾 0/" .. Config.PetFarm.BaseCapacity, CFrame.new(cx + 10, 4.6, north - 1.5), Vector3.new(5, 2, 0.3),
			rgb(40, 40, 55))
		cap.Name = "CartelAforo"

		-- (Sin caseta: la parcela queda despejada para que se vean bien las criaturas)
		-- Comedero y bebedero
		local feed = Vector3.new(cx + sx / 2 - 7, 0, cz + sz / 2 - 10)
		W.block(m, "Comedero", Vector3.new(7, 1.4, 2), feed, WOOD, Enum.Material.WoodPlanks)
		W.block(m, "Pienso", Vector3.new(6.4, 0.3, 1.4), feed + Vector3.new(0, 1.4, 0), HAY, Enum.Material.Grass)
		W.cyl(m, "Bebedero", 1.2, 5, feed + Vector3.new(0, 0, -10), rgb(150, 150, 160), Enum.Material.Metal)
		W.cyl(m, "AguaBebedero", 1.25, 4, feed + Vector3.new(0, 0, -10), rgb(70, 150, 230), Enum.Material.Glass)
		-- Heno y flores
		W.block(m, "Heno", Vector3.new(4, 3, 3), Vector3.new(cx - sx / 2 + 4, 0, cz), HAY, Enum.Material.Grass)
		W.block(m, "Heno", Vector3.new(4, 3, 3), Vector3.new(cx - sx / 2 + 4, 0, cz + 4), HAY, Enum.Material.Grass)
		local rng = Random.new(100 + i)
		for k = 1, 14 do
			local p = Vector3.new(cx + rng:NextNumber(-sx / 2 + 2, sx / 2 - 2), 0, cz + rng:NextNumber(-sz / 2 + 12, sz / 2 - 2))
			W.block(m, "Flor", Vector3.new(0.7, 0.7, 0.7), p, ({ rgb(255, 120, 160), rgb(255, 230, 90), rgb(255, 255, 255) })[k % 3 + 1])
		end

		-- Piezas invisibles que usa PetFarms
		part(m, { Name = "Entrada", Size = Vector3.new(2, 1, 2), CFrame = CFrame.lookAt(Vector3.new(cx, 0.5, north + 6),
			Vector3.new(cx, 0.5, cz)), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		part(m, { Name = "ZonaMascotas", Size = Vector3.new(sx - 10, 1, sz - 30), CFrame = CFrame.new(cx, 0.5, cz + 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		local pets = Instance.new("Folder")
		pets.Name = "Mascotas"
		pets.Parent = m

		teleportStone("Lobby", "🏠 Lobby", Vector3.new(cx + sx / 2 - 6, 0.3, north + 6), COLOR.Lobby)
		butterflies(m, Vector3.new(cx, 0, cz + 10), 14, 3)
		fireflies(m, Vector3.new(cx, 3, cz + 15), Vector3.new(sx - 8, 5, sz - 30), 3)
	end
	-- Farolas a lo largo del camino de las parcelas
	for k = 1, cols - 1 do -- entre parcela y parcela (no tapan puertas ni carteles)
		lamp(f, Vector3.new(x0 + plotW * k - 1, 0, 11))
	end
end

-- =====================================================================
-- Devuelve la carpeta de aparatos y el Model del mapa.
function MapBuilder.Build()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	local map = Instance.new("Model")
	map.Name = "Map"
	equipmentFolder = Instance.new("Folder")
	equipmentFolder.Name = "Equipment"
	equipmentFolder.Parent = map
	teleportFolder = Instance.new("Folder")
	teleportFolder.Name = "Teleports"
	teleportFolder.Parent = map
	teleportCount = 0
	table.clear(PAVED)
	table.clear(PONDS)

	Ambiente.Luz()
	buildOutline(map)
	buildLobby(map)
	buildMercado(map)
	buildEntrenamientoPlaza(map)
	buildFuerza(map)
	buildAgilidad(map)
	buildDureza(map)
	buildGranjas(map)
	-- Terreno: hierba, colinas, pavimento bajo los suelos y el estanque de la cascada
	Ambiente.Terreno(PAVED, PONDS)
	-- Máquinas rediseñadas en 3D (cinta, press de banca, sentadilla, dominadas, dojo, muñeco). Van DESPUÉS del terreno
	-- para apoyarlas sobre el suelo de verdad (el terreno queda más alto que y=0 y las tapaba).
	local okM, Maquinas3D = pcall(require, script.Parent:FindFirstChild("Maquinas3D"))
	if okM and Maquinas3D then
		Maquinas3D.Mejorar(equipmentFolder)
	end
	map.Parent = workspace
	return equipmentFolder, map
end

return MapBuilder
