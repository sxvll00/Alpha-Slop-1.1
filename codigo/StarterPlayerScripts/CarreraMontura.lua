-- ModuleScript: StarterPlayerScripts/CarreraMontura
-- CARRERA MONTADA por el pasillo (sustituye al vuelo automático). Tú llevas a tu criatura:
--   ← / → (A / D, stick o botones táctiles) para esquivar y Espacio / W / ↑ para saltar.
--   Obstáculos de cada zona (vallas para saltar, muros con hueco, rocas rodando) y el decorado de los lados.
--   Estrellas para coger: cada una da +4% de monedas y sin choques +25% (lo paga el servidor, con tope).
--   Cada tipo de criatura corre a su manera: galope, saltitos, contoneo, a dos patas, reptando, volando o flotando.
--   Al cambiar de zona hay una transición de corte estilo anime con el nombre de la zona.
-- El resultado (criatura, zona) ya lo ha decidido el servidor: la carrera llega siempre a la zona que te toca.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))

local Carrera = {}
local P = Config.Pasillo
local CX, HALF = P.CentroX, P.Ancho / 2
local WHITE = Color3.new(1, 1, 1)
local OUTLINE = Color3.fromRGB(15, 12, 30)
local TITLE, BODY = Enum.Font.FredokaOne, Enum.Font.GothamBold

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function tween(inst, time, props, style, dir)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function label(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, TextColor3 = WHITE, Font = TITLE, TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0.5) }, parent)
	make("UIStroke", { Color = OUTLINE, Thickness = 3 }, l)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end

-- Colores de los obstáculos y la decoración por zona
local THEME = {
	Prado = { a = rgb(240, 200, 90), b = rgb(200, 150, 60), mat = Enum.Material.Plastic, roll = rgb(140, 140, 150), name = "paca",
		post = rgb(225, 185, 85), deco = { rgb(255, 120, 150), rgb(255, 235, 90), rgb(170, 140, 255), rgb(255, 255, 255) },
		grass = rgb(110, 190, 70), flag = { rgb(255, 90, 90), rgb(255, 220, 70), rgb(90, 180, 255) } },
	Selva = { a = rgb(130, 85, 45), b = rgb(90, 150, 60), mat = Enum.Material.Wood, roll = rgb(110, 120, 100), name = "tronco",
		post = rgb(115, 75, 40), deco = { rgb(230, 70, 60), rgb(255, 160, 40), rgb(250, 240, 220) },
		grass = rgb(60, 140, 55), flag = { rgb(80, 200, 90), rgb(255, 170, 40), rgb(230, 70, 60) } },
	Desierto = { a = rgb(220, 170, 100), b = rgb(70, 160, 70), mat = Enum.Material.Sandstone, roll = rgb(200, 150, 90), name = "roca",
		post = rgb(70, 160, 70), deco = { rgb(235, 225, 200), rgb(190, 140, 90), rgb(160, 120, 80) },
		grass = rgb(175, 160, 90), flag = { rgb(230, 90, 60), rgb(255, 210, 120), rgb(70, 160, 160) } },
	Tundra = { a = rgb(170, 225, 255), b = rgb(240, 248, 255), mat = Enum.Material.Ice, roll = rgb(245, 250, 255), name = "hielo",
		post = rgb(235, 245, 255), deco = { rgb(250, 252, 255), rgb(200, 230, 255), rgb(150, 210, 255) },
		grass = rgb(220, 235, 245), flag = { rgb(120, 190, 255), rgb(255, 255, 255), rgb(190, 150, 255) } },
	Volcan = { a = rgb(45, 35, 40), b = rgb(255, 110, 30), mat = Enum.Material.Basalt, roll = rgb(255, 110, 30), name = "lava",
		post = rgb(60, 50, 55), deco = { rgb(255, 110, 30), rgb(255, 190, 60), rgb(80, 70, 75) },
		grass = rgb(70, 60, 60), flag = { rgb(255, 110, 30), rgb(40, 35, 40), rgb(255, 200, 70) } },
	Piratas = { a = rgb(140, 90, 50), b = rgb(240, 220, 160), mat = Enum.Material.WoodPlanks, roll = rgb(140, 90, 50), name = "barril",
		post = rgb(120, 75, 40), deco = { rgb(255, 200, 50), rgb(240, 225, 170), rgb(200, 170, 110) },
		grass = rgb(230, 205, 140), flag = { rgb(30, 30, 35), rgb(230, 50, 50), rgb(255, 255, 255) } },
	Zombis = { a = rgb(110, 110, 120), b = rgb(120, 200, 80), mat = Enum.Material.Slate, roll = rgb(130, 130, 140), name = "lápida",
		post = rgb(70, 60, 55), deco = { rgb(120, 200, 80), rgb(90, 80, 60), rgb(110, 110, 120) },
		grass = rgb(80, 95, 60), flag = { rgb(120, 200, 80), rgb(60, 60, 70), rgb(150, 90, 200) } },
	Fantasmas = { a = rgb(70, 55, 95), b = rgb(255, 140, 30), mat = Enum.Material.Wood, roll = rgb(255, 140, 30), name = "calabaza",
		post = rgb(40, 30, 55), deco = { rgb(255, 140, 30), rgb(170, 120, 255), rgb(230, 235, 255) },
		grass = rgb(70, 50, 95), flag = { rgb(255, 140, 30), rgb(120, 70, 200), rgb(30, 25, 40) } },
	Dulces = { a = rgb(255, 120, 180), b = rgb(255, 255, 255), mat = Enum.Material.SmoothPlastic, roll = rgb(255, 210, 60), name = "caramelo",
		post = rgb(255, 255, 255), deco = { rgb(255, 80, 120), rgb(90, 190, 255), rgb(140, 240, 140) },
		grass = rgb(255, 200, 225), flag = { rgb(255, 80, 120), rgb(255, 210, 60), rgb(90, 190, 255) } },
	Abismo = { a = rgb(40, 80, 150), b = rgb(90, 240, 255), mat = Enum.Material.Glass, roll = rgb(255, 110, 140), name = "coral",
		post = rgb(30, 60, 110), deco = { rgb(255, 110, 140), rgb(90, 240, 200), rgb(180, 110, 255) },
		grass = rgb(30, 60, 110), flag = { rgb(90, 240, 255), rgb(255, 110, 140), rgb(255, 255, 255) } },
	Cristal = { a = rgb(120, 235, 255), b = rgb(190, 110, 255), mat = Enum.Material.Glass, roll = rgb(190, 110, 255), name = "cristal",
		post = rgb(80, 75, 95), deco = { rgb(120, 235, 255), rgb(190, 110, 255), rgb(255, 120, 210) },
		grass = rgb(70, 60, 90), flag = { rgb(120, 235, 255), rgb(190, 110, 255), rgb(255, 120, 210) } },
	Robots = { a = rgb(90, 96, 112), b = rgb(60, 240, 255), mat = Enum.Material.Metal, roll = rgb(170, 175, 185), name = "chatarra",
		post = rgb(50, 55, 68), deco = { rgb(60, 240, 255), rgb(255, 60, 140), rgb(255, 200, 60) },
		grass = rgb(70, 76, 90), flag = { rgb(60, 240, 255), rgb(255, 60, 140), rgb(255, 200, 60) } },
	Galaxia = { a = rgb(60, 40, 120), b = rgb(200, 130, 255), mat = Enum.Material.Neon, roll = rgb(150, 150, 170), name = "meteorito",
		post = rgb(30, 20, 60), deco = { rgb(255, 255, 255), rgb(200, 130, 255), rgb(120, 200, 255) },
		grass = rgb(30, 20, 60), flag = { rgb(200, 130, 255), rgb(120, 200, 255), rgb(255, 210, 90) } },
	Pantano = { a = rgb(80, 66, 50), b = rgb(150, 230, 60), mat = Enum.Material.Mud, roll = rgb(110, 150, 60), name = "tronco podrido",
		post = rgb(70, 60, 45), deco = { rgb(150, 230, 60), rgb(110, 75, 45), rgb(176, 74, 224) },
		grass = rgb(86, 110, 58), flag = { rgb(150, 230, 60), rgb(70, 60, 45), rgb(176, 74, 224) } },
	Samurai = { a = rgb(205, 40, 45), b = rgb(40, 35, 40), mat = Enum.Material.Wood, roll = rgb(255, 170, 205), name = "farol",
		post = rgb(205, 40, 45), deco = { rgb(255, 170, 205), rgb(255, 255, 255), rgb(205, 40, 45) },
		grass = rgb(210, 195, 170), flag = { rgb(205, 40, 45), rgb(255, 255, 255), rgb(255, 170, 205) } },
	Oeste = { a = rgb(140, 90, 50), b = rgb(70, 150, 70), mat = Enum.Material.WoodPlanks, roll = rgb(170, 130, 80), name = "rodadora",
		post = rgb(110, 70, 40), deco = { rgb(70, 150, 70), rgb(230, 190, 140), rgb(190, 60, 50) },
		grass = rgb(215, 155, 95), flag = { rgb(190, 60, 50), rgb(255, 220, 120), rgb(90, 55, 30) } },
	Dinos = { a = rgb(120, 95, 70), b = rgb(240, 235, 215), mat = Enum.Material.Slate, roll = rgb(240, 225, 190), name = "hueso",
		post = rgb(110, 80, 60), deco = { rgb(60, 150, 60), rgb(240, 235, 215), rgb(255, 110, 30) },
		grass = rgb(104, 150, 60), flag = { rgb(255, 110, 30), rgb(60, 150, 60), rgb(240, 235, 215) } },
	Hongos = { a = rgb(225, 60, 70), b = rgb(240, 230, 210), mat = Enum.Material.SmoothPlastic, roll = rgb(180, 90, 230), name = "seta",
		post = rgb(240, 230, 210), deco = { rgb(225, 60, 70), rgb(120, 255, 200), rgb(180, 90, 230) },
		grass = rgb(95, 68, 122), flag = { rgb(225, 60, 70), rgb(120, 255, 200), rgb(255, 160, 60) } },
	Cielo = { a = rgb(255, 255, 255), b = rgb(255, 210, 80), mat = Enum.Material.SmoothPlastic, roll = rgb(255, 255, 255), name = "nube",
		post = rgb(255, 225, 120), deco = { rgb(255, 255, 255), rgb(180, 220, 255), rgb(255, 225, 120) },
		grass = rgb(215, 235, 255), flag = { rgb(150, 210, 255), rgb(255, 255, 255), rgb(255, 210, 80) } },
	Juguetes = { a = rgb(230, 60, 60), b = rgb(60, 120, 230), mat = Enum.Material.Plastic, roll = rgb(255, 200, 40), name = "pelota",
		post = rgb(255, 200, 40), deco = { rgb(230, 60, 60), rgb(60, 120, 230), rgb(70, 190, 90) },
		grass = rgb(255, 225, 120), flag = { rgb(230, 60, 60), rgb(255, 200, 40), rgb(60, 120, 230) } },
	Olimpo = { a = rgb(248, 245, 238), b = rgb(255, 205, 70), mat = Enum.Material.Marble, roll = rgb(248, 245, 238), name = "columna",
		post = rgb(248, 245, 238), deco = { rgb(255, 205, 70), rgb(248, 245, 238), rgb(120, 170, 255) },
		grass = rgb(230, 225, 210), flag = { rgb(255, 205, 70), rgb(255, 255, 255), rgb(70, 110, 255) } },
	Arcoiris = { a = rgb(255, 120, 200), b = rgb(120, 220, 255), mat = Enum.Material.Neon, roll = rgb(255, 230, 60), name = "estrella",
		post = rgb(255, 255, 255), deco = { rgb(255, 80, 80), rgb(255, 230, 60), rgb(70, 160, 255) },
		grass = rgb(255, 205, 235), flag = { rgb(255, 80, 80), rgb(90, 220, 100), rgb(170, 100, 255) } },
	Vacio = { a = rgb(34, 24, 52), b = rgb(170, 80, 255), mat = Enum.Material.Neon, roll = rgb(60, 50, 80), name = "roca del vacío",
		post = rgb(20, 16, 30), deco = { rgb(170, 80, 255), rgb(255, 150, 60), rgb(255, 255, 255) },
		grass = rgb(26, 18, 42), flag = { rgb(170, 80, 255), rgb(255, 150, 60), rgb(20, 16, 30) } },
}

-- Decorado pequeño del pasillo: no choca en las carreras fáciles
local SMALL_DECOR = { Arbusto = true, Roca = true, Seta = true, PieSeta = true, RocaArenisca = true, BrazoCactus = true, Cactus = true,
	Calavera = true, PinchoHielo = true, Obsidiana = true, RocaVolcanica = true }

local function zoneAt(z)
	local studsIn = math.max(0, P.InicioZ - z)
	local zi = math.clamp(math.floor(studsIn / P.LargoZona) + 1, 1, #Config.Biomes)
	return Config.Biomes[zi], zi
end

-- Bloque con studs (pos = centro)
local function block(parent, size, pos, color, mat, name)
	return make("Part", { Name = name or "Obstaculo", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Size = size, CFrame = typeof(pos) == "CFrame" and pos or CFrame.new(pos), Color = color, Material = mat or Enum.Material.Plastic,
		TopSurface = Enum.SurfaceType.Studs, BottomSurface = Enum.SurfaceType.Smooth }, parent)
end

-- Adorno: nunca choca, sin sombra (no estorba ni gasta)
local function deco(parent, size, cf, color, mat, extra)
	local p = make("Part", { Name = "Adorno", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.SmoothPlastic }, parent)
	for k, v in pairs(extra or {}) do
		p[k] = v
	end
	return p
end

-- Dificultad 0..1: sube con tu NIVEL de jugador y un poco con cada zona.
-- Nivel 1 en el Prado = muy pocos obstáculos y fáciles; hacia el nivel 45 y en el Volcán, la carrera completa.
local function difficulty(level, zi)
	local byLevel = math.clamp((level - 1) / 44, 0, 1)
	return math.clamp(byLevel * 0.82 + (zi - 1) * 0.06, 0, 1)
end
Carrera.Difficulty = difficulty

-- ---------- Decoración que no estorba: en el suelo (plana) o por encima / a los lados ----------
local function groundDeco(folder, rng, th, biomeId, z0, z1)
	local zz = z0
	while zz > z1 do
		local x = CX + rng:NextNumber(-HALF + 3, HALF - 3)
		local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		local r = rng:NextInteger(1, 3)
		if biomeId == "Prado" then
			if r == 1 then -- flor
				local c = th.deco[rng:NextInteger(1, #th.deco)]
				for k = 0, 3 do
					deco(folder, Vector3.new(0.7, 0.15, 0.7), CFrame.new(x, 0.12, zz) * yaw * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0.45, 0, 0), c)
				end
				deco(folder, Vector3.new(0.5, 0.2, 0.5), CFrame.new(x, 0.18, zz), rgb(255, 210, 60), Enum.Material.Neon)
			else -- matojo de hierba
				for k = 1, 3 do
					deco(folder, Vector3.new(0.25, rng:NextNumber(0.6, 1.1), 0.25), CFrame.new(x + (k - 2) * 0.35, 0.4, zz) * CFrame.Angles(0, 0, (k - 2) * 0.35), th.grass, Enum.Material.Grass)
				end
			end
		elseif biomeId == "Selva" then
			if r == 1 then -- setita
				local c = th.deco[rng:NextInteger(1, 2)]
				deco(folder, Vector3.new(0.35, 0.7, 0.35), CFrame.new(x, 0.35, zz), rgb(250, 240, 220))
				deco(folder, Vector3.new(1.3, 0.4, 1.3), CFrame.new(x, 0.85, zz) * yaw, c)
			else -- hojas caídas
				deco(folder, Vector3.new(1.6, 0.1, 0.9), CFrame.new(x, 0.08, zz) * yaw, th.grass:Lerp(rgb(120, 170, 60), rng:NextNumber()), Enum.Material.Grass)
			end
		elseif biomeId == "Desierto" then
			if r == 1 then -- piedrecitas
				for k = 1, 3 do
					deco(folder, Vector3.one * rng:NextNumber(0.4, 0.8), CFrame.new(x + rng:NextNumber(-1, 1), 0.25, zz + rng:NextNumber(-1, 1)) * yaw, th.deco[rng:NextInteger(1, 3)], Enum.Material.Sandstone)
				end
			else -- huellas en la arena
				for k = 0, 2 do
					deco(folder, Vector3.new(0.6, 0.06, 0.9), CFrame.new(x + (k % 2) * 0.9, 0.05, zz - k * 1.6), rgb(200, 160, 105), Enum.Material.Sand)
				end
			end
		elseif biomeId == "Tundra" then
			if r == 1 then -- cristal de hielo pequeño
				deco(folder, Vector3.new(0.5, 1.2, 0.5), CFrame.new(x, 0.5, zz) * yaw * CFrame.Angles(0.25, 0, 0.2), rgb(170, 225, 255), Enum.Material.Glass, { Transparency = 0.25 })
			else -- mancha de nieve
				deco(folder, Vector3.new(rng:NextNumber(3, 5), 0.12, rng:NextNumber(2, 3.5)), CFrame.new(x, 0.08, zz) * yaw, rgb(250, 252, 255), Enum.Material.Snow)
			end
		elseif biomeId ~= "Volcan" then -- zonas nuevas: piedrecitas y destellos de los colores de la zona
			if r == 1 then
				for k = 1, 3 do
					deco(folder, Vector3.one * rng:NextNumber(0.4, 0.8), CFrame.new(x + rng:NextNumber(-1, 1), 0.25, zz + rng:NextNumber(-1, 1)) * yaw,
						th.deco[rng:NextInteger(1, #th.deco)])
				end
			else
				deco(folder, Vector3.new(0.5, 0.1, 0.5), CFrame.new(x, 0.06, zz) * yaw, th.deco[1], Enum.Material.Neon)
			end
		else -- Volcán
			if r == 1 then -- grieta de lava
				deco(folder, Vector3.new(0.35, 0.08, rng:NextNumber(3, 6)), CFrame.new(x, 0.06, zz) * yaw, rgb(255, 120, 30), Enum.Material.Neon)
			else -- ceniza
				deco(folder, Vector3.one * rng:NextNumber(0.5, 0.9), CFrame.new(x, 0.3, zz) * yaw, th.deco[3], Enum.Material.Basalt)
			end
		end
		zz -= rng:NextNumber(7, 13)
	end
end

-- Banderines por encima del pasillo (muy altos: no tapan la vista ni se chocan)
local function bunting(folder, rng, th, z)
	local y = 22
	local L = P.Ancho + 4
	for _, s in ipairs({ -1, 1 }) do
		deco(folder, Vector3.new(0.6, y, 0.6), CFrame.new(CX + s * (L / 2), y / 2, z), rgb(90, 70, 55), Enum.Material.Wood)
	end
	local rope = deco(folder, Vector3.new(L, 0.15, 0.15), CFrame.new(CX, y - 1.2, z), rgb(60, 50, 45))
	local n = 14
	for k = 1, n do
		local fx = CX - L / 2 + L * (k - 0.5) / n
		local sag = math.sin((k - 0.5) / n * math.pi) * 1.8
		deco(folder, Vector3.new(1.6, 1.6, 0.1), CFrame.new(fx, y - 2.2 - sag, z) * CFrame.Angles(0, 0, math.rad(45)),
			th.flag[(k % #th.flag) + 1])
	end
	return rope
end

-- Farolillo / globo flotando a un lado, alto
local function floater(folder, rng, th, biomeId, z)
	local side = rng:NextInteger(0, 1) == 0 and -1 or 1
	local x = CX + side * rng:NextNumber(HALF - 12, HALF - 2)
	local y = rng:NextNumber(15, 21)
	local c = th.flag[rng:NextInteger(1, #th.flag)]
	local p = deco(folder, Vector3.one * 2.4, CFrame.new(x, y, z), c, biomeId == "Volcan" and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		{ Shape = Enum.PartType.Ball, Transparency = 0.05 })
	deco(folder, Vector3.new(0.08, 3, 0.08), CFrame.new(x, y - 2.7, z), rgb(240, 240, 240))
	return p, y
end

-- =====================================================================
-- GENERAR EL CIRCUITO
-- Tipos de obstáculo (van apareciendo según la dificultad):
--   valla (saltar) · muro con hueco · postes en eslalon · rocas rodando · barrera deslizante · combos
-- =====================================================================
local function buildCourse(folder, startZ, endZ, maxStars, seed, level)
	local rng = Random.new(seed)
	local obstacles, stars, floaters = {}, {}, {}
	local starsLeft = maxStars
	local function addStar(pos)
		if starsLeft <= 0 then
			return
		end
		starsLeft -= 1
		local s = make("Part", { Name = "Estrella", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2, CFrame = CFrame.new(pos), Color = rgb(255, 225, 60),
			Material = Enum.Material.Neon }, folder)
		local bb = make("BillboardGui", { Size = UDim2.fromScale(3.4, 3.4), LightInfluence = 0, AlwaysOnTop = false }, s)
		make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "⭐", TextScaled = true }, bb)
		make("PointLight", { Color = rgb(255, 220, 80), Range = 7, Brightness = 1.2 }, s)
		table.insert(stars, { part = s, pos = pos, taken = false })
	end
	-- fila de estrellas en un tramo libre (para que con pocos obstáculos sigas pudiendo coger estrellas)
	local function starTrail(zA)
		local x0 = CX + rng:NextNumber(-HALF + 10, HALF - 10)
		local drift = rng:NextNumber(-2.5, 2.5)
		for k = 0, 2 do
			addStar(Vector3.new(math.clamp(x0 + drift * k, CX - HALF + 6, CX + HALF - 6), 4, zA - k * 6))
		end
	end
	local function addObs(o)
		table.insert(obstacles, o)
		return o
	end

	-- ----- piezas -----
	local function valla(z, th, d)
		local w = P.Ancho - 4
		local hgt = 3 + d * 0.8 -- más baja al principio
		local m = make("Model", { Name = "Valla" }, folder)
		for k = 0, 7 do
			block(m, Vector3.new(w / 8, hgt, 2.4), Vector3.new(CX - w / 2 + w / 8 * (k + 0.5), hgt / 2, z), k % 2 == 0 and th.a or th.b, th.mat)
		end
		-- aviso en el suelo: franja clara antes de la valla
		deco(m, Vector3.new(w, 0.1, 1.2), CFrame.new(CX, 0.07, z + 8), WHITE, Enum.Material.Neon, { Transparency = 0.55 })
		addObs({ model = m, c = Vector3.new(CX, hgt / 2, z), h = Vector3.new(w / 2, hgt / 2, 1.2), kind = "valla" })
		addStar(Vector3.new(CX + rng:NextNumber(-20, 20), 9, z))
	end

	local function muro(z, th, d)
		local gapW = 34 - d * 13 -- hueco ancho al principio, más estrecho después
		local gapX = CX + rng:NextNumber(-HALF + gapW / 2 + 4, HALF - gapW / 2 - 4)
		local m = make("Model", { Name = "Muro" }, folder)
		local left0, left1 = CX - HALF + 2, gapX - gapW / 2
		local right0, right1 = gapX + gapW / 2, CX + HALF - 2
		local H = 9 -- bajo: la cámara ve por encima lo que viene detrás
		for _, seg in ipairs({ { left0, left1 }, { right0, right1 } }) do
			local sw = seg[2] - seg[1]
			if sw > 1 then
				local cx = (seg[1] + seg[2]) / 2
				block(m, Vector3.new(sw, H, 3), Vector3.new(cx, H / 2, z), th.a, th.mat)
				block(m, Vector3.new(sw, 1.4, 3.4), Vector3.new(cx, H + 0.7, z), th.b, th.mat)
				addObs({ model = m, c = Vector3.new(cx, H / 2, z), h = Vector3.new(sw / 2, H / 2 + 0.7, 1.5), kind = "muro" })
			end
		end
		-- marca suave en el suelo que señala el hueco
		deco(m, Vector3.new(gapW - 6, 0.12, 8), CFrame.new(gapX, 0.1, z + 9), rgb(90, 255, 140), Enum.Material.Neon, { Transparency = 0.6 })
		addStar(Vector3.new(gapX, 4, z))
	end

	local function postes(z, th, d, biomeId)
		-- eslalon: postes alternando lados; siempre queda sitio para pasar
		local n = 2 + math.floor(d * 3 + rng:NextNumber(0, 0.6))
		local side = rng:NextInteger(0, 1) == 0 and -1 or 1
		for k = 0, n - 1 do
			local zz = z - k * (16 - d * 4)
			local x = CX + side * rng:NextNumber(6, HALF - 12)
			local m = make("Model", { Name = "Poste" }, folder)
			local w = biomeId == "Desierto" and 2.6 or 3.6
			local hgt = biomeId == "Desierto" and 7 or 5
			block(m, Vector3.new(w, hgt, w), Vector3.new(x, hgt / 2, zz), th.post, th.mat)
			if biomeId == "Desierto" then -- cactus con brazos
				block(m, Vector3.new(2.6, 1.2, 1.4), Vector3.new(x + 1.8, 3.6, zz), th.post, th.mat)
				block(m, Vector3.new(1.2, 2.4, 1.2), Vector3.new(x + 2.6, 4.8, zz), th.post, th.mat)
			elseif biomeId == "Tundra" then -- muñeco de nieve
				block(m, Vector3.new(2.6, 2.2, 2.6), Vector3.new(x, hgt + 1.1, zz), WHITE, Enum.Material.Snow)
				deco(m, Vector3.new(0.4, 0.4, 1.4), CFrame.new(x, hgt + 1.2, zz + 1.6), rgb(255, 140, 40))
			elseif biomeId == "Volcan" then
				deco(m, Vector3.new(w + 0.2, 0.4, w + 0.2), CFrame.new(x, hgt * 0.6, zz), rgb(255, 110, 30), Enum.Material.Neon)
			else
				block(m, Vector3.new(w + 0.6, 0.8, w + 0.6), Vector3.new(x, hgt + 0.4, zz), th.b, th.mat)
			end
			addObs({ model = m, c = Vector3.new(x, hgt / 2, zz), h = Vector3.new(w / 2 + 0.4, hgt / 2 + 0.5, w / 2), kind = "poste" })
			if k == 0 then
				addStar(Vector3.new(CX - side * rng:NextNumber(8, 22), 4, zz))
			end
			side = -side
		end
		return (n - 1) * 16
	end

	local function rodante(z, th, d, biomeId)
		local r = 3.6 + d * 1.2
		local ball = make("Part", { Name = "Rodante", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			Shape = Enum.PartType.Ball, Size = Vector3.one * r * 2, CFrame = CFrame.new(CX, r, z), Color = th.roll,
			Material = biomeId == "Volcan" and Enum.Material.Neon or th.mat }, folder)
		if biomeId == "Volcan" then
			make("Fire", { Size = 4, Heat = 6, Color = rgb(255, 120, 30), SecondaryColor = rgb(255, 220, 80) }, ball)
		end
		local phase, spd = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.9, 1.3) + d * 0.7
		addObs({ model = ball, c = Vector3.new(CX, r, z), h = Vector3.new(r * 0.85, r * 0.85, r * 0.85), kind = "rodante",
			move = function(t)
				local x = CX + math.sin(t * spd + phase) * (HALF - 10)
				return Vector3.new(x, r, z), CFrame.Angles(0, 0, -(x - CX) / r)
			end })
		addStar(Vector3.new(CX + rng:NextNumber(-25, 25), 4, z - 14))
	end

	local function deslizante(z, th, d)
		-- barrera baja que va de lado a lado: esquívala o sáltala
		local w = 22 + d * 8
		local hgt = 4
		local body = block(folder, Vector3.new(w, hgt, 2.4), Vector3.new(CX, hgt / 2, z), rgb(255, 205, 40), Enum.Material.DiamondPlate, "Deslizante")
		local parts = { { body, CFrame.new() } }
		for k = -2, 2 do
			local s = block(folder, Vector3.new(w / 10, hgt + 0.1, 2.5), Vector3.new(CX + k * w / 5, hgt / 2, z), rgb(30, 28, 35), Enum.Material.SmoothPlastic, "Raya")
			table.insert(parts, { s, CFrame.new(k * w / 5, 0, 0) })
		end
		local phase, spd = rng:NextNumber(0, math.pi * 2), 0.8 + d * 0.8
		local range = HALF - w / 2 - 3
		addObs({ model = body, parts = parts, c = Vector3.new(CX, hgt / 2, z), h = Vector3.new(w / 2, hgt / 2, 1.2), kind = "deslizante",
			move = function(t)
				return Vector3.new(CX + math.sin(t * spd + phase) * range, hgt / 2, z), CFrame.new()
			end })
		addStar(Vector3.new(CX + rng:NextNumber(-20, 20), 9, z))
	end

	-- ----- recorrido -----
	local z = startZ - 75 -- arranque libre
	local nextBunting = startZ - 40
	groundDeco(folder, rng, THEME.Prado, "Prado", startZ - 10, startZ - 75)
	while z > endZ + 28 do
		local biome, zi = zoneAt(z)
		local th = THEME[biome.id] or THEME.Prado
		local d = difficulty(level, zi)
		-- pesos de cada tipo según la dificultad
		local choices = {
			{ "valla", 3 },
			{ "muro", 2.5 },
			{ "postes", 2.5 },
			{ "rodante", d >= 0.12 and 2 or 0 },
			{ "deslizante", d >= 0.25 and 2 or 0 },
			{ "combo", d >= 0.5 and (1 + d * 2) or 0 },
		}
		local sum = 0
		for _, c in ipairs(choices) do
			sum += c[2]
		end
		local pick, acc = rng:NextNumber(0, sum), 0
		local kind = "valla"
		for _, c in ipairs(choices) do
			acc += c[2]
			if pick <= acc and c[2] > 0 then
				kind = c[1]
				break
			end
		end
		local extra = 0
		if kind == "valla" then
			valla(z, th, d)
		elseif kind == "muro" then
			muro(z, th, d)
		elseif kind == "postes" then
			extra = postes(z, th, d, biome.id)
		elseif kind == "rodante" then
			rodante(z, th, d, biome.id)
		elseif kind == "deslizante" then
			deslizante(z, th, d)
		else -- combo: dos cosas seguidas
			if rng:NextInteger(0, 1) == 0 then
				valla(z, th, d)
				extra = 22 + postes(z - 22, th, d, biome.id)
			else
				muro(z, th, d)
				rodante(z - 24, th, d, biome.id)
				extra = 24
			end
		end
		-- hueco hasta el siguiente: grande al principio, se va cerrando con la dificultad
		local gap = (108 - d * 60) * rng:NextNumber(0.85, 1.15)
		local zNext = z - extra - gap
		-- en el tramo libre: estrellas y decoración
		if gap > 60 then
			starTrail(z - extra - gap * 0.5)
		end
		groundDeco(folder, rng, th, biome.id, z - extra - 10, zNext + 10)
		while nextBunting > zNext do
			local bb = zoneAt(nextBunting)
			-- (sin banderines encima del pasillo: quitados a petición)
			nextBunting -= rng:NextNumber(90, 130)
		end
		if rng:NextNumber() < 0.7 then
			local fz = z - extra - gap * rng:NextNumber(0.3, 0.7)
			local p, fy = floater(folder, rng, th, biome.id, fz)
			table.insert(floaters, { part = p, y = fy, ph = rng:NextNumber(0, 6) })
		end
		z = zNext
	end
	return obstacles, stars, floaters
end

-- =====================================================================
-- EFECTOS DE PANTALLA DE LA CARRERA (suaves: nunca tapan el centro de la pantalla)
-- =====================================================================
-- Cartel de zona: una franja fina arriba, rápida
local function zoneSlash(gui, biome, index)
	local holder = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 40, ClipsDescendants = true }, gui)
	local y = 0.2
	local s = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1.4, 0, 0, 54), Rotation = -3,
		Position = UDim2.fromScale(-0.8, y), BackgroundColor3 = rgb(12, 10, 22), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 40 }, holder)
	make("Frame", { Size = UDim2.new(1, 0, 0, 4), Position = UDim2.new(0, 0, 1, -4), BackgroundColor3 = biome.color, BorderSizePixel = 0, ZIndex = 41 }, s)
	tween(s, 0.25, { Position = UDim2.fromScale(0.5, y) }, Enum.EasingStyle.Quart)
	local txt = label({ Text = (biome.icon or "") .. "  " .. Formulas.Upper(biome.nombre or biome.id) .. "   ·   ZONA " .. index,
		Position = UDim2.fromScale(0.5, y), Size = UDim2.new(0.5, 0, 0, 38), Rotation = -3, TextColor3 = biome.color:Lerp(WHITE, 0.35),
		ZIndex = 42, TextTransparency = 1 }, holder)
	task.delay(0.15, function()
		tween(txt, 0.15, { TextTransparency = 0 })
	end)
	task.delay(1.05, function()
		tween(s, 0.22, { Position = UDim2.fromScale(1.8, y) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		tween(txt, 0.18, { TextTransparency = 1 })
		task.wait(0.25)
		holder:Destroy()
	end)
end

-- Texto pequeño que salta (¡OUCH!, +⭐...) en la parte de arriba, no en medio
local function popText(gui, txt, color, x, y, size)
	local l = label({ Text = txt, TextColor3 = color, Position = UDim2.fromScale(x or 0.5, y or 0.26), Size = UDim2.fromScale(size or 0.14, 0.05),
		Rotation = math.random(-8, 8), ZIndex = 45 }, gui)
	local sc = make("UIScale", { Scale = 1.5 }, l)
	tween(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.45, function()
		tween(l, 0.25, { TextTransparency = 1, Position = l.Position - UDim2.fromScale(0, 0.04) })
		task.wait(0.27)
		l:Destroy()
	end)
end

-- Golpe: solo un borde rojo en los lados de la pantalla (el centro se ve siempre)
local function impactFrame(gui)
	local f = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(255, 40, 40), BackgroundTransparency = 0.45, ZIndex = 44,
		BorderSizePixel = 0 }, gui)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.18, 1),
		NumberSequenceKeypoint.new(0.82, 1), NumberSequenceKeypoint.new(1, 0) }) }, f)
	tween(f, 0.35, { BackgroundTransparency = 1 })
	task.delay(0.36, function()
		f:Destroy()
	end)
end

-- Cambio de zona: destello muy suave solo en los bordes
local function edgeFlash(gui, color)
	local f = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = 0.6, ZIndex = 2, BorderSizePixel = 0 }, gui)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, 1),
		NumberSequenceKeypoint.new(0.85, 1), NumberSequenceKeypoint.new(1, 0) }) }, f)
	tween(f, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.52, function()
		f:Destroy()
	end)
end

-- =====================================================================
-- CARRERA
-- ctx = { gui, mount, setMountCF(cf), startCF, landingStuds, runTime, maxStars, camera, fx = { shake, flash, setTint } }
-- Devuelve { hits, stars, landing (Vector3) }
-- =====================================================================
function Carrera.Run(ctx)
	local gui, mount, camera, fx = ctx.gui, ctx.mount, ctx.camera, ctx.fx
	local startPos = ctx.startCF.Position
	local startZ = startPos.Z
	local endZ = P.InicioZ - ctx.landingStuds
	local total = math.max(10, startZ - endZ)
	local runTime = ctx.runTime
	local v0 = total / runTime
	local anim = mount.anim or "walk4"
	local flyer = anim == "fly" or anim == "float" or mount.fly == true
	local baseY = flyer and 3.5 or 0

	local level = tonumber(ctx.level or Players.LocalPlayer:GetAttribute("NivelJugador")) or 1
	local folder = make("Folder", { Name = "CarreraObstaculos" }, workspace)
	local obstacles, stars, floaters = buildCourse(folder, startZ, endZ, ctx.maxStars or 10, math.floor(os.clock() * 1000) % 100000, level)

	-- 🏟️ Público del estadio (fase B): salta y anima mientras pasas por las gradas
	local crowd, crowdCF, crowdPh = {}, {}, {}
	local estadioF = workspace:FindFirstChild("Estadio", true)
	if estadioF then
		for _, d in ipairs(estadioF:GetDescendants()) do
			if d:IsA("BasePart") and d:GetAttribute("BaseY") and d.Parent and d.Parent.Name == "Publico" then
				table.insert(crowd, d)
				table.insert(crowdCF, d.CFrame)
				table.insert(crowdPh, (d.Position.Z * 0.37) % (math.pi * 2))
			end
		end
	end
	local crowdOn = #crowd > 0
	local function crowdReset()
		if #crowd > 0 then
			workspace:BulkMoveTo(crowd, crowdCF, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	-- Durante la carrera: sin el cartel del nombre encima de la montura y con menos chispas (tapaban la vista)
	local hiddenGuis = {}
	if mount.model then
		for _, d in ipairs(mount.model:GetDescendants()) do
			if d:IsA("BillboardGui") and d.Enabled then
				d.Enabled = false
				table.insert(hiddenGuis, d)
			end
		end
	end
	if mount.wind then
		mount.wind.Rate = 12
	end

	-- Decorado del pasillo (árboles, rocas, cactus...): también hay que esquivarlo
	local pasillo = workspace:FindFirstChild("Pasillo", true)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.RespectCanCollide = true
	local zoneFolders = {}
	if pasillo then
		for _, f in ipairs(pasillo:GetChildren()) do
			if string.sub(f.Name, 1, 4) == "Zona" then
				table.insert(zoneFolders, f)
			end
		end
	end
	overlap.FilterDescendantsInstances = zoneFolders

	-- ---------- HUD de la carrera ----------
	local hud = make("Frame", { Name = "HudCarrera", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 25 }, gui)
	-- (ALPHA 1.3: sin barra de progreso ni bandera: enseñaban dónde iba a acabar la carrera)
	local meters = label({ Text = "0 m", Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(300, 34), ZIndex = 27 }, hud)
	local starL = label({ Text = "⭐ 0", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 20, 0.3, 0), Size = UDim2.fromOffset(160, 40),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 225, 80), ZIndex = 27 }, hud)
	-- 🛡️ Vidas de la montura (Dureza): cada choque quita un corazón; sin corazones te caes
	local maxHits = math.max(1, math.floor(ctx.maxHits or 3))
	local hitL = label({ Text = "", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 20, 0.3, 44), Size = UDim2.fromOffset(260, 34),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 120, 120), ZIndex = 27 }, hud)
	local function drawHearts(h)
		local left = math.max(0, maxHits - h)
		if maxHits <= 8 then
			hitL.Text = string.rep("❤️", left) .. string.rep("🖤", maxHits - left)
		else
			hitL.Text = "❤️ " .. left .. " / " .. maxHits
		end
	end
	drawHearts(0)
	-- ⚡ Velocidad (Agilidad)
	label({ Text = string.format("⚡ x%.2f", ctx.speed or 1), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 20, 0.3, 84),
		Size = UDim2.fromOffset(160, 30), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(120, 240, 200), ZIndex = 27 }, hud)
	local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local d1 = difficulty(level, 1)
	local diffTxt = d1 < 0.2 and "🟢 Carrera fácil" or d1 < 0.5 and "🟡 Carrera media" or d1 < 0.8 and "🟠 Carrera difícil" or "🔴 Carrera experta"
	local hint = label({ Text = diffTxt .. " (nivel " .. level .. ")  ·  " .. (TOUCH and "◀ ▶ esquivar  ·  ⬆ saltar" or "← → / A D esquivar  ·  Espacio saltar"), Font = BODY,
		Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(620, 26), TextTransparency = 0.15, ZIndex = 27 }, hud)
	task.delay(4, function()
		if hint.Parent then
			tween(hint, 0.5, { TextTransparency = 1 })
		end
	end)

	-- ---------- Controles ----------
	local keyL, keyR, touchL, touchR = false, false, false, false
	local jumpQueued = false
	local abandonQueued = false -- Fase B: detener la carrera (tecla X o botón ABANDONAR)
	local function setKey(code, down)
		if down and (code == Enum.KeyCode.X or code == Enum.KeyCode.ButtonB) then
			abandonQueued = true
		elseif code == Enum.KeyCode.A or code == Enum.KeyCode.Left then
			keyL = down
		elseif code == Enum.KeyCode.D or code == Enum.KeyCode.Right then
			keyR = down
		elseif down and (code == Enum.KeyCode.Space or code == Enum.KeyCode.W or code == Enum.KeyCode.Up or code == Enum.KeyCode.ButtonA) then
			jumpQueued = true
		end
	end
	local conns = {}
	table.insert(conns, UserInputService.InputBegan:Connect(function(i)
		setKey(i.KeyCode, true)
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(i)
		setKey(i.KeyCode, false)
	end))
	-- ✖ ABANDONAR: te paras donde estás (como una caída: la criatura será de esta zona, con la misma rareza)
	local quitBtn = make("TextButton", { Name = "Abandonar", Text = TOUCH and "✖ PARAR" or "✖ PARAR (X)", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 96), Size = UDim2.fromOffset(TOUCH and 120 or 150, 40), BackgroundColor3 = rgb(200, 50, 55),
		TextColor3 = WHITE, Font = TITLE, TextScaled = true, AutoButtonColor = true, ZIndex = 30 }, hud)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, quitBtn)
	make("UIStroke", { Color = OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, quitBtn)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, quitBtn)
	quitBtn.Activated:Connect(function()
		abandonQueued = true
	end)
	local stickX = 0
	table.insert(conns, UserInputService.InputChanged:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.Thumbstick1 then
			stickX = math.abs(i.Position.X) > 0.2 and i.Position.X or 0
		end
	end))
	if UserInputService.TouchEnabled then
		local function tbtn(txt, pos, onDown, onUp)
			local b = make("TextButton", { Text = txt, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(96, 96),
				BackgroundColor3 = rgb(25, 22, 45), BackgroundTransparency = 0.25, TextColor3 = WHITE, Font = TITLE, TextScaled = true,
				AutoButtonColor = false, ZIndex = 30 }, hud)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
			make("UIStroke", { Color = WHITE, Thickness = 3, Transparency = 0.4 }, b)
			b.InputBegan:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
					onDown()
				end
			end)
			b.InputEnded:Connect(function(i)
				if (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) and onUp then
					onUp()
				end
			end)
		end
		tbtn("◀", UDim2.new(0, 80, 1, -110), function() touchL = true end, function() touchL = false end)
		tbtn("▶", UDim2.new(0, 190, 1, -110), function() touchR = true end, function() touchR = false end)
		tbtn("⬆", UDim2.new(1, -100, 1, -110), function() jumpQueued = true end)
	end

	-- ---------- Estado ----------
	local x, y, z = startPos.X, baseY, startZ
	local vx, vy = 0, 0
	local grounded = true
	local airJumps = flyer and 1 or 0
	local speedMul = 1.7 -- arrancas con un empujón
	local invuln = 0
	local hits, got = 0, 0
	local lastZone = nil
	local t0 = os.clock()
	local camCF = camera.CFrame
	local fov0 = camera.FieldOfView
	local bobT = 0
	local hitBox = Vector3.new(2.6, 3, 3)

	local crashed = false
	local abandoned = false
	-- 17.11 VFX: escudo de resistencia, estrellas y KO (ReplicatedStorage.Modules.VFXJuego). Si falla, la carrera sigue.
	local okJ, VFXJuego = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("VFXJuego"))
	end)
	local function vfx(fn, ...)
		if okJ and VFXJuego and VFXJuego[fn] then
			pcall(VFXJuego[fn], ...)
		end
	end
	local function onHit(where)
		if crashed then
			return
		end
		hits += 1
		if ctx.onHit then
			task.spawn(ctx.onHit, hits, maxHits)
		end
		invuln = 0.9
		speedMul = 0.45
		drawHearts(hits)
		local sc = hitL:FindFirstChildOfClass("UIScale") or make("UIScale", {}, hitL)
		sc.Scale = 1.4
		tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		if hits >= maxHits then
			crashed = true
		end
		fx.shake(1.8, 0.35)
		vfx("Golpe", Vector3.new(x, y + 3, z), maxHits - hits, maxHits)
		impactFrame(gui)
		popText(gui, ({ "¡OUCH!", "¡PUM!", "¡CRASH!", "¡AY!" })[math.random(1, 4)], rgb(255, 90, 90), 0.5 + (math.random() - 0.5) * 0.2, 0.31, 0.14)
		-- rebote hacia el centro
		vx = (x > CX and -1 or 1) * 30
		if where then
			local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(where) }, workspace)
			local e = make("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 0, Lifetime = NumberRange.new(0.3, 0.6),
				Speed = NumberRange.new(20, 35), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(1.2, 0),
				Color = ColorSequence.new(rgb(255, 240, 150), rgb(255, 90, 40)), LightEmission = 1 }, p)
			e:Emit(16)
			task.delay(1, function()
				p:Destroy()
			end)
		end
	end

	local function shatter(o)
		local parts = {}
		if o.parts then
			for _, pp in ipairs(o.parts) do
				table.insert(parts, pp[1])
			end
		elseif o.model:IsA("BasePart") then
			parts = { o.model }
		else
			parts = o.model:GetChildren()
		end
		for _, p in ipairs(parts) do
			if p:IsA("BasePart") and math.abs(p.Position.X - x) < 14 then
				p.Anchored = false
				p.AssemblyLinearVelocity = Vector3.new((p.Position.X - x) * 2, 25 + math.random() * 15, -30 - math.random() * 20)
				p.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, math.random() * 10)
				task.delay(1.2, function()
					p:Destroy()
				end)
			end
		end
	end

	local done = false
	local finalPos
	local stepConn
	stepConn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 1 / 20)
		if abandonQueued and not crashed then
			crashed, abandoned = true, true
		end
		if crashed then
			-- ¡KO! Sin corazones (o has parado): la montura derrapa, da una vuelta y se para donde está
			stepConn:Disconnect()
			if crowdOn then
				crowdOn = false
				crowdReset()
			end
			finalPos = Vector3.new(math.clamp(x, CX - 28, CX + 28), 0, z - 6)
			popText(gui, abandoned and "🏳️ ¡CARRERA PARADA!" or "¡KO! 💫", rgb(255, 80, 80), 0.5, 0.42, 0.2)
			if not abandoned then
				vfx("KO", Vector3.new(x, y, z))
			end
			fx.shake(3, 0.5)
			fx.flash(rgb(255, 80, 80), 0.3)
			local from = CFrame.new(x, y, z)
			local t1 = os.clock()
			while os.clock() - t1 < 0.7 do
				local a = (os.clock() - t1) / 0.7
				local e = 1 - (1 - a) ^ 3
				ctx.setMountCF(from * CFrame.new(0, math.sin(a * math.pi) * 3, -6 * e) * CFrame.Angles(0, e * math.pi * 2, math.sin(a * math.pi) * 0.6))
				camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(from.Position + Vector3.new(10, 9, 18), from.Position + Vector3.new(0, 2, -6)), 0.12)
				task.wait()
			end
			done = true
			return
		end
		local t = os.clock() - t0
		-- Velocidad: se recupera del choque y, si vas muy tarde, acelera para llegar a tiempo
		speedMul += (1 - speedMul) * math.min(1, dt * 1.6)
		local late = t > runTime * 1.15
		local v = v0 * (late and math.max(speedMul, 1.8) or speedMul)
		z -= v * dt
		-- Lateral
		local input = ((keyR or touchR) and 1 or 0) - ((keyL or touchL) and 1 or 0)
		if input == 0 then
			input = stickX
		end
		vx += (input * 46 - vx) * math.min(1, dt * 7)
		x = math.clamp(x + vx * dt, CX - HALF + 5, CX + HALF - 5)
		-- Salto (los voladores tienen doble salto y planean)
		if jumpQueued then
			jumpQueued = false
			if grounded then
				vy, grounded = flyer and 34 or 40, false
				if ctx.onJump then
					task.spawn(ctx.onJump)
				end
			elseif airJumps > 0 then
				airJumps -= 1
				vy = 30
			end
		end
		if not grounded then
			vy -= (flyer and 55 or 95) * dt
			y += vy * dt
			if y <= baseY then
				y, vy, grounded = baseY, 0, true
				airJumps = flyer and 1 or 0
				fx.shake(0.35, 0.12)
			end
		end
		-- Forma de correr de cada criatura (sobre la animación de patas de PetAnimator)
		bobT += dt * (v / 12)
		local bob, roll, pitch, yaw = 0, 0, 0, 0
		if grounded then
			if anim == "hop" then
				bob = math.abs(math.sin(bobT * 1.6)) * 2.4
				pitch = -math.cos(bobT * 3.2) * 0.08
			elseif anim == "waddle" then
				roll = math.sin(bobT * 2) * 0.16
				bob = math.abs(math.sin(bobT * 2)) * 0.4
			elseif anim == "biped" then
				bob = math.abs(math.sin(bobT * 2.2)) * 0.8
				yaw = math.sin(bobT * 2.2) * 0.05
			elseif anim == "crawl" then
				yaw = math.sin(bobT * 3) * 0.12
				bob = math.abs(math.sin(bobT * 6)) * 0.15
			elseif anim == "fly" or anim == "float" then
				bob = math.sin(bobT * 0.8) * 1.2
				roll = math.sin(bobT * 0.5) * 0.1
			else -- walk4: galope
				bob = math.abs(math.sin(bobT * 1.4)) * 1.2
				pitch = math.sin(bobT * 2.8) * 0.07
			end
		else
			pitch = math.clamp(-vy * 0.012, -0.35, 0.35)
		end
		roll += -vx * 0.006
		local pos = Vector3.new(x, y + bob, z)
		ctx.setMountCF(CFrame.new(pos) * CFrame.Angles(0, yaw - vx * 0.004, 0) * CFrame.Angles(-pitch, 0, roll))
		mount.flapSpeed = grounded and 14 or 18

		-- Choques: obstáculos generados
		invuln = math.max(0, invuln - dt)
		local me = Vector3.new(x, y + 3, z)
		for _, o in ipairs(obstacles) do
			if o.move and not o.hit then
				local c, rot = o.move(t)
				o.c = c
				if o.parts then
					for _, pp in ipairs(o.parts) do
						pp[1].CFrame = CFrame.new(c) * rot * pp[2]
					end
				else
					o.model.CFrame = CFrame.new(c) * rot
				end
			end
			if not o.hit and invuln <= 0 and math.abs(o.c.Z - z) < 6 then
				local d = me - o.c
				if math.abs(d.X) < o.h.X + hitBox.X and math.abs(d.Y) < o.h.Y + hitBox.Y and math.abs(d.Z) < o.h.Z + hitBox.Z then
					o.hit = true
					onHit(o.c)
					shatter(o)
				end
			end
		end
		-- Choques: decorado del pasillo (árboles, rocas...). Con poca dificultad no estorba:
		-- lo pequeño (arbustos, rocas, setas...) solo choca desde dificultad 0.35 y lo grande (troncos, columnas...) desde 0.1
		local _, ziNow = zoneAt(math.min(z, P.InicioZ))
		local dNow = difficulty(level, ziNow)
		if invuln <= 0 and #zoneFolders > 0 and dNow >= 0.1 then
			local touching = workspace:GetPartBoundsInBox(CFrame.new(me), hitBox * 2, overlap)
			for _, p in ipairs(touching) do
				if p.Name ~= "Suelo" and p.Name ~= "TorrePuerta" and p.Size.Y > 1.2 and (dNow >= 0.35 or not SMALL_DECOR[p.Name]) then
					onHit(me)
					break
				end
			end
		end
		-- Estrellas
		for _, s in ipairs(stars) do
			if not s.taken then
				s.part.CFrame = CFrame.new(s.pos + Vector3.new(0, math.sin(t * 4 + s.pos.Z) * 0.5, 0)) * CFrame.Angles(0, t * 3, 0)
				if (s.pos - me).Magnitude < 6.5 then
					s.taken = true
					got += 1
					starL.Text = "⭐ " .. got
					local sc = starL:FindFirstChildOfClass("UIScale") or make("UIScale", {}, starL)
					sc.Scale = 1.5
					tween(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
					popText(gui, "+⭐", rgb(255, 225, 80), 0.13, 0.25, 0.08)
					vfx("Estrella", s.pos)
					tween(s.part, 0.25, { Size = Vector3.one * 0.1, CFrame = CFrame.new(me + Vector3.new(0, 6, 0)) })
					task.delay(0.3, function()
						s.part:Destroy()
					end)
				end
			end
		end
		-- Público: saltitos mientras estás en el tramo de gradas
		if crowdOn then
			if z > -340 then
				local cfs = table.create(#crowd)
				for i, p in ipairs(crowd) do
					local hop = math.max(0, math.sin(t * 9 + crowdPh[i])) * 0.9
					cfs[i] = crowdCF[i] + Vector3.new(0, hop, 0)
				end
				workspace:BulkMoveTo(crowd, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			else
				crowdOn = false
				crowdReset()
			end
		end
		-- Adornos flotantes que se mecen
		for _, f in ipairs(floaters) do
			if math.abs(f.part.Position.Z - z) < 160 then
				local p = f.part.Position
				f.part.CFrame = CFrame.new(p.X, f.y + math.sin(t * 1.5 + f.ph) * 0.3, p.Z)
			end
		end
		-- HUD
		local frac = math.clamp((startZ - z) / total, 0, 1)
		meters.Text = "🚀 " .. Formulas.Abbrev((ctx.height or 0) * frac) .. " m"
		-- Zona
		if z < P.InicioZ then
			local b, zi = zoneAt(z)
			if zi ~= lastZone then
				lastZone = zi
				zoneSlash(gui, b, zi)
				fx.setTint(b.id, 0.5)
				edgeFlash(gui, b.color)
			end
		end
		-- Cámara de persecución: detrás y un poco por encima, se inclina con los giros; FOV según velocidad
		local camPos = Vector3.new(CX + (x - CX) * 0.75, y + 13, z + 28)
		local wanted = CFrame.lookAt(camPos, Vector3.new(x, y + 4, z - 45)) * CFrame.Angles(0, 0, -vx * 0.002)
		camCF = camCF:Lerp(wanted, math.min(1, dt * 8))
		camera.CFrame = camCF
		camera.FieldOfView = camera.FieldOfView + ((74 + math.clamp(v / v0, 0, 2) * 6) - camera.FieldOfView) * math.min(1, dt * 4)
		if z <= endZ then
			done = true
			finalPos = Vector3.new(math.clamp(x, CX - 28, CX + 28), 0, endZ)
			stepConn:Disconnect()
			if crowdOn then
				crowdOn = false
				crowdReset()
			end
			popText(gui, "✨ ¡GRAN CARRERA!", rgb(255, 225, 80), 0.5, 0.38, 0.16)
		end
	end)

	while not done do
		task.wait()
	end
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
	hud:Destroy()
	for _, g in ipairs(hiddenGuis) do
		if g.Parent then
			g.Enabled = true
		end
	end
	task.delay(1.5, function()
		folder:Destroy()
	end)
	tween(camera, 0.4, { FieldOfView = fov0 })
	local _, ziEnd = zoneAt(math.min(z, P.InicioZ))
	-- Fase B: el botón JUGAR muestra cómo acabó (FINALIZADO o CANCELADO)
	Players.LocalPlayer:SetAttribute("UltimaCarrera", abandoned and "parada" or crashed and "ko" or "meta")
	return { hits = hits, stars = got, landing = finalPos, lastX = x, crashed = crashed, abandoned = abandoned,
		frac = math.clamp((startZ - z) / total, 0, 1), zoneIndex = ziEnd }
end

return Carrera
