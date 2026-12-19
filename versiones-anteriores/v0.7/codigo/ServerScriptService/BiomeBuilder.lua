-- ModuleScript: ServerScriptService/BiomeBuilder
-- Construye por código una isla flotante por bioma (Config.Mundos) y el Portal de Mundos de la granja.
-- Todo son Parts (sin Terrain) con estética de vóxel: suelo en baldosas de 12 studs con colinas en el borde y
-- roca colgando por debajo. Cada isla tiene LA MISMA DISTRIBUCIÓN POR ZONAS que la granja (ver Config.Map):
--   🏪 MERCADO (arriba izquierda)   puestos de tienda, rebirth, gamepasses y biomas
--   🏠 LOBBY (centro arriba)        plaza con el nombre del mundo, spawn y portal de vuelta a la granja
--   🏋️ ENTRENAMIENTO (derecha)      💪 fuerza (izquierda) · 🛡️ dureza (fondo, centro) · ⚡ agilidad (derecha)
--   🗿 EXPLANADA (abajo)            el monumento del bioma y su atrezo (en la granja aquí van las parcelas)
--
-- Estructura en workspace.Mundos:
--   <id> (Model)      ➜ Suelo, Plaza, Zonas, Atrezo, Monumento, PortalVuelta, Spawn (Part invisible)
--   PortalMundos      ➜ en la granja; su ProximityPrompt "PortalMundos" abre el menú de biomas (ClientUI)
--
-- API:
--   BiomeBuilder.Build(onReturn)  construye todo. onReturn(player) se llama al tocar un portal de vuelta.
--   BiomeBuilder.SpawnCFrame(id)  dónde aparece el jugador en ese mundo ("Pradera" = la granja).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local MapaZonas = require(script.Parent:WaitForChild("MapaZonas")) -- puestos del mercado (los mismos que en la granja)

local BiomeBuilder = {}

local M = Enum.Material
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function mat(name, fallback)
	local ok, m = pcall(function()
		return Enum.Material[name]
	end)
	return ok and m or fallback
end
local BASALT = mat("Basalt", M.Slate)
local SANDSTONE = mat("Sandstone", M.Sand)
local ICE = mat("Ice", M.Glass)
local SNOW = mat("Snow", M.Sand)
local CRACKED = mat("CrackedLava", M.Slate)
local ROCK = mat("Rock", M.Slate)

local STAT = { Fuerza = rgb(255, 90, 80), Agilidad = rgb(30, 210, 140), Dureza = rgb(150, 100, 255) }
local ICON = { Fuerza = "💪", Agilidad = "⚡", Dureza = "🛡️" }

local T = 12 -- lado de cada baldosa del suelo
-- Medidas de la isla (relativas a su centro): la parte llana es igual que la granja (X -150..150, Z -120..120)
local HX, HZ = 150, 120
local RIM = 14 -- borde con colinas alrededor de la parte llana
-- Sitios de cada cosa (mismos que en la granja: Config.Map)
local LAYOUT = {
	plaza = Vector3.new(2.5, 0, -50),       -- plaza del lobby (monolito con el nombre del mundo)
	spawn = Vector3.new(2.5, 0, -30),       -- apareces al sur de la plaza, mirando al monolito
	portal = Vector3.new(34, 0, -46),       -- portal de vuelta a la granja (donde la granja tiene el Portal de Mundos)
	mercado = Vector3.new(-100, 0, -60),    -- plaza del mercado
	trainPlaza = Vector3.new(81, 0, 0),     -- plaza de entrenamiento (entre las 3 zonas)
	landmark = Vector3.new(-45, 0, 62),     -- monumento del bioma, en la explanada de abajo
}
local SPAWN_OFFSET = LAYOUT.spawn
local LANDMARK_OFFSET = LAYOUT.landmark

-- ===================== PIEZAS BÁSICAS =====================
local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = M.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- Caja centrada en cf
local function box(parent, size, cf, color, material, extra)
	local props = { Size = size, CFrame = cf, Color = color, Material = material or M.SmoothPlastic }
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(parent, props)
end

-- Caja apoyada en el suelo (pos = centro de la base), con giro opcional en Y (grados)
local function block(parent, size, pos, color, material, yaw, extra)
	return box(parent, size, CFrame.new(pos + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0),
		color, material, extra)
end

local function ball(parent, d, pos, color, material, extra)
	local props = { Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = CFrame.new(pos), Color = color,
		Material = material or M.SmoothPlastic }
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(parent, props)
end

-- Disco/cilindro de pie apoyado en pos
local function disc(parent, height, diameter, pos, color, material, extra)
	local props = { Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(pos + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = color,
		Material = material or M.SmoothPlastic }
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return part(parent, props)
end

local function light(p, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 14
	l.Brightness = brightness or 1.5
	l.Parent = p
	return l
end

local function fire(p, color, size)
	local f = Instance.new("Fire")
	f.Color = color or rgb(255, 120, 40)
	f.SecondaryColor = rgb(255, 220, 90)
	f.Size = size or 5
	f.Heat = 9
	f.Parent = p
	return f
end

-- Cartel con texto por las dos caras
local function sign(parent, text, cf, size, accent, board)
	local b = box(parent, size, cf, board or rgb(40, 32, 28), M.WoodPlanks, { Name = "Cartel" })
	if accent then
		box(parent, Vector3.new(size.X + 0.4, 0.5, size.Z + 0.2), cf * CFrame.new(0, size.Y / 2, 0), accent, M.Neon)
		box(parent, Vector3.new(size.X + 0.4, 0.5, size.Z + 0.2), cf * CFrame.new(0, -size.Y / 2, 0), accent, M.Neon)
	end
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 40
		sg.LightInfluence = 0.2
		sg.Brightness = 1.6
		sg.Parent = b
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(0.92, 0.8)
		l.Position = UDim2.fromScale(0.04, 0.1)
		l.BackgroundTransparency = 1
		l.Text = text
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = rgb(255, 248, 230)
		l.TextStrokeColor3 = rgb(20, 14, 10)
		l.TextStrokeTransparency = 0
		l.Parent = sg
	end
	return b
end

-- Partículas por toda la isla (nieve, ascuas, polvo, estrellas)
local function weather(parent, center, props)
	local p = box(parent, Vector3.new(HX * 2 + 20, 1, HZ * 2 + 20), CFrame.new(center), rgb(255, 255, 255), M.SmoothPlastic,
		{ Name = "Clima", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local e = Instance.new("ParticleEmitter")
	e.Texture = props.texture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = props.rate or 60
	e.Lifetime = props.life or NumberRange.new(6, 10)
	e.Speed = props.speed or NumberRange.new(4, 7)
	e.EmissionDirection = props.dir or Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(15, 15)
	e.Size = props.size or NumberSequence.new(0.4)
	e.Color = ColorSequence.new(props.color or rgb(255, 255, 255))
	e.LightEmission = props.glow or 0
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Acceleration = props.accel or Vector3.zero
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Parent = p
	return p
end

-- ===================== SUELO =====================
-- Devuelve heightAt(x, z) relativo al centro (altura del suelo en esa baldosa, o nil si es vacío)
local function buildGround(model, origin, _R, style, seed)
	local folder = Instance.new("Folder")
	folder.Name = "Suelo"
	local heights = {}
	local rng = Random.new(seed)
	local nx = math.ceil((HX + RIM) / T) + 1
	local nz = math.ceil((HZ + RIM) / T) + 1
	for i = -nx, nx do
		for j = -nz, nz do
			local x, z = i * T, j * T
			-- borde irregular (ruido) alrededor del rectángulo
			local ex = HX + RIM + math.noise(z / 40, seed * 0.13, 0.3) * 10
			local ez = HZ + RIM + math.noise(x / 40, seed * 0.17, 0.7) * 10
			if math.abs(x) <= ex and math.abs(z) <= ez then
				local e = math.min(ex - math.abs(x), ez - math.abs(z)) -- distancia al borde
				local h = 0
				local out = math.max(math.abs(x) - HX, math.abs(z) - HZ)
				if out > 0 then -- fuera de la parte llana: colinas en el borde
					local bump = math.noise(x / 30, z / 30, seed * 0.29 + 0.5)
					h = math.max(0, math.floor(out / RIM * (style.hill or 6) * 0.7 + bump * (style.bump or 5) * 0.6 + 0.5))
				end
				heights[i .. "," .. j] = h
				local top = style.top:Lerp(style.top2 or style.top, rng:NextNumber())
				local rim = e < T * 0.9
				box(folder, Vector3.new(T, 3, T), CFrame.new(origin + Vector3.new(x, h - 1.5, z)),
					rim and (style.rim or top) or top, style.topMat)
				-- roca que cuelga por debajo (más honda hacia el centro)
				local depth = 8 + math.min(e, 110) * 0.38 + math.noise(x / 18, z / 18, seed) * 6
				local w = rim and T - 2 or T
				box(folder, Vector3.new(w, depth, w), CFrame.new(origin + Vector3.new(x, h - 3 - depth / 2, z)),
					style.side:Lerp(style.side2 or style.side, rng:NextNumber()), style.sideMat)
				-- algunas estalactitas sueltas
				if rng:NextNumber() < 0.1 then
					local sd = rng:NextNumber(6, 16)
					box(folder, Vector3.new(4, sd, 4), CFrame.new(origin + Vector3.new(x + rng:NextNumber(-3, 3),
						h - 3 - depth - sd / 2, z + rng:NextNumber(-3, 3))), style.side, style.sideMat)
				end
			end
		end
	end
	folder.Parent = model
	return function(x, z)
		local i = math.floor(x / T + 0.5)
		local j = math.floor(z / T + 0.5)
		return heights[i .. "," .. j]
	end
end

-- ===================== PIEZAS COMUNES DE CADA ISLA =====================
-- Camino recto de a hasta b (relativos al centro de la isla)
local function path(parent, origin, a, b, width, color, material)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	return box(parent, Vector3.new(width, 0.3, len), CFrame.lookAt(origin + mid + Vector3.new(0, 0.15, 0),
		origin + b + Vector3.new(0, 0.15, 0)), color, material, { Name = "Camino" })
end

-- Muro bajo entre zonas (como los setos de la granja), con huecos { {a, b}, ... } donde pasan los caminos
local function wallLine(parent, origin, axis, fixed, from, to, gaps, style)
	local segments = { { from, to } }
	for _, g in ipairs(gaps or {}) do
		local nextSegs = {}
		for _, sg in ipairs(segments) do
			if g[2] <= sg[1] or g[1] >= sg[2] then
				table.insert(nextSegs, sg)
			else
				if g[1] > sg[1] then
					table.insert(nextSegs, { sg[1], g[1] })
				end
				if g[2] < sg[2] then
					table.insert(nextSegs, { g[2], sg[2] })
				end
			end
		end
		segments = nextSegs
	end
	for _, sg in ipairs(segments) do
		local len, mid = sg[2] - sg[1], (sg[1] + sg[2]) / 2
		if len > 0.5 then
			if axis == "X" then
				block(parent, Vector3.new(len, 3.2, 2.4), origin + Vector3.new(mid, 0, fixed), style.stone, style.stoneMat)
			else
				block(parent, Vector3.new(2.4, 3.2, len), origin + Vector3.new(fixed, 0, mid), style.stone, style.stoneMat)
			end
		end
	end
end

-- Lobby (plaza con el nombre del mundo), caminos, muros entre zonas, mercado y plaza de entrenamiento
local function buildPlaza(model, origin, mundo, biome, style)
	local f = Instance.new("Model")
	f.Name = "Plaza"
	local pc = origin + LAYOUT.plaza
	local pathColor = style.path or style.plaza
	-- 🏠 LOBBY: plaza redonda con anillo de neón del color del mundo
	disc(f, 0.5, 44, pc, style.plaza, style.plazaMat)
	disc(f, 0.3, 46, pc + Vector3.new(0, 0.05, 0), mundo.color, M.Neon)
	-- monolito central con el nombre del mundo
	block(f, Vector3.new(10, 2, 10), pc + Vector3.new(0, 0.5, 0), style.stone, style.stoneMat)
	block(f, Vector3.new(7, 1, 7), pc + Vector3.new(0, 2.5, 0), style.stone, style.stoneMat)
	local gem = box(f, Vector3.new(3, 3, 3), CFrame.new(pc + Vector3.new(0, 13, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		mundo.color, M.Neon, { Name = "Gema" })
	light(gem, mundo.color, 24, 2)
	sign(f, biome.icon .. " " .. string.upper(biome.id == "Volcan" and "Volcán" or biome.id),
		CFrame.new(pc + Vector3.new(0, 7, 0)), Vector3.new(14, 4, 1), mundo.color)
	block(f, Vector3.new(1.2, 3.5, 1.2), pc + Vector3.new(-5, 3.5, 0), style.stone, style.stoneMat)
	block(f, Vector3.new(1.2, 3.5, 1.2), pc + Vector3.new(5, 3.5, 0), style.stone, style.stoneMat)

	-- Caminos desde el lobby (los mismos que en la granja)
	path(f, origin, Vector3.new(-21, 0, -50), Vector3.new(-62, 0, -50), 10, pathColor, style.plazaMat) -- al mercado
	path(f, origin, Vector3.new(2.5, 0, -28), Vector3.new(65, 0, -28), 10, pathColor, style.plazaMat) -- al entrenamiento
	path(f, origin, Vector3.new(2.5, 0, -27), Vector3.new(2.5, 0, 20), 10, pathColor, style.plazaMat) -- a la explanada
	path(f, origin, Vector3.new(7.5, 0, 20), Vector3.new(-30, 0, 20), 10, pathColor, style.plazaMat) -- al monumento
	path(f, origin, Vector3.new(23, 0, -46), Vector3.new(30, 0, -46), 8, pathColor, style.plazaMat) -- al portal

	-- Muros bajos entre zonas (mismas líneas que los setos de la granja)
	wallLine(f, origin, "Z", -55, -HZ, 0, { { -56, -44 } }, style)      -- Mercado | Lobby
	wallLine(f, origin, "Z", 60, -HZ, HZ, { { -34, -22 } }, style)      -- Lobby y explanada | Entrenamiento
	wallLine(f, origin, "X", -1, -HX, -55, { { -108, -92 } }, style)    -- Mercado | explanada
	wallLine(f, origin, "X", -1, -55, 60, { { -3, 8 } }, style)         -- Lobby | explanada

	-- 🏋️ Plaza de entrenamiento con un trofeo del color del mundo y caminos a cada zona
	local tp = origin + LAYOUT.trainPlaza
	block(f, Vector3.new(32, 0.35, 84), tp, style.plaza, style.plazaMat)
	block(f, Vector3.new(5, 3, 5), tp, style.stone, style.stoneMat)
	local trophy = box(f, Vector3.new(3, 3, 3), CFrame.new(tp + Vector3.new(0, 5.5, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		mundo.color, M.Neon, { Name = "Trofeo" })
	light(trophy, mundo.color, 16, 1.5)
	path(f, origin, Vector3.new(81, 0, -6), Vector3.new(100, 0, -57), 6, pathColor, style.plazaMat)
	path(f, origin, Vector3.new(81, 0, 6), Vector3.new(100, 0, 57), 6, pathColor, style.plazaMat)
	path(f, origin, Vector3.new(85, 0, 0), Vector3.new(97, 0, 0), 6, pathColor, style.plazaMat)

	-- 🏪 MERCADO: plaza con los puestos (abren las mismas ventanas que en la granja)
	local mc = origin + LAYOUT.mercado
	block(f, Vector3.new(76, 0.35, 90), mc, style.plaza, style.plazaMat)
	block(f, Vector3.new(8, 2, 8), mc, style.stone, style.stoneMat)
	local mg = box(f, Vector3.new(2.4, 2.4, 2.4), CFrame.new(mc + Vector3.new(0, 4.5, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		mundo.color, M.Neon)
	light(mg, mundo.color, 14, 1.2)
	sign(f, "🏪 MERCADO", CFrame.lookAt(origin + Vector3.new(-58, 9, -50), origin + Vector3.new(0, 9, -50)),
		Vector3.new(12, 3, 0.6), mundo.color)
	local function facing(pos)
		return CFrame.lookAt(origin + pos, Vector3.new(origin.X + pos.X, origin.Y, mc.Z))
	end
	local dark = mundo.color:Lerp(rgb(0, 0, 0), 0.35)
	MapaZonas.Stall(f, "Puesto_Tienda", "🛒 TIENDA", facing(Vector3.new(-82, 0, -98)), mundo.color, dark, "Tienda", "Comprar objetos")
	MapaZonas.Stall(f, "Puesto_Rebirth", "🔄 REBIRTH", facing(Vector3.new(-118, 0, -98)), rgb(190, 120, 255), rgb(110, 60, 220),
		"Rebirth", "Hacer rebirth")
	MapaZonas.Stall(f, "Puesto_Auto", "💎 GAMEPASSES", facing(Vector3.new(-82, 0, -22)), rgb(80, 220, 255), rgb(40, 120, 230),
		"Auto", "Ver gamepasses")
	MapaZonas.Stall(f, "Puesto_Biomas", "🌍 BIOMAS", facing(Vector3.new(-118, 0, -22)), rgb(120, 220, 120), rgb(40, 150, 90),
		"Biomas", "Elegir bioma")
	f.Parent = model
end

local function buildZone(model, origin, stat, zone, style, mundo)
	local f = Instance.new("Model")
	f.Name = "Zona" .. stat
	local c = origin + zone.offset
	local s = zone.size
	local col = STAT[stat]
	block(f, Vector3.new(s, 0.4, s), c, style.pad or style.plaza, style.padMat or style.plazaMat)
	block(f, Vector3.new(s - 4, 0.45, s - 4), c, col:Lerp(style.pad or style.plaza, 0.55), M.SmoothPlastic)
	-- bordes de neón del color de la stat
	for _, e in ipairs({ { Vector3.new(s, 0.5, 0.6), Vector3.new(0, 0, s / 2) }, { Vector3.new(s, 0.5, 0.6), Vector3.new(0, 0, -s / 2) },
		{ Vector3.new(0.6, 0.5, s), Vector3.new(s / 2, 0, 0) }, { Vector3.new(0.6, 0.5, s), Vector3.new(-s / 2, 0, 0) } }) do
		block(f, e[1], c + e[2], col, M.Neon)
	end
	-- 4 pilares en las esquinas con llama del color de la stat
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local p = c + Vector3.new(sx * (s / 2 - 1), 0, sz * (s / 2 - 1))
			block(f, Vector3.new(2, 5, 2), p, style.stone, style.stoneMat)
			local cap = block(f, Vector3.new(1.4, 1.4, 1.4), p + Vector3.new(0, 5, 0), col, M.Neon)
			light(cap, col, 12, 1)
		end
	end
	-- cartel en el lado de fuera, mirando a la plaza
	local toPlaza = (LAYOUT.trainPlaza - zone.offset) * Vector3.new(1, 0, 1)
	local out = toPlaza.Magnitude > 0.1 and toPlaza.Unit or Vector3.new(-1, 0, 0)
	local signPos = c + out * (s / 2 + 2)
	local cf = CFrame.lookAt(signPos + Vector3.new(0, 7.5, 0), origin + LAYOUT.trainPlaza + Vector3.new(0, 7.5, 0))
	block(f, Vector3.new(1, 9, 1), (cf * CFrame.new(-6.5, 0, 0)).Position - Vector3.new(0, 7.5, 0), style.stone, style.stoneMat)
	block(f, Vector3.new(1, 9, 1), (cf * CFrame.new(6.5, 0, 0)).Position - Vector3.new(0, 7.5, 0), style.stone, style.stoneMat)
	sign(f, ICON[stat] .. " " .. zone.name, cf, Vector3.new(14, 3, 0.6), col)
	-- icono flotante
	local anchor = box(f, Vector3.new(1, 1, 1), CFrame.new(c + Vector3.new(0, 9, 0)), col, M.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 60)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.Parent = anchor
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Text = ICON[stat] .. " Entrena " .. stat
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = col
	l.TextStrokeTransparency = 0
	l.Parent = bb
	-- Dureza va al fondo de la zona de entrenamiento: detrás, un acantilado con una gran cascada del color
	-- del mundo (como la Cascada del Maestro de la granja)
	if stat == "Dureza" and mundo then
		local back = c + Vector3.new(s / 2 + 3, 0, 0)
		block(f, Vector3.new(6, 30, s + 8), back, style.side, style.sideMat)
		block(f, Vector3.new(8, 20, 14), back + Vector3.new(1, 0, -(s / 2 + 2)), style.side2 or style.side, style.sideMat)
		block(f, Vector3.new(8, 16, 12), back + Vector3.new(1, 0, s / 2 + 2), style.side2 or style.side, style.sideMat)
		block(f, Vector3.new(7, 6, 18), back + Vector3.new(0.5, 30, -10), style.stone, style.stoneMat)
		block(f, Vector3.new(7, 4, 12), back + Vector3.new(0.5, 30, 12), style.stone, style.stoneMat)
		local fall = box(f, Vector3.new(0.8, 29, 12), CFrame.new(back + Vector3.new(-3.5, 14.5, 0)), mundo.color, M.Neon,
			{ Name = "Cascada", Transparency = 0.35, CanCollide = false })
		light(fall, mundo.color, 26, 1.6)
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Rate = 14
		mist.Lifetime = NumberRange.new(1.5, 2.5)
		mist.Speed = NumberRange.new(2, 4)
		mist.SpreadAngle = Vector2.new(40, 40)
		mist.EmissionDirection = Enum.NormalId.Bottom
		mist.Size = NumberSequence.new(2, 5)
		mist.Color = ColorSequence.new(mundo.color:Lerp(rgb(255, 255, 255), 0.6))
		mist.Transparency = NumberSequence.new(0.5, 1)
		mist.LightEmission = 0.4
		mist.Parent = fall
		disc(f, 0.55, 16, back + Vector3.new(-10, 0, 0), mundo.color, M.Glass, { Name = "Estanque", Transparency = 0.25 })
	end
	f.Parent = model
	return f
end

-- Marco de portal: dos columnas, dintel y un velo de neón que se atraviesa. Devuelve el velo.
local function portalFrame(parent, cf, color, stone, stoneMat, label)
	local f = Instance.new("Model")
	f.Name = "Portal"
	box(f, Vector3.new(18, 1, 6), cf * CFrame.new(0, 0.5, 0), stone, stoneMat)
	for _, sx in ipairs({ -1, 1 }) do
		box(f, Vector3.new(2.4, 14, 2.4), cf * CFrame.new(sx * 6.5, 8, 0), stone, stoneMat)
		box(f, Vector3.new(3.2, 1, 3.2), cf * CFrame.new(sx * 6.5, 1.5, 0), stone, stoneMat)
		box(f, Vector3.new(3.2, 1, 3.2), cf * CFrame.new(sx * 6.5, 15, 0), stone, stoneMat)
	end
	box(f, Vector3.new(17, 2, 3), cf * CFrame.new(0, 16.5, 0), stone, stoneMat)
	local gem = box(f, Vector3.new(2.4, 2.4, 2.4), cf * CFrame.new(0, 18.6, 0) * CFrame.Angles(0, 0, math.rad(45)), color, M.Neon)
	light(gem, color, 18, 2)
	local veil = box(f, Vector3.new(10.6, 13.6, 0.6), cf * CFrame.new(0, 8.2, 0), color, M.Neon,
		{ Name = "Velo", Transparency = 0.35, CanCollide = false })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = 18
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(0.5, 0)
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Parent = veil
	light(veil, color, 16, 1.5)
	if label then
		sign(f, label, cf * CFrame.new(0, 21.2, 0), Vector3.new(14, 3, 0.6), color)
	end
	f.Parent = parent
	return veil, f
end

-- ===================== REPARTIR ATREZO =====================
-- Busca sitios libres en el anillo [minD, maxD] lejos de zonas, plaza, portal y monumento.
-- Zonas donde no se pone atrezo (plazas, caminos, muros, zonas de entreno, portal y monumento)
local function blocked(mundo, x, z)
	local function inRect(cx, cz, sx, sz)
		return math.abs(x - cx) <= sx / 2 and math.abs(z - cz) <= sz / 2
	end
	if inRect(-100, -60, 84, 98) then return true end -- mercado
	if (Vector2.new(x, z) - Vector2.new(LAYOUT.plaza.X, LAYOUT.plaza.Z)).Magnitude < 32 then return true end
	if (Vector2.new(x, z) - Vector2.new(LAYOUT.portal.X, LAYOUT.portal.Z)).Magnitude < 16 then return true end
	if (Vector2.new(x, z) - Vector2.new(LAYOUT.landmark.X, LAYOUT.landmark.Z)).Magnitude < 42 then return true end
	if inRect(81, 0, 40, 92) then return true end -- plaza de entrenamiento
	if inRect(-41, -50, 46, 14) or inRect(34, -28, 70, 14) or inRect(2.5, -4, 14, 52) or inRect(-11, 20, 46, 14) then
		return true -- caminos
	end
	if math.abs(x + 55) < 4 and z < 2 then return true end -- muros
	if math.abs(x - 60) < 4 then return true end
	if math.abs(z + 1) < 4 and x < 60 then return true end
	for _, zone in pairs(mundo.zones) do
		if inRect(zone.offset.X, zone.offset.Z, zone.size + 14, zone.size + 14) then
			return true
		end
	end
	return false
end

-- Reparte count piezas por la isla (minD/maxD ya no se usan: la isla es rectangular), separadas spacing.
local function scatter(rng, mundo, heightAt, count, _minD, _maxD, spacing, taken, fn)
	local placed, tries = 0, 0
	while placed < count and tries < count * 40 do
		tries += 1
		local x = rng:NextNumber(-HX - RIM + 6, HX + RIM - 6)
		local z = rng:NextNumber(-HZ - RIM + 6, HZ + RIM - 6)
		local ok = heightAt(x, z) ~= nil and heightAt(x + 5, z) ~= nil and heightAt(x - 5, z) ~= nil
			and heightAt(x, z + 5) ~= nil and heightAt(x, z - 5) ~= nil
		if ok and blocked(mundo, x, z) then
			ok = false
		end
		if ok then
			for _, t in ipairs(taken) do
				if (Vector2.new(x, z) - t).Magnitude < spacing then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(taken, Vector2.new(x, z))
			placed += 1
			fn(Vector3.new(x, heightAt(x, z), z), rng)
		end
	end
end

-- ===================== DESIERTO =====================
local SAND = rgb(232, 200, 140)
local SANDSTONE_C = rgb(214, 170, 110)
local GOLD = rgb(255, 200, 60)

local function cactus(f, p, rng)
	local green = rgb(70, 150, 70):Lerp(rgb(110, 170, 80), rng:NextNumber())
	local h = rng:NextInteger(7, 12)
	block(f, Vector3.new(2.2, h, 2.2), p, green, M.Grass)
	for _, side in ipairs({ -1, 1 }) do
		if rng:NextNumber() < 0.75 then
			local y = rng:NextInteger(3, h - 3)
			local up = rng:NextInteger(2, 4)
			block(f, Vector3.new(2.2, 1.8, 1.8), p + Vector3.new(side * 2, y, 0), green, M.Grass)
			block(f, Vector3.new(1.8, up, 1.8), p + Vector3.new(side * 3, y, 0), green, M.Grass)
		end
	end
	if rng:NextNumber() < 0.4 then
		block(f, Vector3.new(1, 0.8, 1), p + Vector3.new(0, h, 0), rgb(255, 110, 160), M.SmoothPlastic)
	end
end

local function palm(f, p, rng)
	local trunk = rgb(150, 110, 70)
	local lean = Vector3.new(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5))
	local top = p
	for i = 0, 7 do
		top = p + Vector3.new(0, i * 1.6, 0) + lean * (i * i * 0.08)
		block(f, Vector3.new(1.6, 1.7, 1.6), top, i % 2 == 0 and trunk or trunk:Lerp(rgb(110, 80, 50), 0.5), M.Wood)
	end
	top += Vector3.new(0, 1.7, 0)
	for k = 0, 5 do
		local yaw = k * 60 + rng:NextNumber(-10, 10)
		local cf = CFrame.new(top) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, 0, -3.4) * CFrame.Angles(math.rad(-22), 0, 0)
		box(f, Vector3.new(2.2, 0.4, 7), cf, rgb(60, 150, 60):Lerp(rgb(100, 180, 70), rng:NextNumber()), M.Grass)
	end
	for k = 0, 2 do
		ball(f, 1.1, top + Vector3.new(math.cos(k * 2.1) * 0.9, -0.6, math.sin(k * 2.1) * 0.9), rgb(110, 70, 40), M.Wood)
	end
end

local function obelisk(f, p)
	block(f, Vector3.new(5, 1.2, 5), p, SANDSTONE_C, SANDSTONE)
	block(f, Vector3.new(2.8, 16, 2.8), p + Vector3.new(0, 1.2, 0), rgb(226, 190, 130), SANDSTONE)
	box(f, Vector3.new(2, 2, 2), CFrame.new(p + Vector3.new(0, 18, 0)) * CFrame.Angles(0, math.rad(45), 0) * CFrame.Angles(math.rad(45), 0, 0),
		GOLD, M.Metal)
	-- jeroglíficos (rayitas oscuras)
	for i = 0, 3 do
		block(f, Vector3.new(1.6, 0.4, 2.9), p + Vector3.new(0, 4 + i * 3, 0), rgb(150, 110, 70), SANDSTONE)
	end
end

local function ruins(f, p, rng)
	local stone = rgb(220, 196, 150)
	for k = 0, rng:NextInteger(2, 3) do
		local q = p + Vector3.new(k * 5 - 5, 0, rng:NextNumber(-1, 1))
		block(f, Vector3.new(3.4, 1, 3.4), q, stone, SANDSTONE)
		block(f, Vector3.new(2.4, rng:NextInteger(3, 10), 2.4), q + Vector3.new(0, 1, 0), stone, SANDSTONE)
	end
	-- columna caída
	box(f, Vector3.new(2.4, 2.4, 8), CFrame.new(p + Vector3.new(2, 1.2, 4)) * CFrame.Angles(0, math.rad(rng:NextNumber(-30, 30)), 0),
		stone, SANDSTONE)
end

local function skull(f, p, rng)
	local bone = rgb(240, 232, 210)
	local yaw = rng:NextNumber(0, 360)
	local cf = CFrame.new(p) * CFrame.Angles(0, math.rad(yaw), 0)
	box(f, Vector3.new(4, 3, 4.6), cf * CFrame.new(0, 1.5, 0), bone, M.SmoothPlastic)
	box(f, Vector3.new(3, 1.4, 2), cf * CFrame.new(0, 0.7, -3), bone, M.SmoothPlastic)
	for _, sx in ipairs({ -1, 1 }) do
		box(f, Vector3.new(1, 1, 0.3), cf * CFrame.new(sx * 0.9, 1.9, -2.2), rgb(40, 30, 25), M.SmoothPlastic)
		box(f, Vector3.new(0.8, 0.8, 4), cf * CFrame.new(sx * 2.4, 3, -1) * CFrame.Angles(math.rad(-30), 0, 0), bone, M.SmoothPlastic)
	end
	for k = 1, 4 do
		box(f, Vector3.new(5, 0.7, 0.7), cf * CFrame.new(0, 0.4, 3 + k * 1.6) * CFrame.Angles(0, 0, math.rad(20)), bone, M.SmoothPlastic)
	end
end

local function desertRock(f, p, rng)
	for k = 1, rng:NextInteger(2, 4) do
		local s = rng:NextNumber(2.5, 6)
		block(f, Vector3.new(s, s * 0.8, s), p + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)),
			SANDSTONE_C:Lerp(rgb(180, 130, 80), rng:NextNumber()), SANDSTONE, rng:NextNumber(0, 90))
	end
end

local function buildDesierto(model, origin, mundo, heightAt, rng)
	local props = Instance.new("Model")
	props.Name = "Atrezo"
	local taken = {}
	-- Monumento: pirámide escalonada con remate de oro y dos obeliscos
	local mon = Instance.new("Model")
	mon.Name = "Monumento"
	local lp = origin + LANDMARK_OFFSET + Vector3.new(0, heightAt(LANDMARK_OFFSET.X, LANDMARK_OFFSET.Z) or 0, 0)
	local y = 0
	for k, w in ipairs({ 48, 40, 32, 24, 16, 8 }) do
		block(mon, Vector3.new(w, 5, w), lp + Vector3.new(0, y, 0), k % 2 == 0 and rgb(226, 190, 130) or SANDSTONE_C, SANDSTONE)
		y += 5
	end
	local cap = block(mon, Vector3.new(4, 4, 4), lp + Vector3.new(0, y, 0), GOLD, M.Neon)
	light(cap, GOLD, 40, 2)
	block(mon, Vector3.new(6, 8, 1), lp + Vector3.new(0, 0, 24), rgb(60, 40, 25), M.Slate) -- puerta
	block(mon, Vector3.new(8, 1, 1.2), lp + Vector3.new(0, 8, 24.1), GOLD, M.Metal)
	-- escalera central
	for k = 0, 5 do
		block(mon, Vector3.new(8, 1, 3), lp + Vector3.new(0, 0, 25.5 + k * 3) - Vector3.new(0, 0, 0), SANDSTONE_C, SANDSTONE)
	end
	obelisk(mon, lp + Vector3.new(-20, 0, 32))
	obelisk(mon, lp + Vector3.new(20, 0, 32))
	mon.Parent = model
	-- Oasis en la explanada, a la izquierda del monumento
	local oz = origin + Vector3.new(-115, 0, 40)
	disc(props, 0.6, 24, oz - Vector3.new(0, 0.2, 0), rgb(230, 210, 150), SANDSTONE)
	disc(props, 0.7, 19, oz - Vector3.new(0, 0.2, 0), rgb(60, 170, 200), M.Glass, { Transparency = 0.15, Reflectance = 0.1 })
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		palm(props, oz + Vector3.new(math.cos(a) * 12.5, 0, math.sin(a) * 12.5), rng)
	end
	table.insert(taken, Vector2.new(-115, 40))
	-- Reparto por la isla
	scatter(rng, mundo, heightAt, 18, 26, 112, 10, taken, function(p, r)
		cactus(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 6, 60, 110, 16, taken, function(p, r)
		palm(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 4, 70, 110, 20, taken, function(p, r)
		ruins(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 3, 70, 108, 22, taken, function(p)
		obelisk(props, origin + p)
	end)
	scatter(rng, mundo, heightAt, 4, 40, 110, 16, taken, function(p, r)
		skull(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 12, 30, 115, 9, taken, function(p, r)
		desertRock(props, origin + p, r)
	end)
	props.Parent = model
	weather(model, origin + Vector3.new(0, 4, 0), { rate = 25, speed = NumberRange.new(6, 12), dir = Enum.NormalId.Right,
		color = rgb(240, 210, 160), size = NumberSequence.new(0.25), life = NumberRange.new(4, 7),
		accel = Vector3.new(0, 0.4, 0) })
end

-- ===================== TUNDRA =====================
local function pine(f, p, rng)
	local s = rng:NextNumber(0.8, 1.3)
	block(f, Vector3.new(1.8, 4 * s, 1.8), p, rgb(95, 65, 40), M.Wood)
	local y = 3 * s
	local leaf = rgb(40, 100, 70):Lerp(rgb(30, 80, 60), rng:NextNumber())
	for _, w in ipairs({ 10, 7.6, 5.4, 3.2 }) do
		w *= s
		block(f, Vector3.new(w, 2.8 * s, w), p + Vector3.new(0, y, 0), leaf, M.Grass, 45 * rng:NextInteger(0, 1))
		block(f, Vector3.new(w * 0.86, 0.7, w * 0.86), p + Vector3.new(0, y + 2.8 * s, 0), rgb(245, 250, 255), SNOW)
		y += 2.6 * s
	end
end

local function iceCrystal(f, p, rng)
	local c = rgb(150, 225, 255):Lerp(rgb(200, 240, 255), rng:NextNumber())
	for k = 1, rng:NextInteger(3, 5) do
		local h = rng:NextNumber(4, 12)
		local w = rng:NextNumber(1.4, 2.6)
		local cf = CFrame.new(p) * CFrame.Angles(math.rad(rng:NextNumber(-25, 25)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-25, 25)))
			* CFrame.new(0, h / 2 - 0.5, 0)
		box(f, Vector3.new(w, h, w), cf, c, ICE, { Transparency = 0.15 })
	end
	local glow = block(f, Vector3.new(1, 1, 1), p, c, M.Neon)
	light(glow, c, 10, 1)
end

local function igloo(f, p, rng)
	local cf = CFrame.new(p) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	ball(f, 13, p, rgb(240, 248, 255), SNOW)
	box(f, Vector3.new(5, 5, 6), cf * CFrame.new(0, 2.5, -6.5), rgb(235, 244, 255), SNOW)
	box(f, Vector3.new(3, 3.6, 0.4), cf * CFrame.new(0, 1.8, -9.6), rgb(40, 50, 70), M.SmoothPlastic)
	-- rayas de bloques de hielo
	for _, y in ipairs({ 2, 4 }) do
		disc(f, 0.2, 12.6 - y * 0.6, p + Vector3.new(0, y, 0), rgb(200, 225, 245), SNOW)
	end
end

local function snowman(f, p, rng)
	local yaw = rng:NextNumber(0, 360)
	local cf = CFrame.new(p) * CFrame.Angles(0, math.rad(yaw), 0)
	ball(f, 5, p + Vector3.new(0, 2.2, 0), rgb(250, 252, 255), SNOW)
	ball(f, 3.8, p + Vector3.new(0, 5.6, 0), rgb(250, 252, 255), SNOW)
	ball(f, 2.8, p + Vector3.new(0, 8.2, 0), rgb(250, 252, 255), SNOW)
	box(f, Vector3.new(0.4, 0.4, 1.6), cf * CFrame.new(0, 8.2, -1.8), rgb(255, 140, 40), M.SmoothPlastic)
	for _, sx in ipairs({ -1, 1 }) do
		box(f, Vector3.new(0.4, 0.4, 0.3), cf * CFrame.new(sx * 0.5, 8.7, -1.3), rgb(30, 30, 35), M.SmoothPlastic)
		box(f, Vector3.new(3, 0.3, 0.3), cf * CFrame.new(sx * 2.8, 6.2, 0) * CFrame.Angles(0, 0, math.rad(sx * 25)), rgb(90, 60, 35), M.Wood)
	end
	box(f, Vector3.new(2.4, 0.3, 2.4), cf * CFrame.new(0, 9.5, 0), rgb(40, 40, 50), M.Fabric)
	box(f, Vector3.new(1.8, 1.4, 1.8), cf * CFrame.new(0, 10.3, 0), rgb(40, 40, 50), M.Fabric)
	box(f, Vector3.new(3, 0.5, 3), cf * CFrame.new(0, 7, 0), rgb(200, 50, 50), M.Fabric)
end

local function mammoth(f, p, rng)
	local bone = rgb(235, 228, 210)
	local cf = CFrame.new(p) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	box(f, Vector3.new(5, 4, 5), cf * CFrame.new(0, 2, 0), bone, M.SmoothPlastic)
	for _, sx in ipairs({ -1, 1 }) do
		-- colmillo curvado en 4 tramos
		local c = cf * CFrame.new(sx * 1.6, 1.5, -2.5)
		for k = 1, 4 do
			c = c * CFrame.Angles(math.rad(-22), 0, 0) * CFrame.new(0, 0, -1.6)
			box(f, Vector3.new(0.9, 0.9, 2), c, bone, M.SmoothPlastic)
		end
	end
	for k = 1, 5 do
		box(f, Vector3.new(7, 0.8, 0.8), cf * CFrame.new(0, 2.2, 3 + k * 1.8) * CFrame.Angles(0, 0, math.rad(15)), bone, M.SmoothPlastic)
	end
	block(f, Vector3.new(1.4, 1, 10), (cf * CFrame.new(0, 0, 7.5)).Position, bone, M.SmoothPlastic, 0)
end

local function buildTundra(model, origin, mundo, heightAt, rng)
	local props = Instance.new("Model")
	props.Name = "Atrezo"
	local taken = {}
	-- Monumento: fortaleza de cristales de hielo gigantes sobre una roca nevada
	local mon = Instance.new("Model")
	mon.Name = "Monumento"
	local lp = origin + LANDMARK_OFFSET + Vector3.new(0, heightAt(LANDMARK_OFFSET.X, LANDMARK_OFFSET.Z) or 0, 0)
	block(mon, Vector3.new(36, 4, 30), lp, rgb(120, 135, 155), ROCK)
	block(mon, Vector3.new(34, 1, 28), lp + Vector3.new(0, 4, 0), rgb(245, 250, 255), SNOW)
	for _, sp in ipairs({ { 0, 0, 38, 7, 0 }, { -9, 3, 26, 5.5, -14 }, { 9, -2, 28, 5.5, 12 }, { -15, -6, 18, 4.5, -22 },
		{ 15, 5, 20, 4.5, 20 }, { 4, 9, 14, 3.5, 8 } }) do
		local cf = CFrame.new(lp + Vector3.new(sp[1], 4, sp[2])) * CFrame.Angles(0, math.rad(sp[5] * 3), math.rad(sp[5]))
			* CFrame.new(0, sp[3] / 2, 0)
		box(mon, Vector3.new(sp[4], sp[3], sp[4]), cf, rgb(150, 220, 255), ICE, { Transparency = 0.1 })
		box(mon, Vector3.new(sp[4] * 0.5, sp[3] * 0.9, sp[4] * 0.5), cf, rgb(200, 245, 255), M.Neon, { Transparency = 0.4 })
	end
	local core = block(mon, Vector3.new(1, 1, 1), lp + Vector3.new(0, 12, 0), rgb(150, 220, 255), M.Neon, 0,
		{ Transparency = 1 })
	light(core, rgb(150, 220, 255), 50, 3)
	mon.Parent = model
	-- Lago helado en la explanada, a la derecha del monumento
	local lz = origin + Vector3.new(25, 0, 80)
	block(props, Vector3.new(26, 0.5, 18), lz - Vector3.new(0, 0.1, 0), rgb(170, 220, 245), ICE, 10, { Reflectance = 0.25 })
	block(props, Vector3.new(30, 0.4, 22), lz - Vector3.new(0, 0.2, 0), rgb(240, 248, 255), SNOW, 10)
	table.insert(taken, Vector2.new(25, 80))
	scatter(rng, mundo, heightAt, 30, 26, 116, 10, taken, function(p, r)
		pine(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 12, 30, 112, 12, taken, function(p, r)
		iceCrystal(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 3, 70, 108, 26, taken, function(p, r)
		igloo(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 4, 30, 100, 14, taken, function(p, r)
		snowman(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 2, 70, 108, 24, taken, function(p, r)
		mammoth(props, origin + p, r)
	end)
	props.Parent = model
	weather(model, origin + Vector3.new(0, 70, 0), { rate = 140, speed = NumberRange.new(5, 8), dir = Enum.NormalId.Bottom,
		size = NumberSequence.new(0.35), life = NumberRange.new(10, 14), accel = Vector3.new(1.5, 0, 0.5) })
end

-- ===================== VOLCÁN =====================
local LAVA = rgb(255, 110, 30)
local OBSIDIAN = rgb(28, 22, 34)

local function lavaStrip(f, a, b, width)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(mid, b) * CFrame.new(0, 0.02, 0)
	local p = box(f, Vector3.new(width, 0.25, len + width * 0.6), cf, LAVA, M.Neon)
	box(f, Vector3.new(width + 2.4, 0.2, len + width), cf * CFrame.new(0, -0.05, 0), rgb(60, 30, 25), CRACKED)
	return p
end

local function obsidianSpike(f, p, rng)
	for k = 1, rng:NextInteger(2, 4) do
		local h = rng:NextNumber(5, 14)
		local w = rng:NextNumber(1.5, 3)
		local cf = CFrame.new(p + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)))
			* CFrame.Angles(math.rad(rng:NextNumber(-18, 18)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-18, 18)))
			* CFrame.new(0, h / 2 - 0.5, 0)
		box(f, Vector3.new(w, h, w), cf, OBSIDIAN, M.Glass, { Reflectance = 0.15 })
	end
end

local function charredTree(f, p, rng)
	local h = rng:NextNumber(7, 11)
	block(f, Vector3.new(1.6, h, 1.6), p, rgb(35, 28, 26), M.Wood)
	for k = 1, 3 do
		local y = h * (0.45 + k * 0.15)
		local yaw = rng:NextNumber(0, 360)
		local cf = CFrame.new(p + Vector3.new(0, y, 0)) * CFrame.Angles(0, math.rad(yaw), math.rad(50)) * CFrame.new(0, 1.8, 0)
		box(f, Vector3.new(0.8, 3.6, 0.8), cf, rgb(35, 28, 26), M.Wood)
		if rng:NextNumber() < 0.5 then
			box(f, Vector3.new(0.6, 0.6, 0.6), cf * CFrame.new(0, 1.9, 0), LAVA, M.Neon)
		end
	end
end

local function lavaPool(f, p, rng)
	local d = rng:NextNumber(7, 12)
	disc(f, 0.6, d + 3, p - Vector3.new(0, 0.1, 0), rgb(50, 40, 40), BASALT)
	local l = disc(f, 0.7, d, p - Vector3.new(0, 0.1, 0), LAVA, M.Neon)
	light(l, LAVA, d * 1.6, 2)
	if rng:NextNumber() < 0.5 then
		local s = Instance.new("Smoke")
		s.Color = rgb(70, 60, 60)
		s.Opacity = 0.15
		s.RiseVelocity = 4
		s.Size = 4
		s.Parent = l
	end
end

local function glowRock(f, p, rng)
	local s = rng:NextNumber(3, 6)
	local yaw = rng:NextNumber(0, 90)
	block(f, Vector3.new(s, s * 0.9, s), p, rgb(55, 45, 45), BASALT, yaw)
	block(f, Vector3.new(s + 0.1, 0.25, 0.35), p + Vector3.new(0, s * 0.45, 0), LAVA, M.Neon, yaw + 20)
end

local function buildVolcan(model, origin, mundo, heightAt, rng)
	local props = Instance.new("Model")
	props.Name = "Atrezo"
	local taken = {}
	-- Monumento: volcán escalonado con cráter de lava, humo y fuego
	local mon = Instance.new("Model")
	mon.Name = "Monumento"
	local lp = origin + LANDMARK_OFFSET + Vector3.new(0, heightAt(LANDMARK_OFFSET.X, LANDMARK_OFFSET.Z) or 0, 0)
	local y = 0
	for k, w in ipairs({ 56, 48, 40, 33, 27, 22, 18 }) do
		local c = rgb(70, 55, 52):Lerp(rgb(45, 35, 35), k / 7)
		block(mon, Vector3.new(w, 5, w), lp + Vector3.new(0, y, 0), c, BASALT, k * 7)
		y += 5
	end
	-- borde del cráter (anillo de 4 muros) y lava dentro
	for k = 0, 3 do
		local cf = CFrame.new(lp + Vector3.new(0, y + 1.5, 0)) * CFrame.Angles(0, math.rad(k * 90 + 49), 0) * CFrame.new(0, 0, 7.5)
		box(mon, Vector3.new(16, 3, 3), cf, rgb(40, 32, 32), BASALT)
	end
	local crater = block(mon, Vector3.new(13, 0.6, 13), lp + Vector3.new(0, y, 0), LAVA, M.Neon, 49)
	light(crater, LAVA, 60, 4)
	fire(crater, LAVA, 16)
	local sm = Instance.new("Smoke")
	sm.Color = rgb(60, 50, 50)
	sm.Opacity = 0.35
	sm.RiseVelocity = 12
	sm.Size = 24
	sm.Parent = crater
	-- coladas de lava por la ladera delantera
	for k = 0, 6 do
		block(mon, Vector3.new(4, 5.2, 1), lp + Vector3.new(-3, k * 5 - 0.1, 28 - k * 4 - 0.4), LAVA, M.Neon)
	end
	mon.Parent = model
	-- Ríos de lava que bajan del volcán y rodean la isla por los lados
	local rivers = Instance.new("Model")
	rivers.Name = "RiosLava"
	local paths = {
		{ Vector3.new(-71, 0, 72), Vector3.new(-93, 0, 88), Vector3.new(-123, 0, 100), Vector3.new(-146, 0, 116) },
		{ Vector3.new(-19, 0, 72), Vector3.new(7, 0, 82), Vector3.new(35, 0, 80), Vector3.new(55, 0, 100) },
	}
	for _, path in ipairs(paths) do
		for k = 1, #path - 1 do
			local a, b = path[k], path[k + 1]
			local ha = heightAt(a.X, a.Z) or 0
			local hb = heightAt(b.X, b.Z) or 0
			local strip = lavaStrip(rivers, origin + a + Vector3.new(0, math.max(ha, hb), 0), origin + b + Vector3.new(0, math.max(ha, hb), 0), 5)
			light(strip, LAVA, 20, 1.5)
			table.insert(taken, Vector2.new((a.X + b.X) / 2, (a.Z + b.Z) / 2))
		end
	end
	rivers.Parent = model
	scatter(rng, mundo, heightAt, 12, 28, 114, 12, taken, function(p, r)
		obsidianSpike(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 14, 26, 114, 10, taken, function(p, r)
		charredTree(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 6, 30, 108, 18, taken, function(p, r)
		lavaPool(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 14, 26, 116, 9, taken, function(p, r)
		glowRock(props, origin + p, r)
	end)
	props.Parent = model
	weather(model, origin + Vector3.new(0, -2, 0), { rate = 50, speed = NumberRange.new(3, 6), dir = Enum.NormalId.Top,
		color = rgb(255, 140, 50), glow = 1, size = NumberSequence.new(0.3, 0), life = NumberRange.new(5, 9),
		accel = Vector3.new(0.5, 0.6, 0) })
end

-- ===================== COSMOS =====================
local function crystal(f, p, rng)
	local c = ({ rgb(255, 90, 220), rgb(90, 220, 255), rgb(170, 110, 255) })[rng:NextInteger(1, 3)]
	for k = 1, rng:NextInteger(3, 5) do
		local h = rng:NextNumber(4, 11)
		local w = rng:NextNumber(1.2, 2.4)
		local cf = CFrame.new(p) * CFrame.Angles(math.rad(rng:NextNumber(-28, 28)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-28, 28)))
			* CFrame.new(0, h / 2 - 0.5, 0)
		box(f, Vector3.new(w, h, w), cf, c, M.Neon, { Transparency = 0.1 })
	end
	local g = block(f, Vector3.new(0.5, 0.5, 0.5), p, c, M.Neon)
	light(g, c, 14, 1.5)
end

local function alienShroom(f, p, rng)
	local h = rng:NextNumber(4, 9)
	local cap = ({ rgb(90, 255, 180), rgb(255, 120, 200), rgb(120, 170, 255) })[rng:NextInteger(1, 3)]
	block(f, Vector3.new(1.6, h, 1.6), p, rgb(220, 210, 240), M.SmoothPlastic)
	local w = h * 0.9 + 2
	block(f, Vector3.new(w, 1.6, w), p + Vector3.new(0, h, 0), cap, M.Neon, 45)
	block(f, Vector3.new(w * 0.6, 1.2, w * 0.6), p + Vector3.new(0, h + 1.6, 0), cap, M.Neon, 0)
	for k = 1, 3 do
		local a = rng:NextNumber(0, math.pi * 2)
		block(f, Vector3.new(0.8, 0.3, 0.8), p + Vector3.new(math.cos(a) * w * 0.3, h + 2.8, math.sin(a) * w * 0.3), rgb(255, 255, 255), M.Neon)
	end
end

local function satellite(f, p, rng)
	local metal = rgb(190, 195, 210)
	local yaw = rng:NextNumber(0, 360)
	block(f, Vector3.new(5, 1, 5), p, rgb(80, 80, 95), M.DiamondPlate)
	block(f, Vector3.new(1.2, 7, 1.2), p + Vector3.new(0, 1, 0), metal, M.Metal)
	local cf = CFrame.new(p + Vector3.new(0, 9, 0)) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-35), 0, 0)
	box(f, Vector3.new(0.6, 10, 10), cf * CFrame.Angles(0, math.rad(90), 0), metal, M.Metal, { Shape = Enum.PartType.Cylinder })
	box(f, Vector3.new(0.4, 0.4, 4), cf * CFrame.new(0, 0, -2), rgb(120, 120, 130), M.Metal)
	local tip = box(f, Vector3.new(0.8, 0.8, 0.8), cf * CFrame.new(0, 0, -4.2), rgb(255, 60, 60), M.Neon)
	light(tip, rgb(255, 60, 60), 8, 1)
end

local function islet(f, center, rng)
	-- trozo de roca flotante con un cristal encima
	local s = rng:NextNumber(6, 10)
	box(f, Vector3.new(s, 2, s), CFrame.new(center), rgb(90, 70, 140), M.Slate)
	box(f, Vector3.new(s * 0.7, 3, s * 0.7), CFrame.new(center - Vector3.new(0, 2.5, 0)), rgb(50, 38, 85), M.Slate)
	box(f, Vector3.new(s * 0.35, 3, s * 0.35), CFrame.new(center - Vector3.new(0, 5.5, 0)), rgb(40, 30, 70), M.Slate)
	crystal(f, center + Vector3.new(0, 1, 0), rng)
end

local function buildCosmos(model, origin, mundo, heightAt, rng)
	local props = Instance.new("Model")
	props.Name = "Atrezo"
	local taken = {}
	-- Monumento: planeta gigante con anillo y una luna, flotando sobre un pedestal
	local mon = Instance.new("Model")
	mon.Name = "Monumento"
	local lp = origin + LANDMARK_OFFSET + Vector3.new(0, heightAt(LANDMARK_OFFSET.X, LANDMARK_OFFSET.Z) or 0, 0)
	block(mon, Vector3.new(22, 2, 22), lp, rgb(60, 45, 100), M.Slate, 45)
	block(mon, Vector3.new(14, 1, 14), lp + Vector3.new(0, 2, 0), rgb(170, 110, 255), M.Neon, 45)
	local center = lp + Vector3.new(0, 34, 0)
	local planet = ball(mon, 34, center, rgb(255, 150, 90), M.SmoothPlastic)
	-- franjas del planeta (discos finos)
	for k, yy in ipairs({ -8, 0, 7 }) do
		local d = math.sqrt(math.max(0, 17 * 17 - yy * yy)) * 2 + 0.4
		disc(mon, 2.4, d, center + Vector3.new(0, yy - 1.2, 0), k == 2 and rgb(255, 210, 140) or rgb(220, 100, 80), M.SmoothPlastic)
	end
	local ringCF = CFrame.new(center) * CFrame.Angles(math.rad(18), 0, math.rad(12))
	box(mon, Vector3.new(0.5, 62, 62), ringCF * CFrame.Angles(0, 0, math.rad(90)), rgb(200, 170, 255), M.Neon,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0.45, CanCollide = false })
	box(mon, Vector3.new(0.6, 50, 50), ringCF * CFrame.Angles(0, 0, math.rad(90)), rgb(40, 25, 70), M.SmoothPlastic,
		{ Shape = Enum.PartType.Cylinder, CanCollide = false })
	ball(mon, 9, center + Vector3.new(30, 14, 10), rgb(210, 210, 225), M.Slate)
	light(planet, rgb(255, 170, 110), 60, 2)
	mon.Parent = model
	scatter(rng, mundo, heightAt, 16, 26, 114, 11, taken, function(p, r)
		crystal(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 16, 26, 112, 10, taken, function(p, r)
		alienShroom(props, origin + p, r)
	end)
	scatter(rng, mundo, heightAt, 3, 70, 108, 24, taken, function(p, r)
		satellite(props, origin + p, r)
	end)
	-- islotes flotando alrededor
	for k = 1, 9 do
		local a = k / 9 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local d = rng:NextNumber(28, 55) -- por fuera del borde de la isla
		islet(props, origin + Vector3.new(math.cos(a) * (HX + RIM + d), rng:NextNumber(8, 40), math.sin(a) * (HZ + RIM + d)), rng)
	end
	props.Parent = model
	weather(model, origin + Vector3.new(0, 12, 0), { rate = 30, speed = NumberRange.new(0.5, 1.5), dir = Enum.NormalId.Top,
		color = rgb(220, 200, 255), glow = 1, size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 0) }), life = NumberRange.new(6, 10) })
end

-- ===================== ESTILOS =====================
local STYLES = {
	Desierto = {
		top = SAND, top2 = rgb(240, 212, 155), topMat = M.Sand, rim = rgb(225, 185, 120),
		side = rgb(200, 150, 95), side2 = rgb(175, 120, 75), sideMat = SANDSTONE,
		plaza = rgb(214, 180, 125), plazaMat = SANDSTONE, path = rgb(205, 170, 115),
		stone = rgb(200, 160, 105), stoneMat = SANDSTONE, pad = rgb(205, 170, 115),
		hill = 9, bump = 6, build = buildDesierto, seed = 11,
	},
	Tundra = {
		top = rgb(242, 248, 255), top2 = rgb(225, 238, 250), topMat = SNOW, rim = rgb(210, 230, 245),
		side = rgb(120, 140, 165), side2 = rgb(90, 110, 140), sideMat = ROCK,
		plaza = rgb(180, 210, 235), plazaMat = ICE, path = rgb(205, 225, 240),
		stone = rgb(130, 150, 175), stoneMat = ROCK, pad = rgb(170, 205, 230), padMat = ICE,
		hill = 8, bump = 5, build = buildTundra, seed = 23,
	},
	Volcan = {
		top = rgb(70, 58, 55), top2 = rgb(52, 42, 42), topMat = BASALT, rim = rgb(120, 50, 30),
		side = rgb(45, 35, 35), side2 = rgb(30, 24, 26), sideMat = BASALT,
		plaza = rgb(90, 75, 70), plazaMat = M.Slate, path = rgb(80, 66, 62),
		stone = rgb(60, 50, 50), stoneMat = BASALT, pad = rgb(85, 70, 65),
		hill = 7, bump = 5, build = buildVolcan, seed = 37,
	},
	Cosmos = {
		top = rgb(75, 60, 130), top2 = rgb(60, 48, 110), topMat = M.Slate, rim = rgb(170, 110, 255),
		side = rgb(45, 34, 80), side2 = rgb(30, 22, 58), sideMat = M.Slate,
		plaza = rgb(40, 32, 70), plazaMat = M.Glass, path = rgb(55, 44, 95),
		stone = rgb(95, 80, 150), stoneMat = M.Marble, pad = rgb(50, 40, 85),
		hill = 6, bump = 4, build = buildCosmos, seed = 51,
	},
}

-- ===================== API =====================
local spawns = {}

function BiomeBuilder.SpawnCFrame(id)
	if spawns[id] then
		return spawns[id]
	end
	local p = Config.FarmSpawn or Vector3.new(0, 4, 12)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

local function buildHub(root, onHub)
	local hp = Config.HubPortal
	if not hp then
		return
	end
	-- Mira hacia la plaza del lobby (donde apareces)
	local plaza = (Config.Map and Config.Map.Spawn) or Vector3.new(0, 0, 20)
	local cf = CFrame.lookAt(hp, Vector3.new(plaza.X, hp.Y, plaza.Z))
	local veil, f = portalFrame(root, cf, rgb(120, 200, 255), rgb(120, 118, 115), M.Cobblestone, "🌍 PORTAL DE MUNDOS")
	f.Name = "PortalMundos"
	-- 4 gemas con el color de cada mundo alrededor del portal
	local k = 0
	for _, biome in ipairs(Config.Biomes) do
		local mundo = Config.Mundos[biome.id]
		if mundo then
			local pos = (cf * CFrame.new(-7.5 + k * 5, 0, -4.5)).Position
			block(f, Vector3.new(2, 2.5, 2), pos, rgb(120, 118, 115), M.Cobblestone)
			local g = box(f, Vector3.new(1.4, 1.4, 1.4), CFrame.new(pos + Vector3.new(0, 3.6, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
				mundo.color, M.Neon)
			light(g, mundo.color, 8, 1)
			k += 1
		end
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PortalMundos"
	prompt.ActionText = "Viajar a otro mundo"
	prompt.ObjectText = "Portal de Mundos"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = veil
	if onHub then
		veil.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				onHub(player)
			end
		end)
	end
end

function BiomeBuilder.Build(onReturn, onHub)
	local old = workspace:FindFirstChild("Mundos")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Mundos"
	root.Parent = workspace
	buildHub(root, onHub)

	for _, biome in ipairs(Config.Biomes) do
		local mundo = Config.Mundos[biome.id]
		local style = STYLES[biome.id]
		if mundo and style then
			local model = Instance.new("Model")
			model.Name = biome.id
			local origin = mundo.origin
			local rng = Random.new(style.seed)
			local heightAt = buildGround(model, origin, mundo.radius, style, style.seed)
			buildPlaza(model, origin, mundo, biome, style)
			local zones = Instance.new("Folder")
			zones.Name = "Zonas"
			zones.Parent = model
			for stat, zone in pairs(mundo.zones) do
				buildZone(zones, origin, stat, zone, style, mundo)
			end
			style.build(model, origin, mundo, heightAt, rng)
			-- portal de vuelta (de espaldas al spawn: al llegar ves la plaza y el monumento)
			local pcf = CFrame.lookAt(origin + LAYOUT.portal, origin + Vector3.new(LAYOUT.plaza.X, 0, LAYOUT.plaza.Z))
			local veil = portalFrame(model, pcf, rgb(120, 220, 120), style.stone, style.stoneMat, "🏠 VOLVER A LA GRANJA")
			veil.Parent.Name = "PortalVuelta"
			if onReturn then
				veil.Touched:Connect(function(hit)
					local player = Players:GetPlayerFromCharacter(hit.Parent)
					if player then
						onReturn(player)
					end
				end)
			end
			local sp = origin + SPAWN_OFFSET + Vector3.new(0, 3.5, 0)
			spawns[biome.id] = CFrame.lookAt(sp, sp + Vector3.new(0, 0, -1))
			local marker = box(model, Vector3.new(4, 1, 4), CFrame.new(origin + SPAWN_OFFSET + Vector3.new(0, 0.2, 0)),
				mundo.color, M.Neon, { Name = "Spawn", Transparency = 0.5, CanCollide = false })
			marker.CanQuery = false
			model.Parent = root
			task.wait() -- cede entre islas
		end
	end

	-- Red de seguridad: si alguien se cae de una isla, vuelve a su spawn
	task.spawn(function()
		while root.Parent do
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp and not hrp.Anchored then
					for id, mundo in pairs(Config.Mundos) do
						local rel = hrp.Position - mundo.origin
						if math.abs(rel.X) < mundo.radius + 200 and math.abs(rel.Z) < mundo.radius + 200 and rel.Y < -70 then
							hrp.AssemblyLinearVelocity = Vector3.zero
							char:PivotTo(spawns[id])
						end
					end
				end
			end
			task.wait(0.5)
		end
	end)
	return root
end

return BiomeBuilder
