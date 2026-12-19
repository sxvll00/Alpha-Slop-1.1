-- ModuleScript: ServerScriptService/Pasillo
-- Construye (después de MapBuilder) el PASILLO DE LANZAMIENTO que sale del norte del lobby, al estilo
-- "pasillo de cuadros": suelo ancho de baldosas con studs, muros altos de cuadros naranjas con remate verde
-- y 5 zonas grandes, cada una con su puerta, su color de suelo y su decorado:
--   🌿 Prado → 🌴 Selva → 🏜️ Desierto → ❄️ Tundra → 🌋 Volcán → 🏴‍☠️ Piratas → 🧟 Zombis → 👻 Fantasmas
--   → 🍭 Dulces → 🌊 Abismo → 💎 Cristal → 🤖 Robots → 🌌 Galaxia → 🐊 Pantano → 🏯 Samurái → 🤠 Oeste
--   → 🦖 Dinos → 🍄 Setas → ☁️ Cielo → 🧸 Juguetes → ⚡ Olimpo → 🌈 Arcoíris → 🕳️ Agujero Negro
-- En la entrada: el BORDE DE DESPEGUE (al pisarlo te montas en tu criatura; lo detecta GameServer)
-- y una barrera invisible para que no se pueda entrar andando.
-- Medidas en Config.Pasillo; zonas y criaturas en Config.Biomes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))

local Pasillo = {}

local P = Config.Pasillo
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local WALL_A = rgb(228, 152, 94)
local WALL_B = rgb(206, 124, 66)
local WALL_TOP = rgb(76, 205, 60)
local THICK = 4
local CX, HALF = P.CentroX, P.Ancho / 2
local LANE = 9 -- carril central libre (por ahí aterrizas)

-- =====================================================================
-- HELPERS
-- =====================================================================
local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function studs(p, allFaces)
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	if allFaces then
		for _, face in ipairs({ "Front", "Back", "Left", "Right" }) do
			p[face .. "Surface"] = Enum.SurfaceType.Studs
		end
	end
	return p
end

-- Bloque con studs apoyado en el suelo (pos = centro de la base)
local function cube(parent, name, size, pos, color, rot)
	return studs(part(parent, { Name = name, Size = size, Color = color,
		CFrame = CFrame.new(pos + Vector3.new(0, size.Y / 2, 0)) * (rot or CFrame.identity) }), true)
end

local function ball(parent, name, size, pos, color, mat)
	return part(parent, { Name = name, Shape = Enum.PartType.Ball, Size = Vector3.one * size, CFrame = CFrame.new(pos),
		Color = color, Material = mat or Enum.Material.SmoothPlastic, CanCollide = false })
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Parent = parent
	return e
end

local function light(parent, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = parent
	return l
end

local function surfaceText(p, face, txt, color, ppS)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppS or 20
	sg.LightInfluence = 0
	sg.Parent = p
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.Text = txt
	l.Parent = sg
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.Color = rgb(20, 20, 35)
	s.Parent = l
	return l
end

-- Texto grande pintado en el suelo (como "ZONA SEGURA")
local function floorText(parent, z, txt, color, width)
	local p = part(parent, { Name = "TextoSuelo", Size = Vector3.new(width or P.Ancho * 0.7, 0.05, 12), CFrame = CFrame.new(CX, 0.03, z),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	surfaceText(p, Enum.NormalId.Top, txt, color, 12)
	return p
end

-- Punto al azar en los laterales (el carril central queda libre)
local function sidePoint(rng, zs, ze, margin)
	margin = margin or 4
	local side = rng:NextNumber() < 0.5 and -1 or 1
	local x = CX + side * rng:NextNumber(LANE, HALF - margin)
	return Vector3.new(x, 0, rng:NextNumber(ze + 6, zs - 6))
end

-- =====================================================================
-- MUROS de cuadros (como en las fotos)
-- =====================================================================
local function wall(parent, a: Vector3, b: Vector3)
	local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = dir.Magnitude
	if len < 1 then
		return
	end
	dir = dir.Unit
	local cols = math.max(1, math.floor(len / P.Baldosa + 0.5))
	local rows = math.max(1, math.floor(P.AltoMuro / P.Baldosa + 0.5))
	local tw, th = len / cols, P.AltoMuro / rows
	local rot = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(90), 0)
	-- F9 (optimización, mismo aspecto): una losa entera del color A y encima solo los cuadros del color B,
	-- un pelín más gruesos (+0,04) para que tapen la losa sin parpadeos. La mitad de piezas que antes.
	-- (en trozos: una pieza no puede medir más de 2048 studs)
	local nSlab = math.ceil(len / 2000)
	for k = 0, nSlab - 1 do
		local sl = len / nSlab
		studs(part(parent, { Name = "Muro", Size = Vector3.new(sl, P.AltoMuro, THICK),
			CFrame = CFrame.new(a + dir * (sl * (k + 0.5)) + Vector3.new(0, P.AltoMuro / 2, 0)) * rot, Color = WALL_A }), true)
	end
	for c = 0, cols - 1 do
		for r = 0, rows - 1 do
			if (c + r) % 2 == 1 then
				studs(part(parent, { Name = "Muro", Size = Vector3.new(tw, th, THICK + 0.04),
					CFrame = CFrame.new(a + dir * (tw * (c + 0.5)) + Vector3.new(0, th * (r + 0.5), 0)) * rot,
					Color = WALL_B }), true)
			end
		end
	end
	-- F9: el remate también en trozos (antes medía más de 2048 studs y Roblox lo recortaba: faltaba al fondo)
	for k = 0, nSlab - 1 do
		local sl = len / nSlab
		local extra = (k == 0 or k == nSlab - 1) and THICK / 2 or 0
		local off = (k == 0 and -THICK / 4 or 0) + (k == nSlab - 1 and THICK / 4 or 0)
		studs(part(parent, { Name = "RemateMuro", Size = Vector3.new(sl + extra * (nSlab == 1 and 2 or 1), 3, THICK + 2),
			CFrame = CFrame.new(a + dir * (sl * (k + 0.5) + (nSlab == 1 and 0 or off)) + Vector3.new(0, P.AltoMuro + 1.5, 0)) * rot,
			Color = WALL_TOP }), true)
	end
end

-- =====================================================================
-- SUELO de cuadros con studs
-- =====================================================================
local function checkerFloor(parent, zs, ze, colA, colB, extraStart)
	local T = P.BaldosaSuelo
	local w = P.Ancho + THICK * 2
	local cols = math.max(1, math.floor(w / T + 0.5))
	local tw = w / cols
	local len = zs - ze + (extraStart or 0)
	local rows = math.max(1, math.floor(len / T + 0.5))
	local tl = len / rows
	local top = zs + (extraStart or 0)
	-- F9: losa entera del color A + solo los cuadros B (0,02 más altos). Mismo aspecto, la mitad de piezas.
	local nSlab = math.ceil(len / 2000) -- (una pieza no puede medir más de 2048 studs)
	for k = 0, nSlab - 1 do
		local sl = len / nSlab
		studs(part(parent, { Name = "Suelo", Size = Vector3.new(w, 4, sl), CFrame = CFrame.new(CX, -2, top - sl * (k + 0.5)), Color = colA }))
	end
	for c = 0, cols - 1 do
		for r = 0, rows - 1 do
			if (c + r) % 2 == 1 then
				studs(part(parent, { Name = "Suelo", Size = Vector3.new(tw, 4.04, tl),
					CFrame = CFrame.new(CX - w / 2 + tw * (c + 0.5), -2, top - tl * (r + 0.5)), Color = colB }))
			end
		end
	end
end

-- =====================================================================
-- PUERTA de cada zona: dos torres de bloques del color de la zona + viga con cartel
-- =====================================================================
local function corto(n)
	local u = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, x in ipairs(u) do
		if n >= x[1] then
			return (string.gsub(string.format("%.1f", n / x[1]), "%.0$", "")) .. x[2]
		end
	end
	return tostring(n)
end

local function gateway(parent, z, biome, i, colA, colB)
	local h = 38
	for _, sx in ipairs({ -1, 1 }) do
		local x = CX + sx * (HALF - 5)
		for k = 0, 5 do
			cube(parent, "TorrePuerta", Vector3.new(8, h / 6, 8), Vector3.new(x, k * h / 6, z), k % 2 == 0 and colA or colB)
		end
		local orb = ball(parent, "LuzPuerta", 4, Vector3.new(x, h + 3, z), biome.color, Enum.Material.Neon)
		light(orb, biome.color, 30, 2)
	end
	studs(part(parent, { Name = "VigaPuerta", Size = Vector3.new(P.Ancho - 2, 8, 6), CFrame = CFrame.new(CX, h + 2, z), Color = colB }), true)
	local board = part(parent, { Name = "CartelZona", Size = Vector3.new(P.Ancho * 0.55, 7, 0.6), CFrame = CFrame.new(CX, h + 2, z + 3.4),
		Transparency = 1, CanCollide = false })
	surfaceText(board, Enum.NormalId.Back, Formulas.Upper(biome.nombre or biome.id), Color3.new(1, 1, 1), 20)
	local back = part(parent, { Name = "CartelZona", Size = Vector3.new(P.Ancho * 0.55, 7, 0.6), CFrame = CFrame.new(CX, h + 2, z - 3.4),
		Transparency = 1, CanCollide = false })
	surfaceText(back, Enum.NormalId.Front, Formulas.Upper(biome.nombre or biome.id), Color3.new(1, 1, 1), 20)
	-- Línea de neón en el suelo y nombre pintado
	part(parent, { Name = "LineaZona", Size = Vector3.new(P.Ancho, 0.25, 1.4), CFrame = CFrame.new(CX, 0.1, z), Color = biome.color,
		Material = Enum.Material.Neon, CanCollide = false })
	floorText(parent, z - 12, Formulas.Upper(biome.nombre or biome.id) .. "  ·  ZONA " .. i, Color3.new(1, 1, 1))
	floorText(parent, z - 22, "desde " .. corto(biome.unlock) .. " m", biome.color:Lerp(Color3.new(1, 1, 1), 0.3), P.Ancho * 0.35)
end

-- =====================================================================
-- DECORADOS
-- =====================================================================
local function blockTree(f, p, trunkC, leafC, h, rng)
	cube(f, "Tronco", Vector3.new(3, h, 3), p, trunkC)
	local sizes = { 13, 10, 6 }
	local y = h - 2
	for k, s in ipairs(sizes) do
		cube(f, "Hojas", Vector3.new(s, 5, s), p + Vector3.new(rng:NextNumber(-0.5, 0.5), y, rng:NextNumber(-0.5, 0.5)),
			leafC:Lerp(Color3.new(1, 1, 1), (k - 1) * 0.06))
		y += 4.5
	end
end

local ZONAS = {}

-- 🌿 PRADO -------------------------------------------------------------
ZONAS.Prado = {
	suelo = { rgb(118, 210, 74), rgb(100, 192, 60) },
	puerta = { rgb(90, 175, 60), rgb(150, 110, 70) },
	decorar = function(f, rng, zs, ze)
		local flowers = { rgb(255, 110, 150), rgb(255, 230, 80), rgb(170, 130, 255), rgb(255, 255, 255), rgb(255, 150, 60) }
		for k = 1, 110 do
			local x = CX + rng:NextNumber(-HALF + 2, HALF - 2)
			local p = Vector3.new(x, 0, rng:NextNumber(ze + 2, zs - 2))
			if math.abs(x - CX) > 4 then
				part(f, { Name = "Tallo", Size = Vector3.new(0.3, 1.2, 0.3), CFrame = CFrame.new(p + Vector3.new(0, 0.6, 0)),
					Color = rgb(60, 140, 50), CanCollide = false })
				cube(f, "Flor", Vector3.new(1, 1, 1), p + Vector3.new(0, 1.2, 0), flowers[k % #flowers + 1])
			end
		end
		for _ = 1, 22 do -- arbustos de bloques (como en la foto)
			local p = sidePoint(rng, zs, ze)
			local g = rgb(70, 150, 50):Lerp(rgb(110, 185, 70), rng:NextNumber())
			cube(f, "Arbusto", Vector3.new(rng:NextNumber(5, 8), 3, rng:NextNumber(5, 8)), p, g)
			cube(f, "Arbusto", Vector3.new(rng:NextNumber(3, 5), 2.5, rng:NextNumber(3, 5)), p + Vector3.new(rng:NextNumber(-2, 2), 3, 0), g)
		end
		for _ = 1, 10 do
			blockTree(f, sidePoint(rng, zs, ze, 8), rgb(130, 85, 45), rgb(80, 175, 60), rng:NextNumber(8, 13), rng)
		end
		for _ = 1, 8 do
			local p = sidePoint(rng, zs, ze)
			cube(f, "Roca", Vector3.new(rng:NextNumber(3, 6), rng:NextNumber(2, 4), rng:NextNumber(3, 6)), p, rgb(140, 140, 150),
				CFrame.Angles(0, rng:NextNumber(0, 1.5), 0))
		end
		-- Estanques con nenúfares
		for _, sx in ipairs({ -1, 1 }) do
			local p = Vector3.new(CX + sx * (HALF - 14), 0.15, (zs + ze) / 2 + sx * 40)
			part(f, { Name = "Estanque", Size = Vector3.new(16, 0.3, 22), CFrame = CFrame.new(p), Color = rgb(70, 170, 230),
				Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false })
			for _ = 1, 4 do
				cube(f, "Nenufar", Vector3.new(2, 0.3, 2), p + Vector3.new(rng:NextNumber(-6, 6), 0.1, rng:NextNumber(-9, 9)), rgb(80, 190, 70))
			end
		end
		local air = part(f, { Name = "Mariposas", Size = Vector3.new(P.Ancho, 1, zs - ze), CFrame = CFrame.new(CX, 4, (zs + ze) / 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		emitter(air, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 8, Lifetime = NumberRange.new(4, 7),
			Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(60, 60), Size = NumberSequence.new(0.5),
			Color = ColorSequence.new(rgb(255, 240, 150), rgb(255, 160, 220)), LightEmission = 0.6 })
	end,
}

-- 🌴 SELVA -------------------------------------------------------------
ZONAS.Selva = {
	suelo = { rgb(60, 150, 60), rgb(48, 128, 50) },
	puerta = { rgb(110, 120, 100), rgb(70, 130, 60) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 12 do -- árboles gigantes de la selva
			local p = sidePoint(rng, zs, ze, 9)
			local h = rng:NextNumber(24, 36)
			cube(f, "TroncoSelva", Vector3.new(4, h, 4), p, rgb(105, 70, 40))
			for k = 0, 2 do
				local s = 16 - k * 3
				cube(f, "CopaSelva", Vector3.new(s, 3, s), p + Vector3.new(rng:NextNumber(-2, 2), h - 6 + k * 2.9, rng:NextNumber(-2, 2)), -- apartado 21: con 3,5 los pisos de 3 de alto flotaban
					rgb(35, 120, 45):Lerp(rgb(60, 160, 55), k * 0.3))
			end
			for _ = 1, 3 do
				local len = rng:NextNumber(8, 16)
				part(f, { Name = "Liana", Size = Vector3.new(0.4, len, 0.4), CanCollide = false, Color = rgb(60, 130, 40),
					Material = Enum.Material.Grass,
					CFrame = CFrame.new(p + Vector3.new(rng:NextNumber(-6, 6), h - 6 - len / 2, rng:NextNumber(-6, 6))) })
			end
		end
		for _ = 1, 30 do -- hojas grandes
			local p = sidePoint(rng, zs, ze)
			for k = 0, 2 do
				part(f, { Name = "Hoja", Size = Vector3.new(0.4, 5, 2.4), CanCollide = false, Color = rgb(60, 170, 60),
					Material = Enum.Material.Grass,
					CFrame = CFrame.new(p + Vector3.new(0, 2, 0)) * CFrame.Angles(0, math.rad(k * 120 + rng:NextNumber(0, 40)), math.rad(40)) })
			end
		end
		for _ = 1, 10 do -- setas
			local p = sidePoint(rng, zs, ze)
			cube(f, "PieSeta", Vector3.new(1, 2, 1), p, rgb(240, 230, 210))
			cube(f, "Seta", Vector3.new(3, 1.2, 3), p + Vector3.new(0, 2, 0), rgb(220, 60, 50))
		end
		-- Ruinas: pirámide escalonada con musgo a un lado y columnas rotas
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local base = Vector3.new(CX + side * (HALF - 14), 0, (zs + ze) / 2)
		for k = 0, 3 do
			local s = 22 - k * 5
			cube(f, "Ruina", Vector3.new(s, 4, s), base + Vector3.new(0, k * 4, 0), rgb(130, 140, 120):Lerp(rgb(80, 120, 70), k * 0.2))
		end
		for _ = 1, 4 do
			local p = sidePoint(rng, zs, ze)
			cube(f, "Columna", Vector3.new(3, rng:NextNumber(5, 12), 3), p, rgb(150, 150, 135), CFrame.Angles(0, 0, rng:NextNumber(-0.15, 0.15)))
		end
		-- Río que cruza el pasillo con un puente de madera
		local rz = zs - (zs - ze) * 0.72
		part(f, { Name = "Rio", Size = Vector3.new(P.Ancho, 0.3, 14), CFrame = CFrame.new(CX, 0.15, rz), Color = rgb(60, 160, 210),
			Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false })
		for k = -6, 6, 2 do
			cube(f, "Puente", Vector3.new(12, 0.8, 1.6), Vector3.new(CX, 0.3, rz + k), rgb(150, 105, 60))
		end
		local mist = part(f, { Name = "Bruma", Size = Vector3.new(P.Ancho, 1, zs - ze), CFrame = CFrame.new(CX, 3, (zs + ze) / 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		emitter(mist, { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 6, Lifetime = NumberRange.new(7, 10),
			Speed = NumberRange.new(0.5, 1), Size = NumberSequence.new(10, 16), Color = ColorSequence.new(rgb(200, 255, 200)),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.82),
				NumberSequenceKeypoint.new(1, 1) }) })
		emitter(mist, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 6, Lifetime = NumberRange.new(3, 5),
			Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(80, 80), Size = NumberSequence.new(0.4),
			Color = ColorSequence.new(rgb(200, 255, 120)), LightEmission = 1 }) -- luciérnagas
	end,
}

-- 🏜️ DESIERTO ----------------------------------------------------------
ZONAS.Desierto = {
	suelo = { rgb(240, 212, 140), rgb(226, 194, 120) },
	puerta = { rgb(210, 160, 90), rgb(180, 120, 70) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 16 do -- cactus de bloques
			local p = sidePoint(rng, zs, ze)
			local h = rng:NextNumber(7, 12)
			local g = rgb(70, 160, 70)
			cube(f, "Cactus", Vector3.new(3, h, 3), p, g)
			for _, sx in ipairs({ -1, 1 }) do
				if rng:NextNumber() < 0.7 then
					local y = rng:NextNumber(h * 0.3, h * 0.55)
					cube(f, "BrazoCactus", Vector3.new(2.5, 2, 2), p + Vector3.new(sx * 2.6, y, 0), g)
					cube(f, "BrazoCactus", Vector3.new(2, 4, 2), p + Vector3.new(sx * 3.4, y + 2, 0), g)
				end
			end
		end
		-- Pirámide escalonada grande
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local base = Vector3.new(CX + side * (HALF - 17), 0, (zs + ze) / 2 + 30)
		for k = 0, 5 do
			local s = 30 - k * 5
			cube(f, "Piramide", Vector3.new(s, 3.5, s), base + Vector3.new(0, k * 3.5, 0), rgb(225, 185, 110):Lerp(rgb(200, 150, 80), (k % 2) * 0.5))
		end
		cube(f, "PuntaPiramide", Vector3.new(3, 3, 3), base + Vector3.new(0, 21, 0), rgb(255, 210, 60))
		for _ = 1, 6 do -- palmeras
			local p = sidePoint(rng, zs, ze, 8)
			local h = rng:NextNumber(12, 18)
			for k = 0, 5 do
				cube(f, "TroncoPalmera", Vector3.new(2, h / 6, 2), p + Vector3.new(k * 0.35, k * h / 6, 0), rgb(150, 110, 65):Lerp(rgb(120, 85, 50), k % 2))
			end
			local top = p + Vector3.new(2.1, h, 0)
			for a = 0, 4 do
				part(f, { Name = "HojaPalmera", Size = Vector3.new(1, 0.6, 9), CanCollide = false, Color = rgb(70, 170, 70),
					Material = Enum.Material.Grass,
					CFrame = CFrame.new(top) * CFrame.Angles(0, math.rad(a * 72), 0) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -4) })
			end
		end
		for _ = 1, 12 do
			local p = sidePoint(rng, zs, ze)
			cube(f, "RocaArenisca", Vector3.new(rng:NextNumber(3, 7), rng:NextNumber(2, 5), rng:NextNumber(3, 7)), p,
				rgb(205, 150, 90):Lerp(rgb(180, 120, 70), rng:NextNumber()), CFrame.Angles(0, rng:NextNumber(0, 1.5), 0))
		end
		for _ = 1, 4 do -- calaveras
			local p = sidePoint(rng, zs, ze)
			cube(f, "Calavera", Vector3.new(2, 1.8, 2), p, rgb(245, 240, 225))
			cube(f, "OjoCalavera", Vector3.new(0.5, 0.5, 0.2), p + Vector3.new(-0.45, 0.9, -1), rgb(30, 30, 30))
			cube(f, "OjoCalavera", Vector3.new(0.5, 0.5, 0.2), p + Vector3.new(0.45, 0.9, -1), rgb(30, 30, 30))
		end
		local dust = part(f, { Name = "Calima", Size = Vector3.new(P.Ancho, 1, zs - ze), CFrame = CFrame.new(CX, 3, (zs + ze) / 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		emitter(dust, { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 5, Lifetime = NumberRange.new(4, 6),
			Speed = NumberRange.new(6, 10), EmissionDirection = Enum.NormalId.Right, Size = NumberSequence.new(4, 8),
			Color = ColorSequence.new(rgb(255, 220, 160)), Transparency = NumberSequence.new(0.75, 1) })
	end,
}

-- ❄️ TUNDRA ------------------------------------------------------------
ZONAS.Tundra = {
	suelo = { rgb(245, 250, 255), rgb(220, 235, 250) },
	puerta = { rgb(170, 215, 245), rgb(240, 248, 255) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 14 do -- pinos nevados de bloques
			local p = sidePoint(rng, zs, ze, 8)
			cube(f, "TroncoPino", Vector3.new(2.5, 4, 2.5), p, rgb(100, 70, 50))
			local y = 4
			for k = 0, 3 do
				local s = 11 - k * 2.6
				cube(f, "HojasPino", Vector3.new(s, 3.5, s), p + Vector3.new(0, y, 0), rgb(40, 105, 75))
				cube(f, "NievePino", Vector3.new(s - 1, 0.8, s - 1), p + Vector3.new(0, y + 3.5, 0), rgb(250, 252, 255))
				y += 4.2
			end
		end
		for _ = 1, 16 do -- pinchos de hielo
			local p = sidePoint(rng, zs, ze)
			part(f, { Name = "PinchoHielo", Size = Vector3.new(rng:NextNumber(1.5, 3), rng:NextNumber(5, 11), rng:NextNumber(1.5, 3)),
				CFrame = CFrame.new(p + Vector3.new(0, 2.5, 0)) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6), rng:NextNumber(-0.35, 0.35)),
				Color = rgb(150, 215, 255), Material = Enum.Material.Ice, Transparency = 0.1 })
		end
		-- Iglú
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local ig = Vector3.new(CX + side * (HALF - 15), 0, (zs + ze) / 2)
		part(f, { Name = "Iglu", Shape = Enum.PartType.Ball, Size = Vector3.one * 18, CFrame = CFrame.new(ig), Color = rgb(240, 248, 255),
			Material = Enum.Material.Snow })
		cube(f, "PuertaIglu", Vector3.new(5, 5, 6), ig + Vector3.new(-side * 8, 0, 0), rgb(230, 240, 250))
		for _ = 1, 3 do -- muñecos de nieve
			local p = sidePoint(rng, zs, ze)
			ball(f, "Nieve", 4, p + Vector3.new(0, 2, 0), rgb(250, 252, 255), Enum.Material.Snow)
			ball(f, "Nieve", 3, p + Vector3.new(0, 5, 0), rgb(250, 252, 255), Enum.Material.Snow)
			ball(f, "Nieve", 2.2, p + Vector3.new(0, 7.3, 0), rgb(250, 252, 255), Enum.Material.Snow)
			cube(f, "Nariz", Vector3.new(0.4, 0.4, 1.2), p + Vector3.new(0, 7.1, -1.3), rgb(255, 140, 40))
		end
		for _, sx in ipairs({ -1, 1 }) do -- lagos helados
			part(f, { Name = "LagoHelado", Size = Vector3.new(18, 0.25, 26), CFrame = CFrame.new(CX + sx * (HALF - 13), 0.13, zs - 70 - sx * 45),
				Color = rgb(170, 220, 245), Material = Enum.Material.Ice, CanCollide = false })
		end
		local snow = part(f, { Name = "Nevada", Size = Vector3.new(P.Ancho + 8, 1, zs - ze), CFrame = CFrame.new(CX, P.AltoMuro, (zs + ze) / 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		emitter(snow, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 120, Lifetime = NumberRange.new(10, 13),
			Speed = NumberRange.new(5, 7), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(20, 20),
			Size = NumberSequence.new(0.45), Color = ColorSequence.new(Color3.new(1, 1, 1)), LightInfluence = 0 })
	end,
}

-- 🌋 VOLCÁN (inspirado, sin volcán) -------------------------------------
ZONAS.Volcan = {
	suelo = { rgb(62, 52, 52), rgb(46, 38, 40) },
	puerta = { rgb(40, 32, 36), rgb(150, 50, 30) },
	decorar = function(f, rng, zs, ze)
		local lava = rgb(255, 110, 30)
		for _, sx in ipairs({ -1, 1 }) do -- ríos de lava a los lados
			local river = part(f, { Name = "RioLava", Size = Vector3.new(6, 0.35, zs - ze - 4), CanCollide = false,
				CFrame = CFrame.new(CX + sx * (HALF - 5), 0.15, (zs + ze) / 2), Color = lava, Material = Enum.Material.Neon })
			light(river, lava, 24, 2)
			emitter(river, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 30, Lifetime = NumberRange.new(1.5, 3),
				Speed = NumberRange.new(3, 7), EmissionDirection = Enum.NormalId.Top, Size = NumberSequence.new(0.4, 0),
				Color = ColorSequence.new(rgb(255, 200, 80), rgb(255, 80, 20)), LightEmission = 1 })
		end
		for _ = 1, 26 do -- grietas de lava
			local p = Vector3.new(CX + rng:NextNumber(-HALF + 10, HALF - 10), 0.07, rng:NextNumber(ze + 3, zs - 3))
			part(f, { Name = "Grieta", Size = Vector3.new(rng:NextNumber(0.4, 0.8), 0.14, rng:NextNumber(4, 10)), CanCollide = false,
				CFrame = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color = lava, Material = Enum.Material.Neon })
		end
		for _ = 1, 16 do -- pinchos de obsidiana con vetas
			local p = sidePoint(rng, zs, ze, 9)
			local h = rng:NextNumber(6, 16)
			local spike = cube(f, "Obsidiana", Vector3.new(rng:NextNumber(3, 5), h, rng:NextNumber(3, 5)), p, rgb(35, 28, 38),
				CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(0, 1.5), rng:NextNumber(-0.15, 0.15)))
			part(f, { Name = "Veta", Size = Vector3.new(0.3, h * 0.8, 0.3), CanCollide = false, Color = lava, Material = Enum.Material.Neon,
				CFrame = spike.CFrame * CFrame.new(spike.Size.X / 2, 0, 0) })
		end
		for _ = 1, 7 do -- pilares de fuego
			local p = sidePoint(rng, zs, ze, 9)
			cube(f, "BasePilar", Vector3.new(5, 6, 5), p, rgb(55, 45, 45))
			local fire = part(f, { Name = "Brasero", Size = Vector3.new(4, 1, 4), CFrame = CFrame.new(p + Vector3.new(0, 6.5, 0)),
				Color = lava, Material = Enum.Material.Neon })
			local fx = Instance.new("Fire")
			fx.Size = 9
			fx.Heat = 18
			fx.Color = rgb(255, 120, 30)
			fx.SecondaryColor = rgb(255, 220, 80)
			fx.Parent = fire
			light(fire, lava, 28, 2.5)
		end
		for _ = 1, 10 do
			local p = sidePoint(rng, zs, ze)
			local r = cube(f, "RocaVolcanica", Vector3.new(rng:NextNumber(4, 8), rng:NextNumber(3, 6), rng:NextNumber(4, 8)), p,
				rgb(70, 55, 50), CFrame.Angles(0, rng:NextNumber(0, 1.5), 0))
			if rng:NextNumber() < 0.5 then
				emitter(r, { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 3, Lifetime = NumberRange.new(4, 6),
					Speed = NumberRange.new(3, 5), EmissionDirection = Enum.NormalId.Top, Size = NumberSequence.new(3, 9),
					Color = ColorSequence.new(rgb(60, 55, 55)), Transparency = NumberSequence.new(0.4, 1) })
			end
		end
		local embers = part(f, { Name = "Chispas", Size = Vector3.new(P.Ancho, 1, zs - ze), CFrame = CFrame.new(CX, 1, (zs + ze) / 2),
			Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		emitter(embers, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 50, Lifetime = NumberRange.new(4, 8),
			Speed = NumberRange.new(3, 7), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(25, 25),
			Size = NumberSequence.new(0.35, 0), Color = ColorSequence.new(rgb(255, 170, 60)), LightEmission = 1, LightInfluence = 0 })
	end,
}

-- =====================================================================
-- ZONAS NUEVAS (diciembre 2026): 🏴‍☠️ Piratas · 🧟 Zombis · 👻 Fantasmas · 🍭 Dulces · 🌊 Abismo · 💎 Cristal · 🤖 Robots · 🌌 Galaxia
-- =====================================================================
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local function airFx(f, zs, ze, y, props)
	local air = part(f, { Name = "Ambiente", Size = Vector3.new(P.Ancho, 1, zs - ze), CFrame = CFrame.new(CX, y or 4, (zs + ze) / 2),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	emitter(air, props)
	return air
end

-- 🏴‍☠️ ISLA PIRATA --------------------------------------------------------
ZONAS.Piratas = {
	suelo = { rgb(245, 222, 160), rgb(232, 205, 140) },
	puerta = { rgb(120, 80, 45), rgb(40, 40, 50) },
	decorar = function(f, rng, zs, ze)
		-- Agua a los lados con olas
		for _, sx in ipairs({ -1, 1 }) do
			local w = part(f, { Name = "Mar", Size = Vector3.new(14, 0.3, zs - ze - 4), CFrame = CFrame.new(CX + sx * (HALF - 7), 0.15, (zs + ze) / 2),
				Color = rgb(40, 150, 220), Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false })
			emitter(w, { Texture = SPARK, Rate = 12, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(0.5, 1),
				Size = NumberSequence.new(0.6, 0), Color = ColorSequence.new(Color3.new(1, 1, 1)), EmissionDirection = Enum.NormalId.Top })
		end
		-- Barco pirata varado
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local b = Vector3.new(CX + side * (HALF - 18), 0, (zs + ze) / 2)
		cube(f, "Casco", Vector3.new(14, 6, 30), b, rgb(120, 75, 40))
		cube(f, "Cubierta", Vector3.new(12, 1, 28), b + Vector3.new(0, 6, 0), rgb(160, 110, 60))
		cube(f, "Popa", Vector3.new(12, 5, 7), b + Vector3.new(0, 7, 10.5), rgb(110, 70, 35))
		cube(f, "Mastil", Vector3.new(1.6, 26, 1.6), b + Vector3.new(0, 7, -3), rgb(90, 60, 30))
		part(f, { Name = "Vela", Size = Vector3.new(14, 11, 0.4), CFrame = CFrame.new(b + Vector3.new(0, 22, -3)), Color = rgb(245, 240, 225),
			Material = Enum.Material.Fabric, CanCollide = false })
		local flag = part(f, { Name = "Bandera", Size = Vector3.new(6, 4, 0.2), CFrame = CFrame.new(b + Vector3.new(3, 32, -3)), Color = rgb(25, 25, 30),
			CanCollide = false })
		surfaceText(flag, Enum.NormalId.Front, "☠", Color3.new(1, 1, 1), 20)
		surfaceText(flag, Enum.NormalId.Back, "☠", Color3.new(1, 1, 1), 20)
		-- Palmeras, cofres y barriles
		for _ = 1, 8 do
			local p = sidePoint(rng, zs, ze, 8)
			local h = rng:NextNumber(12, 17)
			for k = 0, 5 do
				cube(f, "TroncoPalmera", Vector3.new(2, h / 6, 2), p + Vector3.new(k * 0.35, k * h / 6, 0), rgb(150, 110, 65))
			end
			for a = 0, 4 do
				part(f, { Name = "HojaPalmera", Size = Vector3.new(1, 0.6, 9), CanCollide = false, Color = rgb(60, 170, 70), Material = Enum.Material.Grass,
					CFrame = CFrame.new(p + Vector3.new(2.1, h, 0)) * CFrame.Angles(0, math.rad(a * 72), 0) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -4) })
			end
		end
		for _ = 1, 6 do
			local p = sidePoint(rng, zs, ze)
			cube(f, "Cofre", Vector3.new(4, 2.6, 3), p, rgb(130, 80, 40))
			cube(f, "TapaCofre", Vector3.new(4.2, 1, 3.2), p + Vector3.new(0, 2.6, 0), rgb(110, 65, 30))
			local gold = cube(f, "Oro", Vector3.new(3.4, 0.8, 2.4), p + Vector3.new(0, 3.6, 0), rgb(255, 200, 50))
			gold.Material = Enum.Material.Neon
		end
		for _ = 1, 10 do
			local p = sidePoint(rng, zs, ze)
			part(f, { Name = "Barril", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.4, 3, 3), Color = rgb(140, 90, 50), Material = Enum.Material.Wood,
				CFrame = CFrame.new(p + Vector3.new(0, 1.7, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
		end
		airFx(f, zs, ze, 6, { Texture = SPARK, Rate = 6, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(1, 2),
			Size = NumberSequence.new(0.4), Color = ColorSequence.new(rgb(255, 230, 120)), LightEmission = 0.8, SpreadAngle = Vector2.new(60, 60) })
	end,
}

-- 🧟 CEMENTERIO ZOMBI --------------------------------------------------
ZONAS.Zombis = {
	suelo = { rgb(84, 96, 64), rgb(70, 82, 54) },
	puerta = { rgb(60, 60, 70), rgb(120, 200, 80) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 22 do -- lápidas
			local p = sidePoint(rng, zs, ze)
			local stone = cube(f, "Lapida", Vector3.new(3, rng:NextNumber(3.5, 5), 1), p, rgb(130, 130, 140),
				CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.12, 0.12)))
			surfaceText(stone, Enum.NormalId.Front, "RIP", rgb(60, 60, 70), 10)
			cube(f, "Tumba", Vector3.new(3.4, 0.6, 6), p + Vector3.new(0, 0, -3.6), rgb(90, 75, 55))
			if rng:NextNumber() < 0.3 then -- mano zombi saliendo
				cube(f, "Mano", Vector3.new(0.8, 2, 0.8), p + Vector3.new(0.5, 0.4, -3.6), rgb(140, 180, 110))
			end
		end
		for _ = 1, 8 do -- árboles secos
			local p = sidePoint(rng, zs, ze, 8)
			local h = rng:NextNumber(12, 18)
			cube(f, "TroncoSeco", Vector3.new(2, h, 2), p, rgb(60, 45, 40))
			for k = 1, 3 do
				part(f, { Name = "Rama", Size = Vector3.new(0.8, 6, 0.8), Color = rgb(60, 45, 40), CanCollide = false,
					CFrame = CFrame.new(p + Vector3.new(0, h - k * 3, 0)) * CFrame.Angles(0, k * 2.1, math.rad(50)) * CFrame.new(0, 3, 0) })
			end
		end
		-- Mausoleo con luz verde
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local m = Vector3.new(CX + side * (HALF - 14), 0, (zs + ze) / 2)
		cube(f, "Mausoleo", Vector3.new(16, 12, 14), m, rgb(110, 110, 120))
		cube(f, "TejadoMausoleo", Vector3.new(18, 3, 16), m + Vector3.new(0, 12, 0), rgb(80, 80, 90))
		local door = part(f, { Name = "PuertaMausoleo", Size = Vector3.new(5, 8, 0.4), CFrame = CFrame.new(m + Vector3.new(-side * 8.1, 4, 0)) * CFrame.Angles(0, math.rad(90), 0),
			Color = rgb(120, 255, 80), Material = Enum.Material.Neon })
		light(door, rgb(120, 255, 80), 30, 2)
		airFx(f, zs, ze, 2, { Texture = SMOKE, Rate = 8, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(0.5, 1.2),
			Size = NumberSequence.new(8, 14), Color = ColorSequence.new(rgb(150, 220, 120)),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) }) })
	end,
}

-- 👻 MANSIÓN FANTASMA -------------------------------------------------
ZONAS.Fantasmas = {
	suelo = { rgb(70, 50, 95), rgb(58, 40, 80) },
	puerta = { rgb(40, 30, 55), rgb(170, 120, 255) },
	decorar = function(f, rng, zs, ze)
		-- Mansión al fondo de un lado
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local m = Vector3.new(CX + side * (HALF - 17), 0, (zs + ze) / 2 + 20)
		cube(f, "Mansion", Vector3.new(22, 20, 26), m, rgb(70, 60, 80))
		cube(f, "Torre", Vector3.new(8, 32, 8), m + Vector3.new(0, 0, -14), rgb(60, 50, 70))
		cube(f, "TejadoTorre", Vector3.new(10, 4, 10), m + Vector3.new(0, 32, -14), rgb(40, 30, 50))
		for k = 0, 5 do
			local win = part(f, { Name = "Ventana", Size = Vector3.new(0.4, 3, 2.4), Color = rgb(255, 220, 120), Material = Enum.Material.Neon,
				CFrame = CFrame.new(m + Vector3.new(-side * 11.1, 6 + (k % 2) * 7, -8 + math.floor(k / 2) * 8)) })
			if k % 2 == 0 then
				light(win, rgb(255, 200, 120), 14, 1)
			end
		end
		for _ = 1, 14 do -- calabazas con cara
			local p = sidePoint(rng, zs, ze)
			local pk = ball(f, "Calabaza", rng:NextNumber(2.5, 4), p + Vector3.new(0, 1.5, 0), rgb(255, 140, 30))
			pk.CanCollide = true
			local face = part(f, { Name = "CaraCalabaza", Size = Vector3.new(1.4, 0.8, 0.2), Color = rgb(255, 230, 90), Material = Enum.Material.Neon,
				CFrame = CFrame.lookAt(p + Vector3.new(0, 1.5, 0), Vector3.new(CX, 1.5, p.Z)) * CFrame.new(0, 0, -pk.Size.X / 2) })
			face.CanCollide = false
		end
		for _ = 1, 10 do -- velas flotantes
			local p = sidePoint(rng, zs, ze)
			local c = part(f, { Name = "Vela", Size = Vector3.new(0.8, 2, 0.8), CFrame = CFrame.new(p + Vector3.new(0, rng:NextNumber(8, 16), 0)),
				Color = rgb(245, 240, 225), CanCollide = false })
			local fl = part(f, { Name = "Llama", Size = Vector3.new(0.5, 0.8, 0.5), CFrame = c.CFrame * CFrame.new(0, 1.4, 0), Color = rgb(150, 220, 255),
				Material = Enum.Material.Neon, CanCollide = false })
			light(fl, rgb(150, 200, 255), 10, 1)
		end
		for _ = 1, 8 do -- vallas de hierro
			local p = sidePoint(rng, zs, ze)
			for k = -2, 2 do
				cube(f, "Reja", Vector3.new(0.4, 4, 0.4), p + Vector3.new(k * 1.2, 0, 0), rgb(30, 30, 35))
			end
		end
		airFx(f, zs, ze, 5, { Texture = SMOKE, Rate = 4, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(1, 2),
			Size = NumberSequence.new(4, 7), Color = ColorSequence.new(rgb(220, 230, 255)), SpreadAngle = Vector2.new(70, 70),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) }) })
	end,
}

-- 🍭 REINO DE DULCES --------------------------------------------------
ZONAS.Dulces = {
	suelo = { rgb(255, 200, 225), rgb(255, 235, 245) },
	puerta = { rgb(255, 110, 170), rgb(255, 255, 255) },
	decorar = function(f, rng, zs, ze)
		local cols = { rgb(255, 80, 120), rgb(255, 210, 60), rgb(90, 190, 255), rgb(140, 240, 140), rgb(200, 140, 255) }
		for k = 1, 14 do -- piruletas gigantes
			local p = sidePoint(rng, zs, ze, 6)
			local h = rng:NextNumber(8, 14)
			cube(f, "PaloPiruleta", Vector3.new(0.8, h, 0.8), p, rgb(255, 255, 255))
			local disc = part(f, { Name = "Piruleta", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 7, 7), Color = cols[k % #cols + 1],
				CFrame = CFrame.lookAt(p + Vector3.new(0, h + 3, 0), Vector3.new(CX, h + 3, p.Z)) * CFrame.Angles(0, math.rad(90), 0) })
			disc.Material = Enum.Material.SmoothPlastic
		end
		for _ = 1, 12 do -- bastones de caramelo
			local p = sidePoint(rng, zs, ze)
			for i = 0, 4 do
				cube(f, "Baston", Vector3.new(1.4, 1.6, 1.4), p + Vector3.new(0, i * 1.6, 0), (i % 2 == 0) and rgb(230, 40, 60) or rgb(255, 255, 255))
			end
			cube(f, "Baston", Vector3.new(2.6, 1.4, 1.4), p + Vector3.new(0.6, 8, 0), rgb(230, 40, 60))
		end
		for _ = 1, 16 do -- caramelos y gominolas por el suelo
			local p = sidePoint(rng, zs, ze)
			local g = cube(f, "Gominola", Vector3.new(2, 1.6, 2), p, cols[rng:NextInteger(1, #cols)])
			g.Material = Enum.Material.Glass
			g.Transparency = 0.15
		end
		-- Río de chocolate con puente de galleta
		local rz = zs - (zs - ze) * 0.6
		part(f, { Name = "RioChocolate", Size = Vector3.new(P.Ancho, 0.3, 14), CFrame = CFrame.new(CX, 0.15, rz), Color = rgb(110, 60, 30), CanCollide = false })
		for k = -6, 6, 2 do
			cube(f, "Galleta", Vector3.new(12, 0.8, 1.6), Vector3.new(CX, 0.3, rz + k), rgb(220, 170, 100))
		end
		airFx(f, zs, ze, 8, { Texture = SPARK, Rate = 10, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(1, 2),
			Size = NumberSequence.new(0.5), Color = ColorSequence.new(rgb(255, 150, 210), rgb(150, 220, 255)), LightEmission = 0.7,
			SpreadAngle = Vector2.new(80, 80) })
	end,
}

-- 🌊 ABISMO MARINO -----------------------------------------------------
ZONAS.Abismo = {
	suelo = { rgb(30, 60, 110), rgb(24, 50, 96) },
	puerta = { rgb(20, 40, 80), rgb(90, 240, 255) },
	decorar = function(f, rng, zs, ze)
		local coral = { rgb(255, 110, 140), rgb(255, 170, 60), rgb(180, 110, 255), rgb(90, 240, 200) }
		for k = 1, 18 do -- corales
			local p = sidePoint(rng, zs, ze)
			local c = coral[k % #coral + 1]
			local h = rng:NextNumber(3, 7)
			cube(f, "Coral", Vector3.new(1.4, h, 1.4), p, c)
			cube(f, "Coral", Vector3.new(1, h * 0.6, 1), p + Vector3.new(1.4, h * 0.4, 0), c, CFrame.Angles(0, 0, math.rad(-25)))
			cube(f, "Coral", Vector3.new(1, h * 0.5, 1), p + Vector3.new(-1.3, h * 0.3, 0.6), c, CFrame.Angles(0, 0, math.rad(25)))
		end
		for _ = 1, 12 do -- algas altas
			local p = sidePoint(rng, zs, ze)
			local h = rng:NextNumber(8, 16)
			part(f, { Name = "Alga", Size = Vector3.new(0.6, h, 1.6), CFrame = CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
				Color = rgb(40, 160, 90), Material = Enum.Material.Grass, CanCollide = false })
		end
		for _ = 1, 8 do -- almejas con perla brillante
			local p = sidePoint(rng, zs, ze)
			cube(f, "Almeja", Vector3.new(4, 1, 4), p, rgb(220, 200, 230))
			local pearl = ball(f, "Perla", 1.4, p + Vector3.new(0, 1.6, 0), rgb(255, 250, 255), Enum.Material.Neon)
			light(pearl, rgb(200, 240, 255), 12, 1)
		end
		-- Barco hundido
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local b = Vector3.new(CX + side * (HALF - 16), 0, (zs + ze) / 2 - 30)
		cube(f, "BarcoHundido", Vector3.new(12, 6, 26), b, rgb(70, 60, 55), CFrame.Angles(0, 0, math.rad(side * 15)))
		cube(f, "MastilRoto", Vector3.new(1.4, 14, 1.4), b + Vector3.new(0, 5, 0), rgb(60, 50, 45), CFrame.Angles(math.rad(25), 0, 0))
		airFx(f, zs, ze, 1, { Texture = SPARK, Rate = 30, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(2, 4),
			EmissionDirection = Enum.NormalId.Top, Size = NumberSequence.new(0.5, 0.9), Color = ColorSequence.new(rgb(190, 240, 255)),
			Transparency = NumberSequence.new(0.3, 1), SpreadAngle = Vector2.new(15, 15) }) -- burbujas
		airFx(f, zs, ze, 10, { Texture = SPARK, Rate = 8, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.3, 1),
			Size = NumberSequence.new(0.3), Color = ColorSequence.new(rgb(90, 240, 255)), LightEmission = 1, SpreadAngle = Vector2.new(80, 80) })
	end,
}

-- 💎 CUEVA DE CRISTAL --------------------------------------------------
ZONAS.Cristal = {
	suelo = { rgb(70, 60, 90), rgb(56, 48, 76) },
	puerta = { rgb(50, 45, 65), rgb(120, 235, 255) },
	decorar = function(f, rng, zs, ze)
		local cols = { rgb(120, 235, 255), rgb(190, 110, 255), rgb(255, 120, 210), rgb(120, 255, 180) }
		for k = 1, 26 do -- cristales gigantes
			local p = sidePoint(rng, zs, ze, 5)
			local c = cols[k % #cols + 1]
			local h = rng:NextNumber(5, 16)
			local cr = part(f, { Name = "CristalGigante", Size = Vector3.new(rng:NextNumber(2, 4), h, rng:NextNumber(2, 4)), Color = c,
				Material = Enum.Material.Glass, Transparency = 0.15, Reflectance = 0.1,
				CFrame = CFrame.new(p + Vector3.new(0, h / 2 - 1, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 3), rng:NextNumber(-0.3, 0.3)) })
			if k % 3 == 0 then
				light(cr, c, 18, 1.2)
			end
		end
		for _ = 1, 10 do -- rocas
			local p = sidePoint(rng, zs, ze)
			cube(f, "RocaCueva", Vector3.new(rng:NextNumber(4, 8), rng:NextNumber(3, 6), rng:NextNumber(4, 8)), p, rgb(80, 75, 95),
				CFrame.Angles(0, rng:NextNumber(0, 1.5), 0))
		end
		-- Vagoneta de mina con raíles
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local x = CX + side * (HALF - 10)
		for _, dx in ipairs({ -1.4, 1.4 }) do
			part(f, { Name = "Rail", Size = Vector3.new(0.4, 0.3, zs - ze - 20), CFrame = CFrame.new(x + dx, 0.15, (zs + ze) / 2), Color = rgb(120, 120, 130),
				Material = Enum.Material.Metal })
		end
		cube(f, "Vagoneta", Vector3.new(4, 3, 5), Vector3.new(x, 0.3, (zs + ze) / 2), rgb(90, 70, 60))
		cube(f, "CargaGemas", Vector3.new(3.4, 1.2, 4.4), Vector3.new(x, 3.3, (zs + ze) / 2), rgb(190, 110, 255)).Material = Enum.Material.Neon
		airFx(f, zs, ze, 10, { Texture = SPARK, Rate = 14, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.3, 1),
			Size = NumberSequence.new(0.4, 0), Color = ColorSequence.new(rgb(150, 240, 255), rgb(230, 150, 255)), LightEmission = 1,
			SpreadAngle = Vector2.new(80, 80) })
	end,
}

-- 🤖 CIUDAD ROBOT -----------------------------------------------------
ZONAS.Robots = {
	suelo = { rgb(70, 76, 90), rgb(58, 64, 78) },
	puerta = { rgb(40, 44, 55), rgb(60, 240, 255) },
	decorar = function(f, rng, zs, ze)
		local neon = { rgb(60, 240, 255), rgb(255, 60, 140), rgb(255, 200, 60) }
		for k = 1, 10 do -- edificios con ventanas de neón
			local p = sidePoint(rng, zs, ze, 9)
			local h = rng:NextNumber(14, 30)
			cube(f, "Edificio", Vector3.new(8, h, 8), p, rgb(50, 55, 68))
			for y = 3, h - 3, 4 do
				local w = part(f, { Name = "VentanaNeon", Size = Vector3.new(8.2, 0.6, 8.2), CFrame = CFrame.new(p + Vector3.new(0, y, 0)),
					Color = neon[k % #neon + 1], Material = Enum.Material.Neon, CanCollide = false })
				w.Transparency = 0.2
			end
			cube(f, "Antena", Vector3.new(0.6, 5, 0.6), p + Vector3.new(0, h, 0), rgb(150, 150, 160))
		end
		for _ = 1, 10 do -- engranajes
			local p = sidePoint(rng, zs, ze)
			part(f, { Name = "Engranaje", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 6, 6), Color = rgb(170, 175, 185), Material = Enum.Material.Metal,
				CFrame = CFrame.new(p + Vector3.new(0, 3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0) })
		end
		-- Cintas transportadoras con cajas
		for _, sx in ipairs({ -1, 1 }) do
			local x = CX + sx * (LANE + 4)
			part(f, { Name = "CintaTransportadora", Size = Vector3.new(4, 0.6, zs - ze - 40), CFrame = CFrame.new(x, 0.3, (zs + ze) / 2),
				Color = rgb(30, 30, 35), Material = Enum.Material.Rubber })
			for k = 0, 4 do
				cube(f, "Caja", Vector3.new(2.4, 2.4, 2.4), Vector3.new(x, 0.6, ze + 30 + k * 35), rgb(200, 150, 80))
			end
		end
		airFx(f, zs, ze, 3, { Texture = SPARK, Rate = 10, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(4, 8),
			Size = NumberSequence.new(0.3, 0), Color = ColorSequence.new(rgb(255, 220, 120)), LightEmission = 1, SpreadAngle = Vector2.new(60, 60),
			Acceleration = Vector3.new(0, -20, 0) }) -- chispas de soldadura
	end,
}

-- 🌌 GALAXIA ----------------------------------------------------------
ZONAS.Galaxia = {
	suelo = { rgb(30, 20, 60), rgb(22, 14, 48) },
	puerta = { rgb(20, 12, 40), rgb(200, 120, 255) },
	decorar = function(f, rng, zs, ze)
		local cols = { rgb(255, 120, 90), rgb(120, 200, 255), rgb(255, 210, 90), rgb(200, 130, 255), rgb(120, 255, 170) }
		for k = 1, 10 do -- planetas flotando
			local p = sidePoint(rng, zs, ze, 8)
			local size = rng:NextNumber(5, 12)
			local pl = ball(f, "Planeta", size, p + Vector3.new(0, rng:NextNumber(14, 30), 0), cols[k % #cols + 1])
			if k % 2 == 0 then
				part(f, { Name = "Anillo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, size * 1.8, size * 1.8), CanCollide = false,
					CFrame = pl.CFrame * CFrame.Angles(0, 0, math.rad(70)), Color = rgb(240, 220, 180), Transparency = 0.3 })
			end
		end
		for _ = 1, 20 do -- cráteres y rocas lunares
			local p = sidePoint(rng, zs, ze)
			cube(f, "RocaLunar", Vector3.new(rng:NextNumber(2, 5), rng:NextNumber(1, 3), rng:NextNumber(2, 5)), p, rgb(150, 150, 170),
				CFrame.Angles(0, rng:NextNumber(0, 1.5), 0))
		end
		for _ = 1, 30 do -- estrellas en el suelo
			local p = Vector3.new(CX + rng:NextNumber(-HALF + 2, HALF - 2), 0.06, rng:NextNumber(ze + 2, zs - 2))
			part(f, { Name = "EstrellaSuelo", Size = Vector3.new(0.6, 0.1, 0.6), CFrame = CFrame.new(p), Color = Color3.new(1, 1, 1),
				Material = Enum.Material.Neon, CanCollide = false })
		end
		-- Cohete
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local r = Vector3.new(CX + side * (HALF - 12), 0, (zs + ze) / 2)
		cube(f, "Cohete", Vector3.new(6, 22, 6), r, rgb(240, 240, 245))
		cube(f, "PuntaCohete", Vector3.new(4, 5, 4), r + Vector3.new(0, 22, 0), rgb(230, 50, 60))
		for _, d in ipairs({ { 4, 0 }, { -4, 0 }, { 0, 4 }, { 0, -4 } }) do
			cube(f, "AletaCohete", Vector3.new(2, 6, 2), r + Vector3.new(d[1], 0, d[2]), rgb(230, 50, 60))
		end
		local fire = part(f, { Name = "FuegoCohete", Size = Vector3.new(3, 1, 3), CFrame = CFrame.new(r + Vector3.new(0, 0.5, 0)), Color = rgb(255, 160, 40),
			Material = Enum.Material.Neon, CanCollide = false })
		light(fire, rgb(255, 150, 60), 25, 2)
		airFx(f, zs, ze, 20, { Texture = SPARK, Rate = 25, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.2, 0.6),
			Size = NumberSequence.new(0.5, 0), Color = ColorSequence.new(rgb(255, 255, 255), rgb(200, 150, 255)), LightEmission = 1,
			SpreadAngle = Vector2.new(180, 180) })
	end,
}

-- =====================================================================
-- BUILD
-- =====================================================================
-- =====================================================================
-- 10 ZONAS MÁS (diciembre 2026, parte 2): 🐊 Pantano · 🏯 Samurái · 🤠 Oeste · 🦖 Dinos · 🍄 Setas
-- · ☁️ Cielo · 🧸 Juguetes · ⚡ Olimpo · 🌈 Arcoíris · 🕳️ Agujero Negro
-- =====================================================================
local function cyl(f, name, h, d, pos, color, mat)
	return part(f, { Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, d, d), Color = color,
		Material = mat or Enum.Material.SmoothPlastic, CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
end
local function neon(p)
	p.Material = Enum.Material.Neon
	return p
end

ZONAS.Pantano = {
	suelo = { rgb(86, 110, 58), rgb(72, 96, 48) },
	puerta = { rgb(70, 60, 45), rgb(150, 220, 60) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 9 do -- charcas tóxicas burbujeantes
			local p = sidePoint(rng, zs, ze, 8)
			local w = part(f, { Name = "Charca", Size = Vector3.new(rng:NextNumber(8, 13), 0.3, rng:NextNumber(10, 16)), CFrame = CFrame.new(p + Vector3.new(0, 0.15, 0)),
				Color = rgb(140, 230, 60), Material = Enum.Material.Neon, Transparency = 0.25, CanCollide = false })
			emitter(w, { Texture = SPARK, Rate = 5, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(1, 3), EmissionDirection = Enum.NormalId.Top,
				Size = NumberSequence.new(0.8, 0), Color = ColorSequence.new(rgb(190, 255, 90)), LightEmission = 0.7 })
		end
		for _ = 1, 12 do -- árboles muertos
			local p = sidePoint(rng, zs, ze, 6)
			local h = rng:NextNumber(10, 16)
			cube(f, "TroncoSeco", Vector3.new(2.4, h, 2.4), p, rgb(80, 66, 50))
			for k = 1, 3 do
				part(f, { Name = "RamaSeca", Size = Vector3.new(1, 1, rng:NextNumber(4, 7)), Color = rgb(80, 66, 50),
					CFrame = CFrame.new(p + Vector3.new(0, h - k * 2.5, 0)) * CFrame.Angles(math.rad(-35), rng:NextNumber(0, 6.28), 0) * CFrame.new(0, 0, -2.5) })
			end
		end
		for _ = 1, 30 do -- juncos
			local p = sidePoint(rng, zs, ze)
			cube(f, "Junco", Vector3.new(0.5, rng:NextNumber(3, 6), 0.5), p, rgb(110, 150, 60))
			cube(f, "Espiga", Vector3.new(0.8, 1.4, 0.8), p + Vector3.new(0, 5, 0), rgb(110, 75, 45))
		end
		airFx(f, zs, ze, 5, { Texture = SMOKE, Rate = 4, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.5, 1.5),
			Size = NumberSequence.new(6, 10), Transparency = NumberSequence.new(0.75, 1), Color = ColorSequence.new(rgb(150, 210, 90)), SpreadAngle = Vector2.new(40, 40) })
	end,
}

ZONAS.Samurai = {
	suelo = { rgb(220, 205, 180), rgb(200, 185, 160) },
	puerta = { rgb(200, 40, 45), rgb(40, 35, 40) },
	decorar = function(f, rng, zs, ze)
		local rojo, negro = rgb(205, 40, 45), rgb(40, 35, 40)
		for k = 1, 3 do -- toriis sobre el carril
			local z = zs - (zs - ze) * k / 4
			for _, sx in ipairs({ -1, 1 }) do
				cube(f, "PilarTorii", Vector3.new(2.6, 24, 2.6), Vector3.new(CX + sx * 16, 0, z), rojo)
			end
			cube(f, "VigaTorii", Vector3.new(42, 2.4, 3.4), Vector3.new(CX, 24, z), negro)
			cube(f, "VigaTorii", Vector3.new(36, 1.8, 2.6), Vector3.new(CX, 19, z), rojo)
		end
		for _ = 1, 12 do -- cerezos
			blockTree(f, sidePoint(rng, zs, ze, 8), rgb(90, 55, 45), rgb(255, 170, 205), rng:NextNumber(9, 13), rng)
		end
		for _ = 1, 10 do -- farolillos de piedra
			local p = sidePoint(rng, zs, ze)
			cube(f, "BaseFarol", Vector3.new(3, 1, 3), p, rgb(150, 150, 150))
			cube(f, "PieFarol", Vector3.new(1.4, 3, 1.4), p + Vector3.new(0, 1, 0), rgb(150, 150, 150))
			light(neon(cube(f, "LuzFarol", Vector3.new(2.2, 2, 2.2), p + Vector3.new(0, 4, 0), rgb(255, 200, 120))), rgb(255, 190, 110), 14, 1.5)
			cube(f, "TechoFarol", Vector3.new(3.6, 1, 3.6), p + Vector3.new(0, 6, 0), rgb(130, 130, 130))
		end
		airFx(f, zs, ze, 18, { Texture = SPARK, Rate = 14, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(1, 3), Acceleration = Vector3.new(0, -1, 0),
			Size = NumberSequence.new(0.5), Color = ColorSequence.new(rgb(255, 170, 210), rgb(255, 230, 240)), SpreadAngle = Vector2.new(80, 80), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90) })
	end,
}

ZONAS.Oeste = {
	suelo = { rgb(225, 165, 100), rgb(210, 150, 88) },
	puerta = { rgb(140, 90, 50), rgb(90, 55, 30) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 14 do -- cactus
			local p = sidePoint(rng, zs, ze)
			local h = rng:NextNumber(7, 12)
			local g = rgb(70, 150, 70)
			cube(f, "Cactus", Vector3.new(2.6, h, 2.6), p, g)
			local s = rng:NextNumber() < 0.5 and -1 or 1
			cube(f, "BrazoCactus", Vector3.new(2.5, 1.6, 1.6), p + Vector3.new(s * 2.4, h * 0.45, 0), g)
			cube(f, "BrazoCactus", Vector3.new(1.6, 3.4, 1.6), p + Vector3.new(s * 3, h * 0.45, 0), g)
		end
		local side = rng:NextNumber() < 0.5 and -1 or 1 -- fachada de saloon
		local b = Vector3.new(CX + side * (HALF - 9), 0, (zs + ze) / 2)
		cube(f, "Saloon", Vector3.new(8, 16, 28), b, rgb(160, 100, 55))
		cube(f, "TejadoSaloon", Vector3.new(10, 3, 30), b + Vector3.new(0, 16, 0), rgb(110, 65, 35))
		local cartel = part(f, { Name = "CartelSaloon", Size = Vector3.new(0.4, 4, 16), CFrame = CFrame.new(b + Vector3.new(-side * 4.3, 12, 0)), Color = rgb(90, 55, 30) })
		surfaceText(cartel, side < 0 and Enum.NormalId.Right or Enum.NormalId.Left, "SALOON", rgb(255, 220, 120), 20)
		for _ = 1, 8 do -- barriles y vallas
			local p = sidePoint(rng, zs, ze)
			part(f, { Name = "Barril", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.4, 3, 3), Color = rgb(140, 90, 50), Material = Enum.Material.Wood,
				CFrame = CFrame.new(p + Vector3.new(0, 1.7, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
		end
		for _ = 1, 6 do -- plantas rodadoras
			ball(f, "Rodadora", rng:NextNumber(2.5, 4), sidePoint(rng, zs, ze) + Vector3.new(0, 1.6, 0), rgb(170, 130, 80), Enum.Material.Fabric)
		end
		airFx(f, zs, ze, 3, { Texture = SMOKE, Rate = 5, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(4, 8), EmissionDirection = Enum.NormalId.Right,
			Size = NumberSequence.new(3, 6), Transparency = NumberSequence.new(0.7, 1), Color = ColorSequence.new(rgb(230, 190, 140)) })
	end,
}

ZONAS.Dinos = {
	suelo = { rgb(120, 170, 70), rgb(104, 150, 60) },
	puerta = { rgb(120, 95, 70), rgb(240, 235, 215) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 16 do -- helechos gigantes
			local p = sidePoint(rng, zs, ze, 6)
			for a = 0, 5 do
				part(f, { Name = "Helecho", Size = Vector3.new(1.4, 0.4, 9), CanCollide = false, Color = rgb(60, 150, 60), Material = Enum.Material.Grass,
					CFrame = CFrame.new(p + Vector3.new(0, 1, 0)) * CFrame.Angles(0, math.rad(a * 60), 0) * CFrame.Angles(math.rad(35), 0, 0) * CFrame.new(0, 0, -4) })
			end
		end
		local side = rng:NextNumber() < 0.5 and -1 or 1 -- esqueleto de dinosaurio
		local b = Vector3.new(CX + side * (HALF - 14), 0, (zs + ze) / 2 - 30)
		local hueso = rgb(240, 235, 215)
		cube(f, "Columna", Vector3.new(2, 2, 30), b + Vector3.new(0, 9, 0), hueso)
		for k = -3, 3 do
			for _, sx in ipairs({ -1, 1 }) do
				part(f, { Name = "Costilla", Size = Vector3.new(1, 9, 1), Color = hueso,
					CFrame = CFrame.new(b + Vector3.new(sx * 2.5, 6, k * 3.5)) * CFrame.Angles(0, 0, sx * math.rad(-18)) })
			end
		end
		cube(f, "Craneo", Vector3.new(5, 5, 7), b + Vector3.new(0, 8, 18), hueso)
		for _ = 1, 4 do -- nidos con huevos
			local p = sidePoint(rng, zs, ze)
			cube(f, "Nido", Vector3.new(6, 1.2, 6), p, rgb(130, 95, 55))
			for k = 1, 3 do
				ball(f, "HuevoDino", 2.2, p + Vector3.new(k - 2, 2.2, rng:NextNumber(-1, 1)), rgb(240, 225, 190))
			end
		end
		local v = Vector3.new(CX - side * (HALF - 16), 0, (zs + ze) / 2 + 40) -- volcán al fondo
		for k = 0, 4 do
			cube(f, "Volcan", Vector3.new(22 - k * 4, 4, 22 - k * 4), v + Vector3.new(0, k * 4, 0), rgb(110, 80, 60))
		end
		local lava = neon(cube(f, "Lava", Vector3.new(5, 0.6, 5), v + Vector3.new(0, 20, 0), rgb(255, 110, 30)))
		emitter(lava, { Texture = SMOKE, Rate = 6, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(4, 7), EmissionDirection = Enum.NormalId.Top,
			Size = NumberSequence.new(4, 9), Transparency = NumberSequence.new(0.4, 1), Color = ColorSequence.new(rgb(90, 80, 80)) })
	end,
}

ZONAS.Hongos = {
	suelo = { rgb(110, 80, 140), rgb(95, 68, 122) },
	puerta = { rgb(240, 230, 210), rgb(225, 60, 70) },
	decorar = function(f, rng, zs, ze)
		local caps = { rgb(225, 60, 70), rgb(180, 90, 230), rgb(80, 200, 220), rgb(255, 160, 60) }
		for k = 1, 16 do -- setas gigantes
			local p = sidePoint(rng, zs, ze, 8)
			local h = rng:NextNumber(5, 16)
			local d = h * 0.9 + 4
			cyl(f, "PieSeta", h, math.max(2, d / 5), p, rgb(240, 230, 210))
			local cap = ball(f, "Sombrero", d, p + Vector3.new(0, h, 0), caps[k % #caps + 1])
			cap.Size = Vector3.new(d, d * 0.55, d)
			for _ = 1, 3 do
				ball(f, "Mota", d / 6, p + Vector3.new(rng:NextNumber(-d / 3, d / 3), h + d * 0.22, rng:NextNumber(-d / 3, d / 3)), rgb(255, 255, 255))
			end
			if k % 3 == 0 then
				light(cap, caps[k % #caps + 1], 18, 1.2)
			end
		end
		for _ = 1, 25 do -- setitas brillantes en el suelo
			local p = sidePoint(rng, zs, ze)
			neon(ball(f, "Setita", 1.4, p + Vector3.new(0, 0.7, 0), rgb(120, 255, 200)))
		end
		airFx(f, zs, ze, 6, { Texture = SPARK, Rate = 16, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.5, 1.5),
			Size = NumberSequence.new(0.4), Color = ColorSequence.new(rgb(150, 255, 210), rgb(220, 150, 255)), LightEmission = 1, SpreadAngle = Vector2.new(90, 90) })
	end,
}

ZONAS.Cielo = {
	suelo = { rgb(235, 245, 255), rgb(205, 228, 255) },
	puerta = { rgb(255, 255, 255), rgb(255, 210, 80) },
	decorar = function(f, rng, zs, ze)
		for _ = 1, 22 do -- nubes
			local p = sidePoint(rng, zs, ze, 6) + Vector3.new(0, rng:NextNumber(1, 22), 0)
			for k = 1, 4 do
				ball(f, "Nube", rng:NextNumber(5, 9), p + Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-1, 1.5), rng:NextNumber(-4, 4)), rgb(255, 255, 255))
			end
		end
		for _ = 1, 4 do -- islas flotantes
			local p = sidePoint(rng, zs, ze, 10) + Vector3.new(0, rng:NextNumber(14, 26), 0)
			cube(f, "IslaTierra", Vector3.new(10, 4, 10), p, rgb(150, 110, 70))
			cube(f, "IslaHierba", Vector3.new(10.4, 1, 10.4), p + Vector3.new(0, 4, 0), rgb(120, 210, 90))
			blockTree(f, p + Vector3.new(0, 5, 0), rgb(130, 90, 50), rgb(120, 220, 110), 6, rng)
		end
		for _ = 1, 8 do -- columnas doradas
			local p = sidePoint(rng, zs, ze)
			cube(f, "ColumnaCielo", Vector3.new(3, rng:NextNumber(8, 14), 3), p, rgb(255, 225, 120))
		end
		airFx(f, zs, ze, 10, { Texture = SPARK, Rate = 10, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(1, 2), Acceleration = Vector3.new(0, -0.6, 0),
			Size = NumberSequence.new(0.6), Color = ColorSequence.new(rgb(255, 255, 255), rgb(255, 240, 170)), LightEmission = 0.8, SpreadAngle = Vector2.new(80, 80) })
	end,
}

ZONAS.Juguetes = {
	suelo = { rgb(255, 225, 120), rgb(120, 190, 255) },
	puerta = { rgb(230, 60, 60), rgb(60, 120, 230) },
	decorar = function(f, rng, zs, ze)
		local cols = { rgb(230, 60, 60), rgb(60, 120, 230), rgb(255, 200, 40), rgb(70, 190, 90), rgb(255, 130, 200) }
		local letras = { "A", "B", "C", "1", "2", "3", "★" }
		for k = 1, 18 do -- cubos de letras apilados
			local p = sidePoint(rng, zs, ze)
			local n = rng:NextInteger(1, 3)
			for j = 0, n - 1 do
				local c = cube(f, "CuboLetra", Vector3.new(5, 5, 5), p + Vector3.new(0, j * 5, 0), cols[(k + j) % #cols + 1], CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0))
				for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Back }) do
					surfaceText(c, face, letras[rng:NextInteger(1, #letras)], Color3.new(1, 1, 1), 20)
				end
			end
		end
		for k = 1, 8 do -- pelotas
			ball(f, "Pelota", rng:NextNumber(3, 6), sidePoint(rng, zs, ze) + Vector3.new(0, 2.5, 0), cols[k % #cols + 1])
		end
		for k = 1, 5 do -- torres de aros
			local p = sidePoint(rng, zs, ze)
			cyl(f, "PaloAros", 9, 1, p, rgb(240, 240, 240))
			for j = 0, 3 do
				cyl(f, "Aro", 1.4, 6 - j, p + Vector3.new(0, j * 1.5, 0), cols[(k + j) % #cols + 1])
			end
		end
		airFx(f, zs, ze, 16, { Texture = SPARK, Rate = 18, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(1, 3), Acceleration = Vector3.new(0, -2, 0),
			Size = NumberSequence.new(0.5), Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, cols[1]), ColorSequenceKeypoint.new(0.5, cols[3]), ColorSequenceKeypoint.new(1, cols[2]) }),
			SpreadAngle = Vector2.new(90, 90), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120) })
	end,
}

ZONAS.Olimpo = {
	suelo = { rgb(245, 242, 232), rgb(225, 220, 205) },
	puerta = { rgb(250, 248, 240), rgb(255, 200, 60) },
	decorar = function(f, rng, zs, ze)
		local marmol, oro = rgb(248, 245, 238), rgb(255, 205, 70)
		for k = 0, 7 do -- columnatas a los lados
			local z = zs - 10 - k * ((zs - ze - 20) / 7)
			for _, sx in ipairs({ -1, 1 }) do
				local p = Vector3.new(CX + sx * (HALF - 6), 0, z)
				cube(f, "BaseColumna", Vector3.new(5, 1.5, 5), p, marmol)
				cyl(f, "Columna", 20, 3.4, p + Vector3.new(0, 1.5, 0), marmol)
				cube(f, "Capitel", Vector3.new(5, 1.5, 5), p + Vector3.new(0, 21.5, 0), oro)
			end
		end
		for _ = 1, 6 do -- ánforas doradas
			local p = sidePoint(rng, zs, ze, 12)
			ball(f, "Anfora", 3.4, p + Vector3.new(0, 2, 0), oro, Enum.Material.Metal)
			cyl(f, "CuelloAnfora", 2, 1.4, p + Vector3.new(0, 3.4, 0), oro, Enum.Material.Metal)
		end
		for _ = 1, 3 do -- rayos de Zeus
			local p = sidePoint(rng, zs, ze, 12) + Vector3.new(0, 26, 0)
			local r = neon(part(f, { Name = "Rayo", Size = Vector3.new(1, 8, 1), Color = rgb(255, 240, 120), CanCollide = false,
				CFrame = CFrame.new(p) * CFrame.Angles(0, 0, 0.4) }))
			light(r, rgb(255, 240, 150), 20, 2)
		end
		airFx(f, zs, ze, 8, { Texture = SPARK, Rate = 10, Lifetime = NumberRange.new(3, 6), Speed = NumberRange.new(1, 2),
			Size = NumberSequence.new(0.5), Color = ColorSequence.new(oro), LightEmission = 1, SpreadAngle = Vector2.new(80, 80) })
	end,
}

ZONAS.Arcoiris = {
	suelo = { rgb(255, 200, 235), rgb(200, 220, 255) },
	puerta = { rgb(255, 120, 200), rgb(120, 220, 255) },
	decorar = function(f, rng, zs, ze)
		local iris = { rgb(255, 80, 80), rgb(255, 160, 50), rgb(255, 230, 60), rgb(90, 220, 100), rgb(70, 160, 255), rgb(170, 100, 255) }
		for k = 1, 2 do -- arcoíris de bloques que cruzan el pasillo
			local z = zs - (zs - ze) * k / 3
			for b, c in ipairs(iris) do
				local r = HALF - 4 - (b - 1) * 2.2
				for a = 0, 16 do
					local t = math.pi * a / 16
					local p = Vector3.new(CX + math.cos(t) * r, math.sin(t) * r * 0.9, z)
					if p.Y > 2 then
						neon(part(f, { Name = "Arcoiris", Size = Vector3.new(3, 3, 2.2), Color = c, CanCollide = false, CFrame = CFrame.new(p) * CFrame.Angles(0, 0, t) }))
					end
				end
			end
		end
		for _ = 1, 14 do -- nubes de algodón de azúcar
			local p = sidePoint(rng, zs, ze, 6) + Vector3.new(0, rng:NextNumber(1, 10), 0)
			for _ = 1, 3 do
				ball(f, "NubeAzucar", rng:NextNumber(4, 7), p + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)), iris[rng:NextInteger(1, #iris)]:Lerp(Color3.new(1, 1, 1), 0.55))
			end
		end
		for _ = 1, 10 do -- estrellas brillantes
			neon(ball(f, "Estrella", 1.8, sidePoint(rng, zs, ze) + Vector3.new(0, rng:NextNumber(4, 18), 0), rgb(255, 245, 160)))
		end
		airFx(f, zs, ze, 8, { Texture = SPARK, Rate = 20, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(1, 3),
			Size = NumberSequence.new(0.6), Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, iris[1]), ColorSequenceKeypoint.new(0.5, iris[4]), ColorSequenceKeypoint.new(1, iris[6]) }),
			LightEmission = 1, SpreadAngle = Vector2.new(90, 90) })
	end,
}

ZONAS.Vacio = {
	suelo = { rgb(34, 24, 52), rgb(26, 18, 42) },
	puerta = { rgb(20, 16, 30), rgb(170, 80, 255) },
	decorar = function(f, rng, zs, ze)
		local side = rng:NextNumber() < 0.5 and -1 or 1 -- el agujero negro
		local c = Vector3.new(CX + side * (HALF - 20), 30, (zs + ze) / 2)
		part(f, { Name = "AgujeroNegro", Shape = Enum.PartType.Ball, Size = Vector3.one * 18, CFrame = CFrame.new(c), Color = Color3.new(0, 0, 0), CanCollide = false })
		for k = 1, 2 do
			local ring = neon(part(f, { Name = "Disco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 30 + k * 8, 30 + k * 8), CanCollide = false,
				Color = k == 1 and rgb(255, 150, 60) or rgb(170, 80, 255), Transparency = 0.35 + k * 0.15, CFrame = CFrame.new(c) * CFrame.Angles(0.35, 0, math.rad(90)) }))
			light(ring, ring.Color, 40, 2)
		end
		for _ = 1, 16 do -- rocas flotantes
			local p = sidePoint(rng, zs, ze, 6) + Vector3.new(0, rng:NextNumber(3, 24), 0)
			local s = rng:NextNumber(2, 6)
			local r = cube(f, "RocaFlotante", Vector3.new(s, s * 0.8, s), p, rgb(60, 50, 80), CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0))
			r.CanCollide = false
		end
		for _ = 1, 24 do -- cristales de energía
			local p = sidePoint(rng, zs, ze)
			neon(cube(f, "CristalVacio", Vector3.new(1, rng:NextNumber(2, 5), 1), p, rgb(170, 80, 255), CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.3, 0.3))))
		end
		airFx(f, zs, ze, 12, { Texture = SPARK, Rate = 24, Lifetime = NumberRange.new(5, 9), Speed = NumberRange.new(0.3, 1),
			Size = NumberSequence.new(0.35), Color = ColorSequence.new(rgb(255, 255, 255), rgb(200, 150, 255)), LightEmission = 1, SpreadAngle = Vector2.new(180, 180) })
	end,
}

-- Transición entre zonas: el suelo cambia de color poco a poco (degradado) y sale un velo de partículas
local function transicion(f, z, prev, def, color)
	local N, largo = 10, 36
	for k = 1, N do
		local t = (k - 0.5) / N
		local zz = z + largo / 2 - largo * t
		part(f, { Name = "Transicion", Size = Vector3.new(P.Ancho + THICK * 2, 0.12, largo / N + 0.05), CFrame = CFrame.new(CX, 0.07, zz),
			Color = prev.suelo[1]:Lerp(def.suelo[1], t), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CanTouch = false })
	end
	local velo = part(f, { Name = "VeloTransicion", Size = Vector3.new(P.Ancho, 1, 2), CFrame = CFrame.new(CX, 1, z),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	emitter(velo, { Texture = SPARK, Rate = 40, Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(4, 9), EmissionDirection = Enum.NormalId.Top,
		Size = NumberSequence.new(1.1, 0), Color = ColorSequence.new(prev.suelo[1]:Lerp(Color3.new(1, 1, 1), 0.3), color), LightEmission = 0.8 })
end

-- =====================================================================
-- 🏟️ ESTADIO (fase B): gradas voladas sobre los muros del primer tramo, público, focos, banderas,
-- pancartas, arco de SALIDA y marcador. Todo va en la carpeta "Estadio" (no empieza por "Zona", así que
-- CarreraMontura no lo cuenta como decorado con el que chocar). Las gradas empiezan a 22 studs de altura y
-- salen 10 studs del muro: la montura (x ±40 del centro, saltos de menos de 16) pasa por debajo sin tocarlas.
-- =====================================================================
local ESTADIO_Z0, ESTADIO_Z1 = -134, -322 -- tramo con gradas (dentro de la zona 1)
local GRADA_Y = 22
local marcadorLabel, marcadorRecord
local recordServidor = 0

local SEAT_A, SEAT_B = rgb(225, 45, 55), rgb(245, 245, 250)
local STEEL = rgb(70, 75, 90)
local SKIN = { rgb(255, 220, 185), rgb(235, 190, 150), rgb(200, 150, 110), rgb(150, 100, 70), rgb(110, 75, 50) }
local SHIRTS = { rgb(230, 60, 60), rgb(60, 140, 240), rgb(255, 210, 50), rgb(80, 200, 110), rgb(170, 90, 230), rgb(255, 140, 40), rgb(250, 250, 250) }

local function checker(p, face, cols, rows)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.LightInfluence = 0
	sg.CanvasSize = Vector2.new(cols * 20, rows * 20)
	sg.Parent = p
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromScale(1 / cols, 1 / rows)
	grid.CellPadding = UDim2.fromScale(0, 0)
	grid.Parent = sg
	for r = 1, rows do
		for c = 1, cols do
			local fr = Instance.new("Frame")
			fr.BorderSizePixel = 0
			fr.BackgroundColor3 = ((r + c) % 2 == 0) and Color3.new(1, 1, 1) or rgb(20, 20, 25)
			fr.LayoutOrder = (r - 1) * cols + c
			fr.Parent = sg
		end
	end
end

local function grada(f, s, rng)
	-- s = -1 muro izquierdo, 1 muro derecho. xi = cara interior del muro
	local xi = CX + s * HALF
	local len = ESTADIO_Z0 - ESTADIO_Z1
	local zc = (ESTADIO_Z0 + ESTADIO_Z1) / 2
	local g = Instance.new("Model")
	g.Name = s < 0 and "GradaIzquierda" or "GradaDerecha"
	g.Parent = f
	-- 3 escalones: el de abajo sale 10 studs del muro, cada uno 3 menos y 5 más alto
	local tiers = {}
	for k = 0, 2 do
		local d = 10 - k * 3
		local top = GRADA_Y + 2 + k * 5
		local x = xi - s * d / 2
		part(g, { Name = "Escalon", Size = Vector3.new(d, top - GRADA_Y, len), CFrame = CFrame.new(x, (top + GRADA_Y) / 2, zc),
			Color = k % 2 == 0 and rgb(205, 205, 215) or rgb(185, 185, 200), Material = Enum.Material.Concrete, CastShadow = true })
		-- franja de asientos (rojo y blanco alternos por escalón)
		part(g, { Name = "Asientos", Size = Vector3.new(1.4, 0.8, len), CFrame = CFrame.new(xi - s * (d - 1.6), top + 0.4, zc),
			Color = k % 2 == 0 and SEAT_A or SEAT_B, Material = Enum.Material.SmoothPlastic, CanCollide = false })
		tiers[k] = { d = d, top = top }
	end
	-- borde inferior metálico y barandilla de cristal
	part(g, { Name = "Viga", Size = Vector3.new(10.4, 1.2, len), CFrame = CFrame.new(xi - s * 5.2, GRADA_Y - 0.6, zc), Color = STEEL,
		Material = Enum.Material.Metal })
	part(g, { Name = "Barandilla", Size = Vector3.new(0.3, 2.4, len), CFrame = CFrame.new(xi - s * 9.85, GRADA_Y + 3.2, zc),
		Color = rgb(190, 230, 255), Material = Enum.Material.Glass, Transparency = 0.55, CanCollide = false })
	part(g, { Name = "Pasamanos", Size = Vector3.new(0.5, 0.5, len), CFrame = CFrame.new(xi - s * 9.85, GRADA_Y + 4.5, zc), Color = STEEL,
		Material = Enum.Material.Metal, CanCollide = false })
	-- ménsulas bajo la grada (cada 30 studs): pieza vertical en el muro y tirante inclinado
	for z = ESTADIO_Z0 - 8, ESTADIO_Z1 + 8, -30 do
		part(g, { Name = "Mensula", Size = Vector3.new(1.2, 8, 1.2), CFrame = CFrame.new(xi - s * 0.6, GRADA_Y - 4, z), Color = STEEL,
			Material = Enum.Material.Metal })
		local a, b = Vector3.new(xi - s * 0.6, GRADA_Y - 8, z), Vector3.new(xi - s * 8.5, GRADA_Y - 1, z)
		part(g, { Name = "Tirante", Size = Vector3.new(0.8, 0.8, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b), Color = STEEL,
			Material = Enum.Material.Metal })
	end
	-- cubierta inclinada roja con remate blanco
	local roofY = GRADA_Y + 20
	part(g, { Name = "Cubierta", Size = Vector3.new(13, 0.8, len + 4), CFrame = CFrame.new(xi - s * 5.5, roofY, zc) * CFrame.Angles(0, 0, s * math.rad(-10)),
		Color = SEAT_A, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part(g, { Name = "RemateCubierta", Size = Vector3.new(0.6, 1.4, len + 4), CFrame = CFrame.new(xi - s * 11.9, roofY - 1.1, zc),
		Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	for z = ESTADIO_Z0 - 2, ESTADIO_Z1 + 2, -46 do
		part(g, { Name = "PilarCubierta", Size = Vector3.new(0.8, roofY - GRADA_Y - 12, 0.8),
			CFrame = CFrame.new(xi - s * 2.5, GRADA_Y + 12 + (roofY - GRADA_Y - 12) / 2, z), Color = STEEL, Material = Enum.Material.Metal, CanCollide = false })
	end
	-- focos bajo la cubierta, apuntando a la pista
	for z = ESTADIO_Z0 - 20, ESTADIO_Z1 + 20, -50 do
		local lamp = part(g, { Name = "Foco", Size = Vector3.new(2.4, 1.2, 2.4), CFrame = CFrame.new(xi - s * 10.5, roofY - 2, z), Color = rgb(250, 250, 240),
			Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Angle = 70
		sl.Range = 45
		sl.Brightness = 2.2
		sl.Color = rgb(255, 248, 230)
		sl.Parent = lamp
	end
	-- banderines triangulares en el borde de la cubierta
	for z = ESTADIO_Z0 - 6, ESTADIO_Z1 + 6, -14 do
		local w = Instance.new("WedgePart")
		w.Name = "Banderola"
		w.Anchored, w.CanCollide, w.CastShadow = true, false, false
		w.Size = Vector3.new(0.2, 3, 2.4)
		w.Color = ({ SEAT_A, Color3.new(1, 1, 1), rgb(255, 200, 40), rgb(60, 140, 240) })[rng:NextInteger(1, 4)]
		w.CFrame = CFrame.new(xi - s * 12, roofY - 3.6, z) * CFrame.Angles(math.pi, 0, 0)
		w.Parent = g
	end
	-- pancartas en el frente de la grada
	local textos = { "¡VAMOS!", "🏁 SLOP RACING", "¡CORRE!", "⭐ ¡A POR TODAS!" }
	local colores = { SEAT_A, rgb(40, 110, 230), rgb(255, 170, 30), rgb(120, 60, 200) }
	local k = 0
	for z = ESTADIO_Z0 - 25, ESTADIO_Z1 + 25, -45 do
		k += 1
		local i = (k + (s > 0 and 1 or 0)) % #textos + 1
		local ban = part(g, { Name = "Pancarta", Size = Vector3.new(0.3, 3.4, 16), CFrame = CFrame.new(xi - s * 10.1, GRADA_Y + 1.2, z),
			Color = colores[i], Material = Enum.Material.Fabric, CanCollide = false, CastShadow = false })
		surfaceText(ban, s < 0 and Enum.NormalId.Right or Enum.NormalId.Left, textos[i], Color3.new(1, 1, 1), 16)
	end
	-- público: cuerpo y cabeza por asiento (con huecos), mirando a la pista
	local pub = Instance.new("Folder")
	pub.Name = "Publico"
	pub.Parent = g
	for kk = 0, 2 do
		local t = tiers[kk]
		local x = xi - s * (t.d - 1.6)
		for z = ESTADIO_Z0 - 3, ESTADIO_Z1 + 3, -5.5 do
			if rng:NextNumber() < 0.78 then
				local zz = z + rng:NextNumber(-0.8, 0.8)
				local body = part(pub, { Name = "Espectador", Size = Vector3.new(1.4, 2.2, 1.8), CFrame = CFrame.new(x, t.top + 1.9, zz),
					Color = SHIRTS[rng:NextInteger(1, #SHIRTS)], Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false,
					CanTouch = false, CastShadow = false })
				body:SetAttribute("BaseY", body.Position.Y)
				local head = ball(pub, "Cabeza", 1.5, Vector3.new(x, t.top + 3.75, zz), SKIN[rng:NextInteger(1, #SKIN)])
				head.CanQuery, head.CanTouch, head.CastShadow = false, false, false
				head:SetAttribute("BaseY", head.Position.Y)
				local w = Instance.new("WeldConstraint") -- (las dos piezas están ancladas: solo los une para el cliente)
				w.Part0, w.Part1 = body, head
				w.Parent = body
			end
		end
	end
end

local function estadio(f)
	local e = Instance.new("Folder")
	e.Name = "Estadio"
	e.Parent = f
	local rng = Random.new(77)
	grada(e, -1, rng)
	grada(e, 1, rng)
	-- 🏁 ARCO DE SALIDA (pasas por debajo al empezar la carrera)
	local zA = P.InicioZ - 10
	local arco = Instance.new("Model")
	arco.Name = "ArcoSalida"
	arco.Parent = e
	for _, s in ipairs({ -1, 1 }) do
		local px = CX + s * (HALF - 2)
		part(arco, { Name = "PilarArco", Size = Vector3.new(3, 26, 3), CFrame = CFrame.new(px, 13, zA), Color = Color3.new(1, 1, 1),
			Material = Enum.Material.SmoothPlastic, CanCollide = false })
		part(arco, { Name = "FranjaArco", Size = Vector3.new(3.1, 3, 3.1), CFrame = CFrame.new(px, 6, zA), Color = SEAT_A,
			Material = Enum.Material.SmoothPlastic, CanCollide = false })
		local sem = part(arco, { Name = "Semaforo", Size = Vector3.new(2, 2, 0.6), CFrame = CFrame.new(px - s * 3, 22, zA + 1.8),
			Color = rgb(60, 230, 90), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		light(sem, rgb(80, 255, 110), 14, 1.5)
	end
	local viga = part(arco, { Name = "VigaArco", Size = Vector3.new(P.Ancho - 1, 4, 3), CFrame = CFrame.new(CX, 27, zA), Color = Color3.new(1, 1, 1),
		Material = Enum.Material.SmoothPlastic, CanCollide = false })
	checker(viga, Enum.NormalId.Back, 44, 2)
	checker(viga, Enum.NormalId.Front, 44, 2)
	local cartel = part(arco, { Name = "CartelSalida", Size = Vector3.new(34, 6, 1), CFrame = CFrame.new(CX, 32, zA), Color = SEAT_A,
		Material = Enum.Material.SmoothPlastic, CanCollide = false })
	surfaceText(cartel, Enum.NormalId.Back, "🏁 SALIDA 🏁", Color3.new(1, 1, 1), 20)
	surfaceText(cartel, Enum.NormalId.Front, "¡BUENA SUERTE!", Color3.new(1, 1, 1), 20)
	-- 📺 MARCADOR (se ve desde el lobby por la entrada y al empezar la carrera)
	local pantalla = part(e, { Name = "Marcador", Size = Vector3.new(40, 13, 1.4), CFrame = CFrame.new(CX, 41, P.InicioZ - 18), Color = rgb(20, 20, 30),
		Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part(e, { Name = "MarcoMarcador", Size = Vector3.new(42, 15, 1), CFrame = CFrame.new(CX, 41, P.InicioZ - 17.6), Color = SEAT_A,
		Material = Enum.Material.SmoothPlastic, CanCollide = false })
	for _, s in ipairs({ -1, 1 }) do
		part(e, { Name = "CableMarcador", Size = Vector3.new(0.4, 12, 0.4), CFrame = CFrame.new(CX + s * 16, 53.5, P.InicioZ - 18), Color = STEEL,
			Material = Enum.Material.Metal, CanCollide = false })
	end
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.LightInfluence = 0
	sg.Brightness = 1.4
	sg.CanvasSize = Vector2.new(800, 260)
	sg.Parent = pantalla
	local titulo = Instance.new("TextLabel")
	titulo.BackgroundTransparency = 1
	titulo.Size = UDim2.fromScale(1, 0.3)
	titulo.Font = Enum.Font.FredokaOne
	titulo.TextScaled = true
	titulo.TextColor3 = rgb(255, 220, 60)
	titulo.Text = "🏁 SLOP RACING 🏁"
	titulo.Parent = sg
	marcadorLabel = Instance.new("TextLabel")
	marcadorLabel.BackgroundTransparency = 1
	marcadorLabel.Position = UDim2.fromScale(0.03, 0.32)
	marcadorLabel.Size = UDim2.fromScale(0.94, 0.4)
	marcadorLabel.Font = Enum.Font.GothamBold
	marcadorLabel.TextScaled = true
	marcadorLabel.RichText = true
	marcadorLabel.TextColor3 = Color3.new(1, 1, 1)
	marcadorLabel.Text = "Esperando la primera carrera..."
	marcadorLabel.Parent = sg
	marcadorRecord = Instance.new("TextLabel")
	marcadorRecord.BackgroundTransparency = 1
	marcadorRecord.Position = UDim2.fromScale(0.03, 0.76)
	marcadorRecord.Size = UDim2.fromScale(0.94, 0.2)
	marcadorRecord.Font = Enum.Font.GothamBold
	marcadorRecord.TextScaled = true
	marcadorRecord.TextColor3 = rgb(120, 230, 255)
	marcadorRecord.Text = "🏆 Récord del servidor: -"
	marcadorRecord.Parent = sg
	-- Apartado 10 (pantallas): la cara que se ve desde la pista estaba negra. Copia de la pantalla en la otra cara,
	-- que repite lo que escribe el servidor en marcadorLabel y marcadorRecord.
	local sg2 = sg:Clone()
	sg2.Face = Enum.NormalId.Front
	sg2.Parent = pantalla
	local copias = sg2:GetChildren()
	for _, par in ipairs({ { marcadorLabel, copias[2] }, { marcadorRecord, copias[3] } }) do
		local origen, copia = par[1], par[2]
		if copia then
			origen:GetPropertyChangedSignal("Text"):Connect(function()
				copia.Text = origen.Text
			end)
		end
	end
	-- Apartado 10 (bordillos): bordillo rojo y blanco a los dos lados de la pista en el tramo del estadio.
	local bord = Instance.new("Folder")
	bord.Name = "Bordillos"
	bord.Parent = e
	local TRAMO = 4
	local k = 0
	for z = P.InicioZ - 2, P.InicioZ - 196, -TRAMO do
		k += 1
		for _, s in ipairs({ -1, 1 }) do
			part(bord, { Name = "Bordillo", Size = Vector3.new(2.4, 0.3, TRAMO), CFrame = CFrame.new(CX + s * (HALF - 1.4), 0.15, z - TRAMO / 2),
				Color = (k % 2 == 0) and SEAT_A or SEAT_B, Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false })
		end
	end
	-- 💡 torres de focos a los lados de la entrada (fuera del pasillo)
	for _, s in ipairs({ -1, 1 }) do
		local tx = CX + s * (HALF + THICK + 5)
		local tz = P.InicioZ + 6
		part(e, { Name = "TorreFocos", Size = Vector3.new(1.6, 46, 1.6), CFrame = CFrame.new(tx, 23, tz), Color = STEEL, Material = Enum.Material.Metal })
		local panel = part(e, { Name = "PanelFocos", Size = Vector3.new(7, 4, 1), CFrame = CFrame.lookAt(Vector3.new(tx, 47, tz), Vector3.new(CX, 10, P.InicioZ - 40)),
			Color = rgb(40, 40, 50), Material = Enum.Material.Metal, CanCollide = false })
		for i = -1, 1 do
			local l = part(e, { Name = "FocoTorre", Size = Vector3.new(1.8, 1.8, 0.4), CFrame = panel.CFrame * CFrame.new(i * 2.2, 0, -0.6),
				Color = rgb(255, 250, 230), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
			if i == 0 then
				local sl = Instance.new("SpotLight")
				sl.Face = Enum.NormalId.Front
				sl.Angle = 50
				sl.Range = 60
				sl.Brightness = 2
				sl.Parent = l
			end
		end
		-- bandera de cuadros en lo alto
		local flag = part(e, { Name = "BanderaCuadros", Size = Vector3.new(0.2, 3.4, 5), CFrame = CFrame.new(tx, 50.5, tz - 2.6), Color = Color3.new(1, 1, 1),
			CanCollide = false, CastShadow = false })
		checker(flag, Enum.NormalId.Left, 5, 3)
		checker(flag, Enum.NormalId.Right, 5, 3)
	end
	return e
end

-- Quita del tramo de gradas el decorado de la zona 1 que quedaría metido dentro de ellas (árboles altos junto al muro)
local function despejarGradas(f)
	local z1 = f:FindFirstChild("Zona1_" .. Config.Biomes[1].id)
	if not z1 then
		return
	end
	for _, d in ipairs(z1:GetDescendants()) do
		if d:IsA("BasePart") and d.Parent then
			local p = d.Position
			local nearWall = math.abs(p.X - (CX - HALF)) < 13 or math.abs(p.X - (CX + HALF)) < 13
			if nearWall and p.Z < ESTADIO_Z0 + 4 and p.Z > ESTADIO_Z1 - 4 and p.Y + d.Size.Y / 2 > GRADA_Y - 3 then
				local m = d:FindFirstAncestorWhichIsA("Model")
				if m and m:IsDescendantOf(z1) then
					m:Destroy()
				else
					d:Destroy()
				end
			end
		end
	end
end

-- Marcador: lo llama GameServer en cada lanzamiento por el pasillo
function Pasillo.Marcador(info)
	if not marcadorLabel then
		return
	end
	local metros = tonumber(info.metros) or 0
	if type(info.icono) == "string" and string.sub(info.icono, 1, 3) == "rbx" then
		info.icono = "" -- icono de imagen: en el texto no se puede pintar
	end
	marcadorLabel.Text = string.format("Última: <b>%s</b> · %s %s\n%s m · %s", tostring(info.nombre), tostring(info.icono or ""),
		tostring(info.criatura), Formulas.Abbrev(metros), tostring(info.zona))
	if metros > recordServidor then
		recordServidor = metros
		marcadorRecord.Text = string.format("🏆 Récord del servidor: %s m (%s)", Formulas.Abbrev(metros), tostring(info.nombre))
	end
end

function Pasillo.Build(map)
	local old = map:FindFirstChild("Pasillo")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Pasillo"
	f.Parent = map

	local L = P.LargoZona
	local z0 = P.InicioZ
	local zEnd = z0 - #Config.Biomes * L
	local xL, xR = CX - HALF, CX + HALF
	local hx, hz = Config.Map.HalfX, Config.Map.HalfZ

	-- 1) Fuera la valla perimetral (la sustituyen los muros), el silo y lo que estorbe en el pasillo
	local contorno = map:FindFirstChild("Contorno")
	if contorno then
		for _, d in ipairs(contorno:GetChildren()) do
			if d.Name == "Valla" or d.Name == "Tabla" then
				d:Destroy()
			end
		end
	end
	for _, d in ipairs(map:GetDescendants()) do
		if (d.Name == "Silo" or d.Name == "CupulaSilo") and d.Parent then
			d:Destroy()
		end
	end
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and d.Parent and not d:IsDescendantOf(f) then
			local p = d.Position
			if p.X > xL - 6 and p.X < xR + 6 and p.Z < z0 + 9 and p.Z > zEnd - 60 then
				d:Destroy()
			end
		end
	end

	-- 2) Terreno: hueco para el pasillo
	local clearFrom, clearTo = z0 - 1, zEnd - 30
	workspace.Terrain:FillBlock(CFrame.new(CX, 70, (clearFrom + clearTo) / 2), Vector3.new(P.Ancho + 20, 170, clearFrom - clearTo),
		Enum.Material.Air)

	-- 3) Muros
	local muros = Instance.new("Folder")
	muros.Name = "Muros"
	muros.Parent = f
	local o = THICK / 2
	local gx1, gx2 = xL - THICK, xR + THICK
	wall(muros, Vector3.new(-hx - THICK, 0, -hz - o), Vector3.new(gx1, 0, -hz - o))
	wall(muros, Vector3.new(gx2, 0, -hz - o), Vector3.new(hx + THICK, 0, -hz - o))
	local hzS = Config.Map.SurZ or hz -- fase K: el muro sur baja hasta la segunda fila de granjas
	wall(muros, Vector3.new(-hx - THICK, 0, hzS + o), Vector3.new(hx + THICK, 0, hzS + o))
	wall(muros, Vector3.new(-hx - o, 0, -hz), Vector3.new(-hx - o, 0, hzS))
	wall(muros, Vector3.new(hx + o, 0, -hz), Vector3.new(hx + o, 0, hzS))
	wall(muros, Vector3.new(xL - o, 0, z0), Vector3.new(xL - o, 0, zEnd))
	wall(muros, Vector3.new(xR + o, 0, z0), Vector3.new(xR + o, 0, zEnd))
	wall(muros, Vector3.new(gx1, 0, zEnd - o), Vector3.new(gx2, 0, zEnd - o))

	-- 4) Zonas
	local rng = Random.new(2026)
	for i, biome in ipairs(Config.Biomes) do
		local zs, ze = z0 - (i - 1) * L, z0 - i * L
		local zf = Instance.new("Folder")
		zf.Name = "Zona" .. i .. "_" .. biome.id
		zf:SetAttribute("Bioma", biome.id)
		zf:SetAttribute("Inicio", zs)
		zf:SetAttribute("Fin", ze)
		zf.Parent = f
		local def = ZONAS[biome.id] or ZONAS.Prado
		checkerFloor(zf, zs, ze, def.suelo[1], def.suelo[2], i == 1 and 2 or 0)
		if i > 1 then -- transición: el suelo pasa poco a poco del color de la zona anterior al de esta
			local prev = Config.Biomes[i - 1]
			transicion(zf, zs, ZONAS[prev.id] or ZONAS.Prado, def, biome.color)
		end
		gateway(zf, zs - 4, biome, i, def.puerta[1], def.puerta[2])
		def.decorar(zf, rng, zs - 30, ze)
	end
	-- 🏟️ Estadio del primer tramo (fase B)
	estadio(f)
	despejarGradas(f)
	-- (ALPHA 1.3: aquí estaban el arco de META y el cartel del final. Se quitaron: nada enseña dónde acaba el pasillo.
	-- El límite de verdad sigue siendo el muro del fondo y Formulas.LandingStuds.)

	-- 5) Entrada: borde de despegue, texto en el suelo, barrera invisible y cartel
	local entrada = Instance.new("Folder")
	entrada.Name = "Entrada"
	entrada.Parent = f
	local padW = P.AnchoBorde or 36
	local padZ = z0 + 6
	local pad = part(entrada, { Name = "BordeDespegue", Size = Vector3.new(padW, 0.5, 7), CFrame = CFrame.new(CX, 0.25, padZ),
		Color = rgb(255, 150, 30), Material = Enum.Material.Neon, CanCollide = false })
	surfaceText(pad, Enum.NormalId.Top, "🐾 PISA PARA MONTAR 🐾", Color3.new(1, 1, 1), 14)
	emitter(pad, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 30, Lifetime = NumberRange.new(0.8, 1.6),
		Speed = NumberRange.new(5, 10), EmissionDirection = Enum.NormalId.Top, Size = NumberSequence.new(0.7, 0),
		Color = ColorSequence.new(rgb(255, 220, 80), rgb(255, 90, 30)), LightEmission = 1 })
	part(entrada, { Name = "LineaRoja", Size = Vector3.new(P.Ancho, 0.2, 0.8), CFrame = CFrame.new(CX, 0.1, z0 + 0.4),
		Color = rgb(220, 40, 40), Material = Enum.Material.Neon, CanCollide = false })
	floorText(entrada, z0 - 14, "ZONA DE DESPEGUE", Color3.new(1, 1, 1))
	for _, sx in ipairs({ -1, 1 }) do
		local x = CX + sx * (padW / 2 + 2)
		for k = 0, 2 do
			cube(entrada, "PosteBorde", Vector3.new(3, 3, 3), Vector3.new(x, k * 3, padZ), k % 2 == 0 and rgb(255, 150, 30) or rgb(40, 40, 50))
		end
		local orb = ball(entrada, "LuzBorde", 3, Vector3.new(x, 10.5, padZ), rgb(255, 170, 40), Enum.Material.Neon)
		light(orb, rgb(255, 160, 40), 22, 2.5)
	end
	-- Zona de contacto (invisible): la detecta GameServer
	local hitbox = part(entrada, { Name = "ZonaLanzamiento", Size = Vector3.new(padW, 8, 9), CFrame = CFrame.new(CX, 4, padZ - 0.5),
		Transparency = 1, CanCollide = false, CanQuery = false })
	-- Barrera invisible (no se entra andando; la montura pasa por encima)
	part(entrada, { Name = "BarreraInvisible", Size = Vector3.new(P.Ancho + THICK * 2, P.AltoMuro + 40, 2),
		CFrame = CFrame.new(CX, (P.AltoMuro + 40) / 2, z0 - 1), Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false })
	-- Gran cartel sobre la entrada
	studs(part(entrada, { Name = "VigaEntrada", Size = Vector3.new(P.Ancho + THICK * 2, 9, 5),
		CFrame = CFrame.new(CX, P.AltoMuro - 4.5, z0 + 1), Color = rgb(206, 124, 66) }), true)
	local sign = part(entrada, { Name = "CartelPasillo", Size = Vector3.new(P.Ancho * 0.8, 8, 0.6), CFrame = CFrame.new(CX, P.AltoMuro - 4.5, z0 + 3.7),
		Transparency = 1, CanCollide = false })
	surfaceText(sign, Enum.NormalId.Back, "🚀 PASILLO DE LANZAMIENTO 🚀", rgb(255, 230, 100), 20)
	part(entrada, { Name = "CaminoBorde", Size = Vector3.new(10, 0.2, 20), CFrame = CFrame.new(CX, 0.1, padZ + 13),
		Color = rgb(150, 110, 70), Material = Enum.Material.Ground, CanCollide = false })

	return hitbox
end

return Pasillo