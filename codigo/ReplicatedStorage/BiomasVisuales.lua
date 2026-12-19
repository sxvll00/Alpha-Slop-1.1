-- ModuleScript: ReplicatedStorage/BiomasVisuales  (ALPHA 1.3)
-- Cómo se ve cada bioma en la pantalla del jugador que lo elige en la ventana "Biomas". Solo datos y maquetas de adorno:
--   BiomasCliente -> muros, vegetación, suelo y adornos      Ambiente -> cielo, luz y clima
-- Nada de esto sale del cliente ni cambia colisiones, parcelas, posiciones o progreso.
--
-- Campos: oscuro/medio/claro = colores del muro { color, material }, remate = lo que hoy es nieve encima de los muros,
-- acento = ventanas y cristales, hoja = copas y setos, suelo = color del terreno,
-- alto = adorno de torre, medioP = adorno encima del muro y vegetación del lobby, pie = adorno junto al muro,
-- aire/bruma/tinte/nube/sat/luz/hora = cielo y luz, clima = partículas.
local BV = {}
local rgb = Color3.fromRGB
local M = Enum.Material
local N, SP = M.Neon, M.SmoothPlastic

-- ===================== MAQUETAS =====================
-- Pieza: { forma, tamaño, posición, color, material, giro (grados), transparencia }.  B caja, E bola, C cilindro vertical,
-- H cilindro tumbado (eje hacia -Z), W cuña. El origen está en el suelo y -Z mira al jugador.
local V = Vector3.new
local function B(s, p, c, m, r, t) return { "B", s, p, c, m, r, t } end
local function E(d, p, c, m, t) return { "E", V(d, d, d), p, c, m, nil, t } end
local function C(h, d, p, c, m, r, t) return { "C", V(h, d, d), p, c, m, r, t } end
local function H(g, d, p, c, m, r, t) return { "H", V(g, d, d), p, c, m, r, t } end
local function W(s, p, c, m, r) return { "W", s, p, c, m, r } end

local function arbol(tronco, hoja, hoja2)
	return { C(5, 1.2, V(0, 2.5, 0), tronco, M.Wood), E(5, V(0, 6.4, 0), hoja, M.LeafyGrass), E(3.6, V(1.5, 5.2, 0.6), hoja2 or hoja, M.LeafyGrass),
		E(3.4, V(-1.4, 5.6, -0.6), hoja2 or hoja, M.LeafyGrass) }
end
local function seco(tronco)
	return { C(6, 1, V(0, 3, 0), tronco, M.Wood), B(V(0.5, 3.6, 0.5), V(1.2, 6, 0), tronco, M.Wood, V(0, 0, -38)), B(V(0.5, 3.2, 0.5), V(-1.1, 5.4, 0), tronco, M.Wood, V(0, 0, 42)),
		B(V(0.4, 2.4, 0.4), V(0.2, 6.8, 0.6), tronco, M.Wood, V(24, 0, 0)) }
end
local function palmera(hoja)
	local t = { C(4, 1, V(0, 2, 0), rgb(150, 110, 70), M.Wood), C(4, 0.8, V(0.5, 5.6, 0), rgb(160, 120, 78), M.Wood, V(0, 0, -14)) }
	for k = 0, 4 do
		local a = math.rad(k * 72)
		table.insert(t, B(V(1, 0.25, 3.6), V(1 + math.sin(a) * 1.5, 7.2, math.cos(a) * 1.5), hoja, M.LeafyGrass, V(22, k * 72, 0)))
	end
	return t
end
local function seta(pie, gorro, punto, mat)
	return { C(3.4, 1.4, V(0, 1.7, 0), pie, SP), C(1, 5.4, V(0, 3.7, 0), gorro, mat or SP), C(0.9, 4, V(0, 4.6, 0), gorro, mat or SP), C(0.7, 2.2, V(0, 5.3, 0), gorro, mat or SP),
		E(0.9, V(1.5, 4.9, -1), punto, SP), E(0.8, V(-1.2, 4.9, -1.2), punto, SP), E(0.7, V(0.2, 5.6, -0.5), punto, SP) }
end
local function cristal(c, c2, mat)
	mat = mat or M.Glass
	return { B(V(1.8, 7, 1.8), V(0, 3.3, 0), c, mat, V(4, 45, 4), 0.1), B(V(1.3, 4.6, 1.3), V(1.6, 2, 0.2), c2, mat, V(0, 30, -24), 0.1),
		B(V(1.2, 3.8, 1.2), V(-1.5, 1.7, -0.3), c2, mat, V(0, 60, 26), 0.1), B(V(0.5, 7.4, 0.5), V(0, 3.4, 0), c2, N, V(4, 45, 4)) }
end
local function roca(c, mat, c2)
	return { B(V(4, 3, 3.4), V(0, 1.2, 0), c, mat, V(8, 24, 6)), B(V(2.6, 4.4, 2.4), V(-0.8, 1.9, 0.3), c, mat, V(-6, 50, 10)), B(V(1.8, 1.6, 1.8), V(1.8, 0.7, -0.9), c2 or c, mat, V(0, 12, 14)) }
end
local function cactus()
	local v = rgb(70, 140, 80)
	return { C(6.4, 1.6, V(0, 3.2, 0), v, M.Grass), C(1.6, 0.9, V(1.4, 3.2, 0), v, M.Grass, V(0, 0, 90)), C(2.4, 0.9, V(2, 4.2, 0), v, M.Grass), C(1.6, 0.9, V(-1.4, 2.4, 0), v, M.Grass, V(0, 0, 90)),
		C(1.8, 0.9, V(-2, 3.2, 0), v, M.Grass), E(0.9, V(0, 6.6, 0), rgb(255, 120, 170), SP) }
end
local function antorcha(base, llama, mat)
	return { C(5, 0.8, V(0, 2.5, 0), base, mat or M.Wood), C(0.7, 2, V(0, 5.2, 0), base, mat or M.Metal), E(1.7, V(0, 6.2, 0), llama, N, 0.1), E(1, V(0, 7.2, 0), llama:Lerp(rgb(255, 255, 255), 0.5), N, 0.15) }
end
local function bandera(palo, tela, dibujo)
	return { C(10, 0.5, V(0, 5, 0), palo, M.Wood), B(V(4.6, 3, 0.2), V(2.4, 8.2, 0), tela, M.Fabric), E(1.3, V(2.4, 8.4, 0), dibujo, SP), B(V(1.9, 0.3, 0.4), V(2.4, 7.3, 0), dibujo, SP, V(0, 0, 18)),
		E(0.9, V(0, 10.2, 0), dibujo, SP) }
end
local function columna(c, oro, extra)
	local t = { B(V(3, 0.8, 3), V(0, 0.4, 0), c, M.Marble), C(6.4, 1.9, V(0, 4, 0), c, M.Marble), B(V(3, 0.8, 3), V(0, 7.6, 0), c, M.Marble), B(V(3.3, 0.3, 3.3), V(0, 8.1, 0), oro, M.Metal) }
	for _, x in ipairs(extra or {}) do
		table.insert(t, x)
	end
	return t
end
local function barril(c, aro)
	return { C(3, 2.4, V(-0.9, 1.5, 0), c, M.WoodPlanks), C(0.3, 2.6, V(-0.9, 0.8, 0), aro, M.Metal), C(0.3, 2.6, V(-0.9, 2.3, 0), aro, M.Metal), B(V(2.2, 2.2, 2.2), V(1.6, 1.1, 0.2), c, M.WoodPlanks, V(0, 18, 0)) }
end
local function lapida(c, brillo)
	return { B(V(2.4, 3, 0.7), V(0, 1.5, 0), c, M.Slate), H(0.7, 2.4, V(0, 3, 0), c, M.Slate), B(V(0.3, 1.5, 0.2), V(0, 2.5, -0.38), brillo, N), B(V(1, 0.3, 0.2), V(0, 2.7, -0.38), brillo, N),
		B(V(3.4, 0.5, 2.4), V(0, 0.2, -0.6), rgb(80, 62, 48), M.Ground) }
end
local function calabaza(c, luz)
	return { E(2.6, V(0, 1.2, 0), c, SP), E(2.2, V(0.8, 1.1, 0), c, SP), E(2.2, V(-0.8, 1.1, 0), c, SP), C(0.8, 0.4, V(0, 2.7, 0), rgb(70, 110, 50), M.Wood), B(V(0.4, 0.4, 0.3), V(-0.5, 1.5, -1.2), luz, N, V(0, 0, 45)),
		B(V(0.4, 0.4, 0.3), V(0.5, 1.5, -1.2), luz, N, V(0, 0, 45)), B(V(1.2, 0.3, 0.3), V(0, 0.8, -1.2), luz, N) }
end
local function piruleta(c, c2)
	return { C(5.4, 0.5, V(0, 2.7, 0), rgb(255, 255, 255), SP), H(0.9, 4.4, V(0, 6.8, 0), c, SP), H(1, 3, V(0, 6.8, 0), c2, SP), H(1.1, 1.6, V(0, 6.8, 0), c, SP) }
end
local function baston()
	local t = {}
	for k = 0, 5 do
		table.insert(t, C(1.1, 0.9, V(0, 0.55 + k * 1.1, 0), k % 2 == 0 and rgb(235, 50, 70) or rgb(255, 255, 255), SP))
	end
	table.insert(t, C(1.2, 0.9, V(0.45, 6.9, 0), rgb(235, 50, 70), SP, V(0, 0, -50)))
	table.insert(t, C(1.2, 0.9, V(1.3, 6.9, 0), rgb(255, 255, 255), SP, V(0, 0, -130)))
	return t
end
local function coral(c, c2)
	return { B(V(0.9, 5, 0.9), V(0, 2.5, 0), c, SP, V(0, 20, 4)), B(V(0.7, 3.2, 0.7), V(1.3, 3.6, 0), c, SP, V(0, 0, -36)), B(V(0.7, 2.8, 0.7), V(-1.2, 3, 0), c, SP, V(0, 0, 40)), E(1.2, V(0, 5.2, 0), c2, N, 0.1),
		E(1, V(2.3, 4.9, 0), c2, N, 0.1), E(1, V(-2.1, 4.1, 0), c2, N, 0.1), E(2, V(0.8, 0.5, -0.9), c2, SP) }
end
local function alga(c)
	local t = {}
	for k = 0, 4 do
		local s = (k % 2 == 0) and 1 or -1
		table.insert(t, B(V(1.1, 2, 0.3), V(s * 0.3, 1 + k * 1.7, 0), c, M.Grass, V(0, 0, -s * 18)))
	end
	table.insert(t, E(1.8, V(1.2, 0.4, -0.5), rgb(120, 130, 150), M.Slate))
	return t
end
local function antena(metal, luz)
	return { B(V(3, 1, 3), V(0, 0.5, 0), metal, M.DiamondPlate), C(7, 0.7, V(0, 4.4, 0), metal, M.Metal), B(V(3.4, 0.3, 0.3), V(0, 5.6, 0), metal, M.Metal), B(V(2.2, 0.3, 0.3), V(0, 6.8, 0), metal, M.Metal), E(1.2, V(0, 8.4, 0), luz, N),
		E(0.5, V(1.7, 5.9, 0), luz, N), E(0.5, V(-1.7, 5.9, 0), luz, N) }
end
local function engranaje(metal, luz)
	local t = { H(0.8, 3.6, V(0, 2.8, 0), metal, M.Metal), H(1, 1.3, V(0, 2.8, 0), luz, N) }
	for k = 0, 2 do
		table.insert(t, B(V(5, 0.9, 0.7), V(0, 2.8, 0), metal, M.Metal, V(0, 0, k * 60)))
	end
	table.insert(t, B(V(2, 1.4, 1.6), V(0, 0.6, 0.2), metal, M.DiamondPlate))
	return t
end
local function planeta(c, aro, pie)
	return { C(2.4, 0.6, V(0, 1.2, 0), pie, N, nil, 0.4), E(4, V(0, 5, 0), c, M.Marble), C(0.2, 6.6, V(0, 5, 0), aro, N, V(0, 0, 22), 0.45), E(1, V(2.8, 7, -0.5), aro, SP) }
end
local function estrella(c)
	local t = { E(1.2, V(0, 4, 0), c, N) }
	for k = 0, 3 do
		table.insert(t, B(V(0.4, 4.4, 0.4), V(0, 4, 0), c, N, V(0, 0, k * 45)))
	end
	table.insert(t, C(1.8, 0.3, V(0, 0.9, 0), c, N, nil, 0.5))
	return t
end
local function torii(c, tapa)
	return { C(6.6, 0.8, V(-2.2, 3.3, 0), c, M.Wood), C(6.6, 0.8, V(2.2, 3.3, 0), c, M.Wood), B(V(5.4, 0.6, 0.6), V(0, 5, 0), c, M.Wood), B(V(7, 0.8, 1), V(0, 6.8, 0), c, M.Wood), B(V(7.6, 0.5, 1.4), V(0, 7.4, 0), tapa, M.Slate) }
end
local function farolPiedra(c, luz)
	return { B(V(2, 0.8, 2), V(0, 0.4, 0), c, M.Slate), C(2.4, 0.9, V(0, 2, 0), c, M.Slate), B(V(1.8, 1.5, 1.8), V(0, 3.9, 0), luz, N, nil, 0.1), B(V(2.8, 0.6, 2.8), V(0, 4.9, 0), c, M.Slate), B(V(1.4, 0.6, 1.4), V(0, 5.4, 0), c, M.Slate) }
end
local function rueda(c)
	local t = { H(0.5, 4.4, V(0, 2.3, 0), c, M.Wood), H(0.6, 3.4, V(0, 2.3, 0), rgb(215, 175, 120), M.Sand) }
	for k = 0, 2 do
		table.insert(t, B(V(4, 0.35, 0.75 + k * 0.02), V(0, 2.3, 0), c, M.Wood, V(0, 0, k * 60)))
	end
	return t
end
local function costillas(c)
	local t = { H(6.5, 0.8, V(0, 4.4, 0), c, M.Limestone) }
	for _, z in ipairs({ -2, 0, 2 }) do
		for _, s in ipairs({ -1, 1 }) do
			table.insert(t, B(V(0.5, 4.6, 0.5), V(s * 1.1, 2.3, z), c, M.Limestone, V(0, 0, s * 24)))
		end
	end
	return t
end
local function huevos(c, mancha)
	return { E(2.6, V(0, 1.2, 0), c, SP), E(2, V(0, 2.3, 0), c, SP), E(2, V(2, 0.9, 0.3), c, SP), E(0.8, V(0.5, 1.7, -1), mancha, SP), E(0.7, V(-0.6, 1, -1.1), mancha, SP), C(0.6, 5, V(0.6, 0.2, 0), rgb(120, 90, 55), M.Grass) }
end
local function nube(c, luz)
	return { E(3.4, V(0, 4.4, 0), c, SP, 0.1), E(2.6, V(1.9, 4, 0), c, SP, 0.1), E(2.6, V(-1.9, 4, 0), c, SP, 0.1), E(2, V(0.8, 5.6, 0.2), c, SP, 0.1), B(V(0.3, 2, 0.3), V(0, 2, 0), luz, N, nil, 0.4) }
end
local function cubos(a, b, c)
	return { B(V(2.6, 2.6, 2.6), V(-1.1, 1.3, 0), a, SP, V(0, 12, 0)), B(V(2.4, 2.4, 2.4), V(1.6, 1.2, 0.3), b, SP, V(0, -18, 0)), B(V(2.2, 2.2, 2.2), V(0, 3.7, 0), c, SP, V(0, 30, 0)), E(1.4, V(0, 5.4, 0), a, SP) }
end
local function soldado()
	local r, a = rgb(220, 50, 50), rgb(40, 60, 150)
	return { B(V(1, 2.4, 1), V(-0.6, 1.2, 0), a, SP), B(V(1, 2.4, 1), V(0.6, 1.2, 0), a, SP), B(V(2.4, 2.6, 1.4), V(0, 3.7, 0), r, SP), E(1.6, V(0, 5.8, 0), rgb(250, 205, 165), SP), C(1.8, 1.5, V(0, 7.2, 0), rgb(30, 30, 40), SP),
		B(V(0.4, 2.2, 0.2), V(0, 3.8, -0.75), rgb(255, 210, 70), SP) }
end
local function arco(colores)
	local t = {}
	for j, c in ipairs(colores) do
		local r = 4.6 - j * 0.7
		for k = 0, 4 do
			local g = 18 + k * 36
			local a = math.rad(g)
			table.insert(t, B(V(0.7, r * 0.68, 0.8), V(math.cos(a) * r, math.sin(a) * r, 0), c, SP, V(0, 0, g)))
		end
	end
	return t
end
local function agujero()
	return { E(3.4, V(0, 4.6, 0), rgb(4, 2, 8), SP), C(0.15, 7, V(0, 4.6, 0), rgb(190, 110, 255), N, V(0, 0, 18), 0.35), C(0.2, 5, V(0, 4.6, 0), rgb(255, 170, 90), N, V(0, 0, 18), 0.3), B(V(0.4, 2.6, 0.4), V(0, 1.3, 0), rgb(140, 70, 230), N, nil, 0.5) }
end
local function flor(petalo, centro)
	local t = { C(3, 0.35, V(0, 1.5, 0), rgb(70, 150, 70), M.Grass), E(1, V(0, 3.4, -0.2), centro, SP) }
	for k = 0, 4 do
		local a = math.rad(k * 72)
		table.insert(t, E(1.1, V(math.cos(a) * 0.95, 3.4 + math.sin(a) * 0.95, 0), petalo, SP))
	end
	return t
end
local function rayo(c)
	return { B(V(1.2, 3.2, 0.5), V(0.5, 6.6, 0), c, N, V(0, 0, -22)), B(V(2.4, 0.8, 0.5), V(0, 5, 0), c, N, V(0, 0, 12)), B(V(1, 3.4, 0.5), V(-0.4, 3.2, 0), c, N, V(0, 0, -22)), B(V(2.4, 1.6, 2.4), V(-0.6, 0.8, 0), rgb(245, 240, 228), M.Marble) }
end

-- ===================== CLIMA =====================
local HUMO, BRILLO = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/sparkles_main.dds"
local function lluvia(c)
	return { cantidad = 1.5, alto = 34, color = c, tam = { 0.5, 0.5 }, vel = { 60, 75 }, vida = { 0.8, 1 }, acel = V(0, -20, 0), tex = BRILLO, emision = 0.2, transp = 0.45, estira = 2.4, lluvia = true }
end
local function cae(c, tam, n, emision)
	return { cantidad = n or 0.35, alto = 36, color = c, tam = { tam, tam * 0.8 }, vel = { 4, 7 }, vida = { 7, 9 }, acel = V(1.6, -0.4, 0.6), tex = BRILLO, emision = emision or 0, transp = 0.1 }
end
local function sube(c, tam, n)
	return { cantidad = n or 0.35, alto = -12, arriba = true, color = c, tam = { tam, tam * 0.3 }, vel = { 3, 7 }, vida = { 5, 8 }, acel = V(0.6, 0.8, 0.3), tex = BRILLO, emision = 1, transp = 0.1 }
end
local function polvo(c, tam, n, viento)
	return { cantidad = n or 0.1, alto = 4, color = c, tam = { tam, tam * 1.5 }, vel = { 1, 3 }, vida = { 5, 7 }, acel = V(viento or 4, 0, 1), tex = HUMO, emision = 0, transp = 0.86 }
end

-- ===================== BIOMAS =====================
local A, G = M.Slate, M.Grass
BV.Biomas = {
	Prado = { oscuro = { rgb(128, 108, 84), M.Cobblestone }, medio = { rgb(150, 130, 100), M.Brick }, claro = { rgb(206, 190, 154), M.Limestone }, remate = { rgb(98, 178, 74), G }, acento = rgb(255, 222, 120),
		hoja = rgb(92, 172, 72), suelo = rgb(112, 178, 84),
		alto = bandera(rgb(140, 100, 64), rgb(110, 200, 80), rgb(255, 236, 120)), medioP = arbol(rgb(120, 82, 52), rgb(92, 172, 72), rgb(122, 196, 84)), pie = flor(rgb(255, 150, 190), rgb(255, 214, 80)),
		aire = rgb(190, 225, 255), bruma = 0, tinte = rgb(255, 252, 240), nube = rgb(255, 255, 255), sat = 0.14, luz = 1.04, clima = cae(rgb(255, 190, 214), 0.28, 0.14) },
	Selva = { oscuro = { rgb(74, 84, 58), M.Cobblestone }, medio = { rgb(94, 104, 70), M.Rock }, claro = { rgb(132, 142, 96), M.Limestone }, remate = { rgb(46, 122, 50), M.LeafyGrass }, acento = rgb(255, 180, 60),
		hoja = rgb(38, 128, 52), suelo = rgb(66, 118, 52),
		alto = palmera(rgb(48, 150, 60)), medioP = arbol(rgb(94, 66, 42), rgb(32, 112, 46), rgb(54, 146, 58)), pie = palmera(rgb(60, 160, 66)),
		aire = rgb(168, 210, 170), bruma = 1.4, tinte = rgb(232, 250, 226), nube = rgb(215, 228, 214), sat = 0.16, luz = 0.9, clima = lluvia(rgb(190, 225, 235)) },
	Desierto = { oscuro = { rgb(186, 132, 78), M.Sandstone }, medio = { rgb(210, 160, 98), M.Sandstone }, claro = { rgb(240, 208, 146), M.Limestone }, remate = { rgb(240, 212, 150), M.Sand }, acento = rgb(64, 190, 200),
		hoja = rgb(142, 150, 74), suelo = rgb(232, 200, 136),
		alto = { B(V(5.6, 1.6, 5.6), V(0, 0.8, 0), rgb(226, 182, 112), M.Sandstone), B(V(4, 1.6, 4), V(0, 2.4, 0), rgb(210, 160, 98), M.Sandstone), B(V(2.4, 1.6, 2.4), V(0, 4, 0), rgb(226, 182, 112), M.Sandstone),
			B(V(1, 1.4, 1), V(0, 5.4, 0), rgb(255, 208, 80), M.Metal) },
		medioP = cactus(), pie = roca(rgb(206, 154, 92), M.Sandstone, rgb(232, 190, 124)),
		aire = rgb(245, 216, 166), bruma = 1.8, tinte = rgb(255, 244, 222), nube = rgb(255, 240, 214), sat = 0.06, luz = 1.12, clima = polvo(rgb(236, 202, 140), 7, 0.1, 9) },
	Tundra = { nieve = true }, -- el mapa tal y como está hecho: muralla de hielo, nieve y pinos
	Volcan = { oscuro = { rgb(36, 30, 32), M.Basalt }, medio = { rgb(56, 46, 48), M.Basalt }, claro = { rgb(92, 70, 66), M.CrackedLava }, remate = { rgb(255, 104, 30), M.CrackedLava }, acento = rgb(255, 120, 30),
		hoja = rgb(74, 56, 50), suelo = rgb(72, 60, 60),
		alto = { C(2, 6, V(0, 1, 0), rgb(48, 40, 42), M.Basalt), C(2, 4.4, V(0, 3, 0), rgb(58, 46, 46), M.Basalt), C(1.6, 3, V(0, 4.8, 0), rgb(70, 52, 50), M.Basalt), C(0.5, 2.2, V(0, 5.6, 0), rgb(255, 130, 40), N),
			E(1.4, V(0, 6.8, 0), rgb(255, 190, 70), N, 0.2) },
		medioP = seco(rgb(44, 34, 34)), pie = roca(rgb(44, 36, 38), M.Basalt, rgb(255, 96, 24)),
		aire = rgb(150, 84, 70), bruma = 2.4, tinte = rgb(255, 226, 208), nube = rgb(110, 80, 78), sat = 0.04, luz = 0.72, clima = sube(rgb(255, 140, 50), 0.4, 0.4) },
	Piratas = { oscuro = { rgb(104, 68, 42), M.WoodPlanks }, medio = { rgb(132, 90, 56), M.Wood }, claro = { rgb(186, 140, 90), M.WoodPlanks }, remate = { rgb(240, 216, 160), M.Sand }, acento = rgb(255, 200, 70),
		hoja = rgb(72, 160, 80), suelo = rgb(236, 210, 152),
		alto = bandera(rgb(96, 64, 40), rgb(26, 26, 32), rgb(240, 240, 235)), medioP = palmera(rgb(62, 164, 78)), pie = barril(rgb(140, 92, 54), rgb(80, 80, 88)),
		aire = rgb(170, 222, 246), bruma = 0.4, tinte = rgb(250, 253, 255), nube = rgb(255, 255, 255), sat = 0.14, luz = 1.06, clima = cae(rgb(235, 250, 255), 0.22, 0.16) },
	Zombis = { oscuro = { rgb(58, 64, 58), M.Cobblestone }, medio = { rgb(78, 84, 74), A }, claro = { rgb(112, 120, 102), M.Concrete }, remate = { rgb(88, 104, 58), M.Ground }, acento = rgb(150, 255, 90),
		hoja = rgb(86, 92, 56), suelo = rgb(92, 100, 66),
		alto = antorcha(rgb(60, 54, 48), rgb(140, 255, 80)), medioP = seco(rgb(62, 52, 44)), pie = lapida(rgb(128, 132, 128), rgb(140, 255, 90)),
		aire = rgb(140, 160, 120), bruma = 3.2, tinte = rgb(232, 246, 220), nube = rgb(140, 148, 132), sat = -0.16, luz = 0.7, clima = polvo(rgb(160, 190, 130), 9, 0.1, 2) },
	Fantasmas = { oscuro = { rgb(46, 36, 70), M.Brick }, medio = { rgb(66, 52, 98), M.Brick }, claro = { rgb(112, 92, 156), A }, remate = { rgb(58, 48, 82), M.RoofShingles }, acento = rgb(255, 170, 60),
		hoja = rgb(82, 62, 112), suelo = rgb(84, 74, 112),
		alto = { B(V(3.4, 3.6, 3.4), V(0, 1.8, 0), rgb(66, 52, 98), M.Brick), W(V(3.8, 3, 2), V(0, 5, -1), rgb(40, 30, 60), M.RoofShingles), W(V(3.8, 3, 2), V(0, 5, 1), rgb(40, 30, 60), M.RoofShingles, V(0, 180, 0)),
			B(V(1.2, 1.6, 0.3), V(0, 2, -1.65), rgb(255, 190, 80), N) },
		medioP = seco(rgb(44, 34, 58)), pie = calabaza(rgb(240, 130, 40), rgb(255, 220, 90)),
		aire = rgb(120, 96, 176), bruma = 2.8, tinte = rgb(228, 216, 255), nube = rgb(96, 84, 140), sat = -0.04, luz = 0.6, hora = 20.5, clima = sube(rgb(190, 160, 255), 0.5, 0.2) },
	Dulces = { oscuro = { rgb(240, 110, 170), SP }, medio = { rgb(255, 168, 206), SP }, claro = { rgb(255, 232, 240), SP }, remate = { rgb(255, 250, 246), SP }, acento = rgb(110, 230, 220),
		hoja = rgb(255, 160, 205), suelo = rgb(255, 206, 226),
		alto = piruleta(rgb(255, 90, 150), rgb(255, 255, 255)), pie = baston(),
		medioP = { C(4.6, 1, V(0, 2.3, 0), rgb(150, 96, 60), SP), E(5, V(0, 6.2, 0), rgb(255, 170, 214), SP), E(3.6, V(1.6, 5.4, 0.4), rgb(255, 200, 230), SP), E(3.4, V(-1.5, 5.6, -0.4), rgb(180, 226, 255), SP) },
		aire = rgb(255, 208, 232), bruma = 0.8, tinte = rgb(255, 244, 250), nube = rgb(255, 214, 234), sat = 0.14, luz = 1, clima = cae(rgb(255, 170, 220), 0.34, 0.25, 0.3) },
	Abismo = { oscuro = { rgb(18, 44, 88), M.Rock }, medio = { rgb(26, 70, 122), M.Rock }, claro = { rgb(50, 130, 170), M.Limestone }, remate = { rgb(40, 150, 140), G }, acento = rgb(80, 240, 255),
		hoja = rgb(30, 140, 130), suelo = rgb(96, 142, 160),
		alto = coral(rgb(255, 110, 130), rgb(255, 200, 120)), medioP = alga(rgb(30, 150, 110)), pie = coral(rgb(170, 90, 230), rgb(90, 240, 255)),
		aire = rgb(36, 104, 160), bruma = 4, tinte = rgb(196, 230, 255), nube = rgb(70, 130, 180), sat = 0.06, luz = 0.72, clima = sube(rgb(190, 240, 255), 0.5, 0.45) },
	Cristal = { oscuro = { rgb(44, 40, 84), A }, medio = { rgb(70, 74, 140), A }, claro = { rgb(120, 220, 244), M.Glacier }, remate = { rgb(176, 246, 255), M.Glacier }, acento = rgb(255, 120, 240), cristales = true,
		hoja = rgb(110, 214, 236), suelo = rgb(112, 112, 170),
		alto = cristal(rgb(110, 236, 255), rgb(226, 140, 255)), medioP = cristal(rgb(226, 150, 255), rgb(120, 226, 255)), pie = cristal(rgb(130, 240, 255), rgb(140, 160, 255)),
		aire = rgb(130, 150, 226), bruma = 1.4, tinte = rgb(234, 240, 255), nube = rgb(170, 190, 250), sat = 0.14, luz = 0.84, clima = sube(rgb(170, 246, 255), 0.35, 0.3) },
	Robots = { oscuro = { rgb(48, 54, 68), M.DiamondPlate }, medio = { rgb(84, 92, 110), M.Metal }, claro = { rgb(150, 160, 178), M.CorrodedMetal }, remate = { rgb(70, 176, 196), M.Metal }, acento = rgb(60, 240, 255),
		hoja = rgb(70, 130, 140), suelo = rgb(120, 126, 138),
		alto = antena(rgb(130, 138, 154), rgb(255, 70, 90)), medioP = engranaje(rgb(140, 148, 164), rgb(60, 240, 255)), pie = antena(rgb(96, 104, 122), rgb(60, 240, 255)),
		aire = rgb(130, 164, 186), bruma = 1.6, tinte = rgb(228, 246, 255), nube = rgb(150, 166, 180), sat = -0.04, luz = 0.82, clima = cae(rgb(80, 236, 255), 0.2, 0.25, 1) },
	Galaxia = { oscuro = { rgb(24, 16, 56), A }, medio = { rgb(48, 30, 104), M.Marble }, claro = { rgb(112, 76, 200), M.Marble }, remate = { rgb(128, 96, 206), M.Glacier }, acento = rgb(255, 220, 130), cristales = true,
		hoja = rgb(124, 84, 210), suelo = rgb(70, 54, 120),
		alto = planeta(rgb(255, 160, 90), rgb(255, 226, 160), rgb(150, 90, 255)), medioP = estrella(rgb(255, 232, 150)), pie = planeta(rgb(90, 170, 255), rgb(210, 160, 255), rgb(120, 90, 255)),
		aire = rgb(64, 36, 130), bruma = 0.6, tinte = rgb(226, 212, 255), nube = rgb(90, 60, 160), sat = 0.16, luz = 0.7, hora = 0, clima = sube(rgb(226, 206, 255), 0.35, 0.35) },
	Pantano = { oscuro = { rgb(52, 56, 34), M.Mud }, medio = { rgb(78, 84, 46), M.WoodPlanks }, claro = { rgb(118, 124, 66), M.Cobblestone }, remate = { rgb(110, 150, 40), G }, acento = rgb(170, 255, 60),
		hoja = rgb(92, 116, 44), suelo = rgb(92, 100, 54),
		alto = seco(rgb(70, 60, 40)),
		medioP = { C(6.4, 1.4, V(0, 3.2, 0), rgb(78, 66, 44), M.Wood), E(4.4, V(0, 7, 0), rgb(84, 108, 42), M.LeafyGrass), B(V(0.4, 3, 0.4), V(1.7, 5, 0), rgb(110, 140, 50), G), B(V(0.4, 2.4, 0.4), V(-1.6, 5.2, -0.5), rgb(110, 140, 50), G),
			B(V(0.4, 2.8, 0.4), V(0.3, 5, -1.8), rgb(110, 140, 50), G) },
		pie = { C(0.3, 5.4, V(0, 0.15, 0), rgb(150, 230, 40), N, nil, 0.25), E(1.2, V(0.8, 0.5, 0.4), rgb(180, 255, 80), M.Glass, 0.3), E(0.8, V(-1, 0.4, -0.6), rgb(180, 255, 80), M.Glass, 0.3), C(4, 0.4, V(2, 2, 0.6), rgb(96, 120, 50), G),
			C(1.2, 0.7, V(2, 4.2, 0.6), rgb(110, 70, 40), M.Fabric) },
		aire = rgb(146, 166, 92), bruma = 4, tinte = rgb(240, 250, 214), nube = rgb(150, 158, 110), sat = -0.02, luz = 0.72, clima = lluvia(rgb(190, 225, 130)) },
	Samurai = { oscuro = { rgb(70, 44, 42), M.WoodPlanks }, medio = { rgb(176, 44, 44), M.Wood }, claro = { rgb(244, 236, 220), M.Plaster }, remate = { rgb(48, 54, 74), M.RoofShingles }, acento = rgb(255, 196, 110),
		hoja = rgb(255, 160, 190), suelo = rgb(196, 190, 160),
		alto = torii(rgb(206, 50, 44), rgb(40, 44, 58)), medioP = arbol(rgb(92, 62, 52), rgb(255, 160, 192), rgb(255, 198, 214)), pie = farolPiedra(rgb(140, 140, 146), rgb(255, 206, 130)),
		aire = rgb(255, 214, 220), bruma = 0.8, tinte = rgb(255, 246, 244), nube = rgb(255, 230, 232), sat = 0.08, luz = 0.98, clima = cae(rgb(255, 170, 196), 0.4, 0.45) },
	Oeste = { oscuro = { rgb(118, 70, 42), M.WoodPlanks }, medio = { rgb(152, 94, 56), M.WoodPlanks }, claro = { rgb(206, 148, 92), M.Wood }, remate = { rgb(196, 128, 76), M.Ground }, acento = rgb(255, 190, 80),
		hoja = rgb(150, 138, 74), suelo = rgb(206, 150, 98),
		alto = { C(6, 0.5, V(-1.6, 3, 0), rgb(110, 70, 44), M.Wood), C(6, 0.5, V(1.6, 3, 0), rgb(110, 70, 44), M.Wood), C(3.4, 4.4, V(0, 7.4, 0), rgb(150, 98, 60), M.WoodPlanks), C(1, 4.8, V(0, 9.6, 0), rgb(96, 60, 40), M.WoodPlanks),
			C(0.3, 4.6, V(0, 7, 0), rgb(80, 80, 86), M.Metal) },
		medioP = cactus(), pie = rueda(rgb(116, 74, 44)),
		aire = rgb(246, 196, 148), bruma = 1.6, tinte = rgb(255, 240, 220), nube = rgb(255, 222, 190), sat = 0.04, luz = 1.04, hora = 17.4, clima = polvo(rgb(214, 160, 110), 7, 0.1, 10) },
	Dinos = { oscuro = { rgb(88, 78, 62), M.Rock }, medio = { rgb(112, 100, 76), M.Rock }, claro = { rgb(168, 152, 114), M.Limestone }, remate = { rgb(84, 142, 56), M.LeafyGrass }, acento = rgb(255, 150, 60),
		hoja = rgb(76, 144, 58), suelo = rgb(120, 144, 80),
		alto = costillas(rgb(236, 226, 200)), medioP = palmera(rgb(80, 150, 60)), pie = huevos(rgb(236, 226, 196), rgb(110, 160, 80)),
		aire = rgb(206, 216, 170), bruma = 2, tinte = rgb(252, 250, 226), nube = rgb(236, 232, 204), sat = 0.06, luz = 0.96, clima = cae(rgb(120, 170, 70), 0.36, 0.2) },
	Hongos = { oscuro = { rgb(78, 52, 70), M.Wood }, medio = { rgb(122, 78, 92), M.Wood }, claro = { rgb(236, 216, 196), M.Fabric }, remate = { rgb(214, 56, 76), SP }, acento = rgb(110, 255, 200),
		hoja = rgb(110, 90, 160), suelo = rgb(112, 116, 96),
		alto = seta(rgb(244, 232, 214), rgb(224, 56, 76), rgb(255, 255, 255)), medioP = seta(rgb(236, 226, 214), rgb(150, 90, 220), rgb(170, 255, 230)), pie = seta(rgb(220, 246, 240), rgb(70, 220, 190), rgb(255, 255, 255), N),
		aire = rgb(176, 150, 206), bruma = 2.2, tinte = rgb(250, 236, 255), nube = rgb(206, 184, 226), sat = 0.12, luz = 0.8, clima = sube(rgb(130, 255, 210), 0.4, 0.35) },
	Cielo = { oscuro = { rgb(126, 176, 230), M.Marble }, medio = { rgb(178, 214, 248), M.Marble }, claro = { rgb(250, 252, 255), M.Marble }, remate = { rgb(255, 255, 255), SP }, acento = rgb(255, 224, 130),
		hoja = rgb(190, 226, 255), suelo = rgb(226, 240, 255),
		alto = { E(4, V(0, 2, 0), rgb(255, 255, 255), SP), E(3, V(2, 1.4, 0), rgb(255, 255, 255), SP), E(3, V(-2, 1.4, 0), rgb(255, 255, 255), SP), B(V(2.6, 3.6, 2.6), V(0, 5, 0), rgb(250, 252, 255), M.Marble),
			C(1.6, 3.4, V(0, 7.4, 0), rgb(255, 214, 110), M.Metal) },
		medioP = nube(rgb(255, 255, 255), rgb(190, 226, 255)), pie = nube(rgb(236, 246, 255), rgb(255, 230, 160)),
		aire = rgb(196, 228, 255), bruma = 0.6, tinte = rgb(250, 253, 255), nube = rgb(255, 255, 255), sat = 0.06, luz = 1.02, clima = cae(rgb(255, 255, 255), 0.42, 0.2, 0.4) },
	Juguetes = { oscuro = { rgb(224, 54, 60), SP }, medio = { rgb(50, 120, 230), SP }, claro = { rgb(255, 206, 60), SP }, remate = { rgb(70, 190, 90), SP }, acento = rgb(255, 255, 255),
		hoja = rgb(80, 200, 100), suelo = rgb(240, 216, 170),
		alto = soldado(), medioP = cubos(rgb(235, 60, 70), rgb(60, 130, 240), rgb(255, 210, 60)), pie = cubos(rgb(70, 190, 90), rgb(255, 150, 50), rgb(170, 90, 230)),
		aire = rgb(222, 234, 255), bruma = 0, tinte = rgb(255, 251, 244), nube = rgb(255, 250, 240), sat = 0.18, luz = 1.02,
		clima = cae({ rgb(255, 80, 90), rgb(255, 214, 70), rgb(80, 160, 255), rgb(90, 220, 120) }, 0.4, 0.25, 0.1) },
	Olimpo = { oscuro = { rgb(196, 186, 166), M.Marble }, medio = { rgb(226, 218, 200), M.Marble }, claro = { rgb(255, 252, 244), M.Marble }, remate = { rgb(255, 208, 90), M.Metal }, acento = rgb(255, 226, 130),
		hoja = rgb(130, 160, 96), suelo = rgb(214, 214, 190),
		alto = rayo(rgb(255, 224, 90)), medioP = columna(rgb(250, 246, 236), rgb(255, 208, 90)), pie = columna(rgb(244, 238, 224), rgb(255, 208, 90), { E(2, V(0, 9.2, 0), rgb(255, 190, 80), N, 0.1) }),
		aire = rgb(255, 238, 200), bruma = 0.4, tinte = rgb(255, 250, 234), nube = rgb(255, 246, 224), sat = 0.06, luz = 1.08, clima = sube(rgb(255, 222, 120), 0.32, 0.2) },
	Arcoiris = { oscuro = { rgb(255, 90, 120), SP }, medio = { rgb(255, 180, 70), SP }, claro = { rgb(255, 255, 255), SP }, remate = { rgb(255, 255, 255), SP }, acento = rgb(255, 255, 255), arcoiris = true,
		hoja = rgb(140, 230, 160), suelo = rgb(206, 226, 255),
		alto = arco({ rgb(255, 80, 90), rgb(255, 210, 70), rgb(80, 200, 255) }), medioP = arbol(rgb(255, 255, 255), rgb(255, 130, 200), rgb(120, 210, 255)), pie = flor(rgb(150, 120, 255), rgb(255, 240, 120)),
		aire = rgb(226, 214, 255), bruma = 0.2, tinte = rgb(255, 250, 255), nube = rgb(255, 228, 246), sat = 0.22, luz = 1.04,
		clima = cae({ rgb(255, 90, 110), rgb(255, 200, 80), rgb(100, 230, 140), rgb(90, 170, 255), rgb(220, 120, 255) }, 0.36, 0.35, 0.7) },
	Vacio = { oscuro = { rgb(10, 6, 18), M.Basalt }, medio = { rgb(24, 14, 42), M.Basalt }, claro = { rgb(66, 34, 118), A }, remate = { rgb(92, 46, 164), M.Glacier }, acento = rgb(255, 160, 80), cristales = true,
		hoja = rgb(62, 34, 104), suelo = rgb(44, 34, 66),
		alto = agujero(), medioP = cristal(rgb(40, 18, 74), rgb(90, 40, 170), M.Basalt),
		pie = { B(V(2.6, 2, 2.2), V(0, 3.2, 0), rgb(28, 18, 46), M.Basalt, V(20, 30, 14)), B(V(1.4, 1.2, 1.4), V(1.6, 5.2, 0.4), rgb(36, 22, 60), M.Basalt, V(40, 10, 30)), B(V(1, 0.9, 1), V(-1.4, 5.8, -0.2), rgb(36, 22, 60), M.Basalt, V(10, 50, 20)),
			C(0.2, 3.6, V(0, 0.2, 0), rgb(160, 80, 255), N, nil, 0.4) },
		aire = rgb(44, 18, 84), bruma = 1.8, tinte = rgb(220, 200, 255), nube = rgb(50, 30, 90), sat = -0.02, luz = 0.56, hora = 0.5, clima = sube(rgb(180, 110, 255), 0.4, 0.35) },
}
BV.ORIGINAL = BV.Biomas.Tundra

function BV.Get(id)
	return BV.Biomas[id] or BV.ORIGINAL
end

-- Monta una maqueta (Model sin colisión). El origen queda en el suelo.
local FORMA = { E = Enum.PartType.Ball, C = Enum.PartType.Cylinder, H = Enum.PartType.Cylinder }
function BV.Maqueta(piezas)
	local m = Instance.new("Model")
	m.Name = "AdornoBioma"
	for _, q in ipairs(piezas) do
		local p = Instance.new(q[1] == "W" and "WedgePart" or "Part")
		if FORMA[q[1]] then
			p.Shape = FORMA[q[1]]
		end
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		local r = q[6] or Vector3.zero
		local cf = CFrame.new(q[3]) * CFrame.fromEulerAnglesYXZ(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
		if q[1] == "C" then
			cf *= CFrame.Angles(0, 0, math.pi / 2)
		elseif q[1] == "H" then
			cf *= CFrame.Angles(0, math.pi / 2, 0)
		end
		p.Size, p.Color, p.Material, p.Transparency, p.CFrame = q[2], q[4], q[5] or SP, q[7] or 0, cf
		p.Parent = m
	end
	m.WorldPivot = CFrame.new()
	return m
end

return BV
