-- =====================================================================
-- 🎄 NAVIDAD (Slop ALPHA 1.4): remodelación navideña del mapa. Lo llama GameServer después de ZonasLobby.
--   Fase B: Muros  -> murallas de bloques azul hielo con nieve, pinos, torres, guirnaldas y cristales.
-- Todo lo que se crea aquí es decorado: anclado, sin colisión, sin consultas y sin toques. Los muros
-- invisibles de Map.Pasillo.Muros siguen siendo el límite del mapa (no se mueven).
-- =====================================================================
local Navidad = {}

local rgb = Color3.fromRGB
local M = Enum.Material

-- Paleta común (la usan también parcelas y ambiente)
Navidad.Paleta = {
	AzulOscuro = rgb(52, 96, 178),
	Azul = rgb(78, 132, 214),
	AzulClaro = rgb(122, 178, 236),
	Hielo = rgb(176, 222, 255),
	Nieve = rgb(246, 250, 255),
	NieveSombra = rgb(214, 228, 245),
	Pino = rgb(34, 92, 62),
	PinoClaro = rgb(48, 120, 78),
	Tronco = rgb(92, 60, 38),
	Rojo = rgb(214, 38, 48),
	Oro = rgb(255, 196, 60),
	VerdeGuirnalda = rgb(30, 104, 56),
}
local P = Navidad.Paleta
local BULBS = { rgb(255, 70, 70), rgb(255, 210, 60), rgb(80, 200, 255), rgb(90, 230, 110), rgb(255, 120, 220) }

local function part(parent, props)
	local p = Instance.new(props.Shape and "Part" or (props.Wedge and "WedgePart" or "Part"))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = M.SmoothPlastic
	for k, v in pairs(props) do
		if k ~= "Wedge" then
			p[k] = v
		end
	end
	if p.Size.X < 3 and p.Size.Y < 3 and p.Size.Z < 3 then
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end
Navidad.Part = part

-- Mallas hechas en Blender (ServerStorage.CasasNavidad). Si falta la plantilla, se usa una pieza normal.
local plantillas = game:GetService("ServerStorage"):FindFirstChild("CasasNavidad")
local function plantilla(nombre)
	local f = plantillas and plantillas:FindFirstChild(nombre)
	return f
end
local function malla(nombre, parent, props)
	local t = plantilla(nombre)
	local mp = t and t:FindFirstChildWhichIsA("MeshPart", true)
	if not mp then
		return part(parent, props)
	end
	local p = mp:Clone()
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	for k, v in pairs(props) do
		if k ~= "Wedge" and k ~= "Shape" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Pino nevado de bloques (pisos cuadrados con capa de nieve). base = CFrame en el suelo; s = escala.
function Navidad.Pino(parent, base, s, conEstrella, rng)
	s = s or 1
	local molde = plantilla("PinoNevado")
	if molde then
		-- pino hecho en Blender: pisos cónicos con nieve encima
		local m = molde:Clone()
		m.Name = "PinoNevado"
		local claro = rng and rng:NextNumber() < 0.4
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("MeshPart") then
				if p.Name == "Copa" then
					p.Color, p.Material = claro and P.PinoClaro or P.Pino, M.Grass
				elseif p.Name == "Nieve" then
					p.Name, p.Color, p.Material = "NieveCopa", P.Nieve, M.Snow
				elseif p.Name == "Tronco" then
					p.Color, p.Material = P.Tronco, M.Wood
				else
					p.Transparency = 1
				end
				p.CastShadow = s >= 0.8 and p.Name ~= "Ancla"
			end
		end
		if s ~= 1 then
			m:ScaleTo(s)
		end
		local giro = rng and rng:NextNumber(0, math.pi * 2) or 0
		m:PivotTo(base * CFrame.Angles(0, giro, 0))
		if conEstrella then
			part(m, { Name = "EstrellaPino", Size = Vector3.new(1.4, 1.4, 0.4) * s, CFrame = base * CFrame.new(0, 10.4 * s, 0) * CFrame.Angles(0, 0, math.rad(45)),
				Color = P.Oro, Material = M.Neon })
		end
		m.Parent = parent
		return m
	end
	local m = Instance.new("Model")
	m.Name = "PinoNevado"
	part(m, { Name = "Tronco", Size = Vector3.new(1.4, 2.4, 1.4) * s, CFrame = base * CFrame.new(0, 1.2 * s, 0), Color = P.Tronco, Material = M.Wood })
	local y = 2.2 * s
	local tiers = { 7.5, 5.6, 3.6 }
	local giro = rng and rng:NextNumber(0, 90) or 0
	for i, w in ipairs(tiers) do
		local h = 3.2 * s
		local cf = base * CFrame.Angles(0, math.rad(giro + i * 12), 0) * CFrame.new(0, y + h / 2, 0)
		part(m, { Name = "Copa", Size = Vector3.new(w * s, h, w * s), CFrame = cf, Color = i % 2 == 0 and P.PinoClaro or P.Pino, Material = M.Grass })
		part(m, { Name = "NieveCopa", Size = Vector3.new(w * s * 0.86, 0.7 * s, w * s * 0.86), CFrame = cf * CFrame.new(0, h / 2 + 0.3 * s, 0),
			Color = P.Nieve, Material = M.Snow })
		y += h * 0.82
	end
	if conEstrella then
		part(m, { Name = "EstrellaPino", Size = Vector3.new(1.4, 1.4, 0.4) * s, CFrame = base * CFrame.new(0, y + 1.2 * s, 0) * CFrame.Angles(0, 0, math.rad(45)),
			Color = P.Oro, Material = M.Neon })
	end
	m.Parent = parent
	return m
end

-- Copo de nieve plano de neón (6 brazos) mirando a 'cf'
function Navidad.Copo(parent, cf, size, color)
	for k = 0, 2 do
		local arm = cf * CFrame.Angles(0, 0, math.rad(k * 60))
		part(parent, { Name = "CopoBrazo", Size = Vector3.new(size, size * 0.09, 0.25), CFrame = arm, Color = color or P.Nieve, Material = M.Neon })
		for _, sx in ipairs({ -1, 1 }) do
			part(parent, { Name = "CopoPunta", Size = Vector3.new(size * 0.22, size * 0.07, 0.25), Color = color or P.Nieve, Material = M.Neon,
				CFrame = arm * CFrame.new(sx * size * 0.32, 0, 0) * CFrame.Angles(0, 0, math.rad(45)) })
		end
	end
end

-- Corona navideña (aro de hojas + lazo rojo) mirando a 'cf'
function Navidad.Corona(parent, cf, r)
	local n = 14
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		part(parent, { Name = "HojaCorona", Size = Vector3.new(r * 0.55, r * 0.34, r * 0.3), Color = i % 2 == 0 and P.VerdeGuirnalda or P.Pino, Material = M.Grass,
			CFrame = cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a + math.pi / 2) })
		if i % 3 == 0 then
			part(parent, { Name = "BolaCorona", Shape = Enum.PartType.Ball, Size = Vector3.one * r * 0.22, Color = i % 2 == 0 and P.Rojo or P.Oro,
				Material = M.Neon, CFrame = cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, -r * 0.18) })
		end
	end
	local lazo = cf * CFrame.new(0, -r, -r * 0.2)
	for _, sx in ipairs({ -1, 1 }) do
		part(parent, { Name = "LazoCorona", Size = Vector3.new(r * 0.5, r * 0.32, r * 0.18), Color = P.Rojo, CFrame = lazo * CFrame.new(sx * r * 0.25, 0, 0) * CFrame.Angles(0, 0, sx * math.rad(20)) })
	end
	part(parent, { Name = "NudoCorona", Size = Vector3.new(r * 0.2, r * 0.2, r * 0.22), Color = rgb(170, 20, 30), CFrame = lazo })
end

-- Guirnalda que cuelga entre a y b (en el mundo) con bombillas de colores
function Navidad.Guirnalda(parent, a, b, caida, bombillas)
	local n = math.max(4, math.floor((b - a).Magnitude / 3))
	local prev = a
	for i = 1, n do
		local t = i / n
		local pt = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * caida, 0)
		local mid = (prev + pt) / 2
		part(parent, { Name = "Guirnalda", Size = Vector3.new(0.9, 0.9, (pt - prev).Magnitude + 0.4), CFrame = CFrame.lookAt(mid, pt), Color = i % 2 == 0 and P.VerdeGuirnalda or P.Pino,
			Material = M.Grass })
		if bombillas and i < n then
			local bulb = part(parent, { Name = "BombillaNavidad", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7, CFrame = CFrame.new(pt - Vector3.new(0, 0.6, 0)),
				Color = BULBS[(i % #BULBS) + 1], Material = M.Neon })
			bulb:AddTag("LuzNavidad")
		end
		prev = pt
	end
end

-- Regalo (caja con cinta)
function Navidad.Regalo(parent, cf, s, color, cinta)
	local box = part(parent, { Name = "Regalo", Size = Vector3.new(s, s * 0.85, s), CFrame = cf * CFrame.new(0, s * 0.425, 0), Color = color, Material = M.SmoothPlastic })
	part(parent, { Name = "CintaRegalo", Size = Vector3.new(s * 1.02, s * 0.87, s * 0.18), CFrame = box.CFrame, Color = cinta })
	part(parent, { Name = "CintaRegalo", Size = Vector3.new(s * 0.18, s * 0.87, s * 1.02), CFrame = box.CFrame, Color = cinta })
	part(parent, { Name = "LazoRegalo", Size = Vector3.new(s * 0.5, s * 0.22, s * 0.22), CFrame = box.CFrame * CFrame.new(0, s * 0.5, 0) * CFrame.Angles(0, math.rad(45), 0), Color = cinta })
	return box
end

-- =====================================================================
-- FASE B: MURALLAS DE HIELO
-- =====================================================================
local BLOQUE = 10      -- lado del bloque (studs)
local FILAS = 4        -- alto normal: 40 studs
local FONDO = 6        -- grosor de la muralla visible
local TORRE_CADA = 6   -- una torre cada 6 columnas (60 studs)

local function esMuroLobby(w)
	local C = require(game.ReplicatedStorage.Config).Map -- (los límites salen de Config.Map: si el mapa crece, la muralla también)
	return w:IsA("BasePart") and w.Size.Y >= 59 and w.Position.Z >= -130 and w.Position.Z <= (C.SurZ or C.HalfZ) + 20 and math.abs(w.Position.X) <= C.HalfX + 10
end

local OSCUROS = { rgb(46, 86, 168), rgb(56, 104, 190), rgb(66, 116, 200), rgb(40, 78, 152) }
local CLAROS = { rgb(118, 172, 234), rgb(140, 192, 244), rgb(166, 212, 252), rgb(104, 160, 226) }
local function colorBloque(rng, i, j)
	if (i + j) % 2 == 0 then
		local t = OSCUROS[rng:NextInteger(1, #OSCUROS)]
		return t, M.Slate
	else
		local t = CLAROS[rng:NextInteger(1, #CLAROS)]
		return t, M.Ice
	end
end

-- ALPHA 1.3: RELIEVE EN TRES CAPAS. Mismo muro de bloques azul hielo, mismo sitio y misma identidad, con tres planos:
--   1) fondo   -> paños hundidos (nichos con dintel y arcos)      cara en z = +RECESO (hacia fuera)
--   2) medio   -> cuerpo del muro con pilastra, imposta y cornisa cara en z = 0 (la del muro invisible que choca)
--   3) frente  -> torres con zócalo, corona y ventana de luz      cara en z = -SALIENTE (hacia el mapa)
-- Detrás va una losa continua (FondoMuralla): no se ve el exterior entre bloque y bloque. Nada de esto choca.
local RECESO, SALIENTE = 2.8, 2.2
local LUZ_VENTANA = rgb(255, 206, 130)

-- Corona de una torre (entablamento, ménsulas, nieve y almenas). at = marco del muro, y = alto de los bloques
local function coronaTorre(m, at, x, y, ancho, cara, fondo)
	local zc, prof = (cara + fondo) / 2, fondo - cara
	part(m, { Name = "CoronaTorre", Size = Vector3.new(ancho + 3, 4.6, prof + 2.4), CFrame = at(x, y + 2.3, zc), Color = P.AzulOscuro, Material = M.Slate })
	part(m, { Name = "CornisaTorre", Size = Vector3.new(ancho + 4.2, 1.2, prof + 3.6), CFrame = at(x, y + 5.2, zc), Color = P.AzulClaro, Material = M.Ice, CastShadow = false })
	for k = -1, 1 do -- ménsulas que sujetan la corona
		part(m, { Name = "MensulaTorre", Size = Vector3.new(1.6, 2.8, 1.4), CFrame = at(x + k * ancho / 3, y - 1.4, cara - 0.6), Color = P.AzulClaro, Material = M.Ice, CastShadow = false })
	end
	return y + 5.8
end

local function muralla(m, w, rng, stats)
	local cf, size = w.CFrame, w.Size
	local toCenter = Vector3.new(0, cf.Position.Y, 0) - cf.Position
	local inward = (cf.LookVector:Dot(toCenter) > 0) and 1 or -1
	-- marco local: X a lo largo del muro, Y arriba desde el suelo, -Z hacia el centro del lobby
	local L = size.X
	local base = cf * CFrame.new(0, -size.Y / 2, -inward * (size.Z / 2)) -- en el suelo, sobre la cara interior
	if inward < 0 then
		base = base * CFrame.Angles(0, math.pi, 0)
	end
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local cols = math.max(1, math.floor(L / BLOQUE + 0.5))
	local bw = L / cols
	-- qué es cada columna: 3 = torre, 2 = cuerpo medio, 1 = paño hundido. Los paños entre torres alternan dos diseños:
	-- A (nicho ancho de 3 columnas con copo) y B (machón central con dos nichos estrechos)
	local nivel, alturas, tipoPano = {}, {}, {}
	local extra, panoPrevio = 0, nil
	for i = 1, cols do
		local q, pano = (i - 3) % TORRE_CADA, math.floor((i - 3) / TORRE_CADA)
		if pano ~= panoPrevio then
			panoPrevio = pano
			extra = rng:NextNumber() < 0.4 and 1 or 0
		end
		local tipoB = pano % 2 ~= 0
		tipoPano[i] = tipoB and "B" or "A"
		if q == 0 and i > 1 and i < cols then
			nivel[i], alturas[i] = 3, FILAS + 2
		elseif i > 1 and i < cols and ((tipoB and (q == 2 or q == 4)) or (not tipoB and q >= 2 and q <= 4)) then
			nivel[i], alturas[i] = 1, FILAS + extra
		else
			nivel[i], alturas[i] = 2, FILAS + extra + ((tipoB and q == 3) and 1 or 0)
		end
	end
	-- losa continua por detrás de los bloques
	part(m, { Name = "FondoMuralla", Size = Vector3.new(L, FILAS * BLOQUE - 1, 2), CFrame = at(0, (FILAS * BLOQUE - 1) / 2, FONDO - 0.8), Color = P.AzulOscuro,
		Material = M.Slate, CastShadow = true })
	for i = 1, cols do
		local x = -L / 2 + (i - 0.5) * bw
		local filas, nv = alturas[i], nivel[i]
		local torre = nv == 3
		local ancho = torre and bw + 4 or bw
		local cara = torre and -SALIENTE or (nv == 1 and RECESO or 0)
		local fondo = math.max(FONDO, cara + FONDO)
		for j = 1, filas do
			local col, mat = colorBloque(rng, i, j)
			local jit = (nv == 2 and rng:NextNumber() < 0.25) and rng:NextNumber(0.2, 0.6) or 0
			local d = fondo - cara + jit
			malla("BloqueHieloMalla", m, { Name = torre and "BloqueTorre" or "BloqueHielo", Size = Vector3.new(ancho - 0.35, BLOQUE - 0.35, d),
				CFrame = at(x, (j - 0.5) * BLOQUE, fondo - d / 2), Color = col, Material = mat, CastShadow = false })
			stats.bloques += 1
		end
		local topY = filas * BLOQUE
		-- zócalo (más alto y saliente en las torres)
		local hz = torre and 7 or 4.6
		part(m, { Name = "ZocaloMuro", Size = Vector3.new(torre and ancho + 2.4 or bw, hz, 2), CFrame = at(x, hz / 2, cara - (torre and 0.2 or 0)), Color = P.AzulOscuro,
			Material = M.Slate, CastShadow = torre })
		if torre then
			topY = coronaTorre(m, at, x, topY, ancho, cara, fondo)
			-- ventana estrecha con luz cálida (neón, sin luz real: son muchas)
			part(m, { Name = "MarcoVentana", Size = Vector3.new(3.4, 9, 0.8), CFrame = at(x, 25, cara - 0.2), Color = P.AzulClaro, Material = M.Ice, CastShadow = false })
			part(m, { Name = "VentanaTorre", Size = Vector3.new(1.6, 7, 0.9), CFrame = at(x, 25, cara - 0.35), Color = LUZ_VENTANA, Material = M.Neon, CastShadow = false })
		else
			-- cornisa de coronación
			part(m, { Name = "CornisaMuro", Size = Vector3.new(bw + 0.05, 1.8, 2.4), CFrame = at(x, topY - 1, cara), Color = P.AzulClaro, Material = M.Ice, CastShadow = false })
			if nv == 2 then
				part(m, { Name = "ImpostaMuro", Size = Vector3.new(bw, 1.4, 1.4), CFrame = at(x, 20, 0), Color = P.AzulClaro, Material = M.Ice, CastShadow = false })
				local hp = topY - hz - 2
				part(m, { Name = "PilastraMuro", Size = Vector3.new(3, hp, 1.9), CFrame = at(x, hz + hp / 2, 0), Color = P.Azul, Material = M.Slate })
			else
				-- dintel a ras del cuerpo medio: cierra el nicho por arriba
				part(m, { Name = "DintelNicho", Size = Vector3.new(bw, 4, RECESO + 0.6), CFrame = at(x, topY - 4.4, RECESO / 2), Color = P.Azul, Material = M.Slate })
				for _, s in ipairs({ -1, 1 }) do
					if nivel[i + s] ~= 1 then -- esquina del nicho: cartabón bajo el dintel
						part(m, { Wedge = true, Name = "ArcoNicho", Size = Vector3.new(RECESO, 5, 4.4), Color = P.Azul, Material = M.Slate, CastShadow = false,
							CFrame = at(x + s * (bw / 2 - 2.2), topY - 8.9, RECESO / 2) * CFrame.Angles(0, s * math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi) })
					end
				end
			end
		end
		-- capa de nieve encima de la columna
		local f0, f1 = cara - 1.6, fondo + 1.2
		malla("NieveMuroMalla", m, { Name = "NieveMuro", Size = Vector3.new(ancho + (torre and 4.4 or 0.8), 3.2, f1 - f0 + (torre and 2 or 0)), CFrame = at(x, topY + 1.2, (f0 + f1) / 2),
			Color = P.Nieve, Material = M.Snow, CastShadow = false })
		-- goterones de nieve que cuelgan por la cara interior
		for _ = 1, rng:NextInteger(1, 2) do
			local dw, dh = rng:NextNumber(1.6, 4.2), rng:NextNumber(1, 3.2)
			part(m, { Name = "GotaNieve", Size = Vector3.new(dw, dh, 0.8), CFrame = at(x + rng:NextNumber(-bw / 2 + dw / 2, bw / 2 - dw / 2), topY - dh / 2 + 0.2, cara - (torre and 3.2 or 1.5)),
				Color = P.Nieve, Material = M.Snow })
		end
		-- carámbanos
		if not torre and rng:NextNumber() < 0.45 then
			for _ = 1, rng:NextInteger(1, 3) do
				local len = rng:NextNumber(1.6, 4.5)
				part(m, { Name = "Carambano", Size = Vector3.new(0.5, len, 0.5), CFrame = at(x + rng:NextNumber(-bw / 2 + 1, bw / 2 - 1), topY - len / 2 - 1.6, cara - 1)
					* CFrame.Angles(0, math.rad(45), 0), Color = P.Hielo, Material = M.Glass, Transparency = 0.25 })
			end
		end
		-- bulto de nieve encima
		if rng:NextNumber() < 0.75 then
			part(m, { Name = "BultoNieve", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(4.5, 6.5), CFrame = at(x + rng:NextNumber(-2.5, 2.5), topY + 1.6, fondo / 2 + 1),
				Color = P.Nieve, Material = M.Snow, CastShadow = false })
		end
		if torre then
			-- almenas de hielo
			for k = -1, 1 do
				part(m, { Name = "AlmenaHielo", Size = Vector3.new(3.2, 3.2, 3.2), CFrame = at(x + k * (ancho / 3), topY + 3.4, cara + 1.4), Color = P.Hielo, Material = M.Ice })
				part(m, { Name = "NieveAlmena", Size = Vector3.new(3.6, 0.7, 3.6), CFrame = at(x + k * (ancho / 3), topY + 5.3, cara + 1.4), Color = P.Nieve, Material = M.Snow })
			end
			table.insert(stats.torres, { x = x, top = topY, at = at, sale = SALIENTE, pano = tipoPano[i] })
			table.insert(stats.puntos, { "Torre", at(x, topY + 2.4, 2) })
		elseif rng:NextNumber() < 0.62 then
			-- pino encima de la muralla (un poco hacia atrás para no tapar el borde)
			local punto = at(x + rng:NextNumber(-2, 2), topY + 2.4, cara + FONDO * 0.7)
			Navidad.Pino(m, punto, rng:NextNumber(0.9, 1.35), rng:NextNumber() < 0.12, rng)
			table.insert(stats.puntos, { "Muro", punto })
			stats.pinos += 1
		end
		if i % 2 == 0 and nv ~= 3 then
			table.insert(stats.puntos, { "Pie", at(x, 0, -4) })
		end
	end
	-- decoración de las torres y entre torres
	local tl = stats.torres
	local desde = stats.torresHechas + 1
	for k = desde, #tl do
		local t = tl[k]
		local idx = k - desde + 1
		if idx % 2 == 1 then
			Navidad.Corona(m, t.at(t.x, t.top - 16, -t.sale - 0.7), 3.2)
			local luz = part(m, { Name = "LuzCorona", Size = Vector3.one, Transparency = 1, CFrame = t.at(t.x, t.top - 16, -t.sale - 4) })
			local l = Instance.new("PointLight")
			l.Color = rgb(255, 200, 140)
			l.Range = 18
			l.Brightness = 1.2
			l.Parent = luz
		else
			-- racimo de cristales de hielo en lo alto
			local c = t.at(t.x, t.top + 2, 1.5)
			part(m, { Name = "CristalHielo", Size = Vector3.new(3, 11, 3), CFrame = c * CFrame.new(0, 5.5, 0) * CFrame.Angles(0, math.rad(45), math.rad(6)), Color = P.Hielo,
				Material = M.Glass, Transparency = 0.15 })
			part(m, { Name = "CristalHielo", Size = Vector3.new(2.2, 7, 2.2), CFrame = c * CFrame.new(-2.4, 3.4, 0.4) * CFrame.Angles(0, math.rad(30), math.rad(24)), Color = P.AzulClaro,
				Material = M.Glass, Transparency = 0.15 })
			part(m, { Name = "CristalHielo", Size = Vector3.new(2, 6, 2), CFrame = c * CFrame.new(2.4, 3, -0.4) * CFrame.Angles(0, math.rad(60), math.rad(-26)), Color = P.Hielo,
				Material = M.Glass, Transparency = 0.15 })
			local brillo = part(m, { Name = "LuzCristal", Size = Vector3.one, Transparency = 1, CFrame = c * CFrame.new(0, 6, -3) })
			local l = Instance.new("PointLight")
			l.Color = rgb(120, 190, 255)
			l.Range = 22
			l.Brightness = 1.4
			l.Parent = brillo
		end
		-- entre esta torre y la siguiente del mismo muro: guirnalda (diseño B) o copo dentro del nicho (diseño A)
		local nxt = tl[k + 1]
		if nxt and nxt.at == t.at then
			if t.pano == "B" then
				local y = FILAS * BLOQUE - 6
				Navidad.Guirnalda(m, (t.at(t.x + 9, y, -2)).Position, (t.at(nxt.x - 9, y, -2)).Position, 4.5, true)
			else
				Navidad.Copo(m, t.at((t.x + nxt.x) / 2, FILAS * BLOQUE * 0.5, RECESO - 0.5), 12, P.Nieve)
			end
		end
	end
	stats.torresHechas = #tl
	-- bloques de hielo sueltos al pie de la muralla
	for _ = 1, math.floor(L / 45) do
		local x = rng:NextNumber(-L / 2 + 6, L / 2 - 6)
		for q = 1, rng:NextInteger(1, 3) do
			local s = rng:NextNumber(1.6, 3.4)
			part(m, { Name = "BloqueHieloSuelto", Size = Vector3.one * s, CFrame = at(x + q * 2.4, s * 0.35, -s * 0.45 - 1) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), math.rad(rng:NextNumber(0, 90)), 0),
				Color = P.Hielo, Material = M.Glass, Transparency = 0.2 })
		end
		part(m, { Name = "MontonNieve", Shape = Enum.PartType.Ball, Size = Vector3.new(5, 5, 5), CFrame = at(x - 2, -1, -1.2), Color = P.Nieve, Material = M.Snow })
	end
	return base, L
end

-- Torre de esquina: tapa el encuentro de dos murallas (x, z = esquina interior del mapa)
local function torreEsquina(m, x, z, rng, stats)
	local sx, sz = x > 0 and 1 or -1, z > 0 and 1 or -1
	local c = CFrame.lookAt(Vector3.new(x + sx * 4, 0, z + sz * 4), Vector3.new(0, 0, z + sz * 4)) -- -Z mira a lo largo del mapa
	local function at(px, py, pz)
		return c * CFrame.new(px, py, pz)
	end
	for j = 1, FILAS + 3 do
		local col, mat = colorBloque(rng, 1, j)
		malla("BloqueHieloMalla", m, { Name = "BloqueTorre", Size = Vector3.new(15, BLOQUE - 0.35, 15), CFrame = at(0, (j - 0.5) * BLOQUE, 0), Color = col, Material = mat, CastShadow = false })
		stats.bloques += 1
	end
	part(m, { Name = "ZocaloMuro", Size = Vector3.new(17.4, 8, 17.4), CFrame = at(0, 4, 0), Color = P.AzulOscuro, Material = M.Slate })
	local y = coronaTorre(m, at, 0, (FILAS + 3) * BLOQUE, 15, -7.5, 7.5)
	malla("NieveMuroMalla", m, { Name = "NieveMuro", Size = Vector3.new(19, 3.2, 19), CFrame = at(0, y + 1.2, 0), Color = P.Nieve, Material = M.Snow, CastShadow = false })
	table.insert(stats.puntos, { "Torre", at(0, y + 2.4, 0) })
end

function Navidad.Muros(map)
	local pas = map:FindFirstChild("Pasillo")
	local muros = pas and pas:FindFirstChild("Muros")
	if not muros then
		return
	end
	local f = map:FindFirstChild("Navidad") or Instance.new("Folder")
	f.Name = "Navidad"
	f.Parent = map
	local m = Instance.new("Model")
	m.Name = "MurallasHielo"
	-- el murete de piedra del apartado 20.2 deja paso a la muralla de hielo
	local zl = map:FindFirstChild("ZonasLobby")
	local viejo = zl and zl:FindFirstChild("ContornoLobby", true)
	if viejo then
		viejo:Destroy()
	end
	local rng = Random.new(1225)
	local stats = { bloques = 0, pinos = 0, torres = {}, torresHechas = 0, puntos = {} }
	Navidad.PuntosBioma = stats.puntos -- RelieveMuros los deja en el mapa para los biomas de cada jugador
	local esquinas = {}
	for _, w in ipairs(muros:GetChildren()) do
		if esMuroLobby(w) then
			muralla(m, w, rng, stats)
			table.insert(esquinas, w)
		end
	end
	-- montones de nieve en las cuatro esquinas interiores del lobby
	local C = require(game.ReplicatedStorage.Config)
	local hx, hz, sz = C.Map.HalfX, C.Map.HalfZ, C.Map.SurZ or C.Map.HalfZ
	for _, c in ipairs({ Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz), Vector3.new(-hx, 0, sz), Vector3.new(hx, 0, sz) }) do
		local dx, dz = c.X > 0 and -1 or 1, c.Z > 0 and -1 or 1
		for k, s in ipairs({ 14, 10, 7 }) do
			part(m, { Name = "MontonEsquina", Shape = Enum.PartType.Ball, Size = Vector3.one * s, Color = k == 2 and P.NieveSombra or P.Nieve, Material = M.Snow,
				CFrame = CFrame.new(c + Vector3.new(dx * (k * 2.5), -s * 0.25, dz * (5 - k))) })
		end
		part(m, { Name = "CristalEsquina", Size = Vector3.new(3, 14, 3), CFrame = CFrame.new(c + Vector3.new(dx * 2.5, 6, dz * 2.5)) * CFrame.Angles(math.rad(dz * 10), 0, math.rad(-dx * 10)),
			Color = P.Hielo, Material = M.Glass, Transparency = 0.15 })
	end
	for _, c in ipairs({ { -hx, -hz }, { hx, -hz }, { -hx, sz }, { hx, sz } }) do
		torreEsquina(m, c[1], c[2], rng, stats)
	end
	m:SetAttribute("Bloques", stats.bloques)
	m:SetAttribute("Pinos", stats.pinos)
	m:SetAttribute("Torres", #stats.torres)
	m.Parent = f
	-- muros del pasillo de carreras: los cuadros naranjas pasan a azul hielo y el remate verde a nieve
	local recolor = 0
	for _, d in ipairs(muros:GetChildren()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			if d.Name == "RemateMuro" then
				d.Color, d.Material = P.Nieve, M.Snow
			elseif d.Size.Y >= 59 then
				d.Color, d.Material = P.AzulOscuro, M.Slate
			else
				local q = d.Position / 12
				if (math.floor(q.X) + math.floor(q.Y) + math.floor(q.Z)) % 2 == 0 then
					d.Color, d.Material = P.AzulClaro, M.Ice
				else
					d.Color, d.Material = P.Azul, M.Slate
				end
			end
			recolor += 1
		end
	end
	m:SetAttribute("PasilloRecoloreado", recolor)
	return m
end

-- =====================================================================
-- FASE C: PARCELAS NAVIDEÑAS
-- Cada parcela tiene al fondo una casita navideña (6 diseños) en el sitio del granero, molino, casa, establo
-- y cobertizo de antes. El estanque se congela, el espantapájaros pasa a muñeco de nieve y el huerto se cubre
-- de nieve. No se toca nada de Map.Granjas.ParcelaN que use PetFarms (CartelDueño, ZonaMascotas, Mascotas,
-- Entrada, Decoracion, Cartel, CartelAforo, Comedero...).
-- =====================================================================
local QUITAR = {
	ParedGranero = true, TejadoGranero = true, PortonGranero = true, AspaPorton = true, VentanaGranero = true, PacaGranero = true,
	TorreMolinoParcela = true, TejadoMolinoParcela = true, EjeMolino = true, AspasMolinoParcela = true, PuertaMolino = true,
	ParedCasa = true, TejadoCasa = true, VentanaCasa = true, PuertaCasa = true, Chimenea = true, MacetaCasa = true, FlorCasa = true,
	ParedEstablo = true, TejadoEstablo = true, MediaPuertaEstablo = true, CruzPuerta = true, HenoEstablo = true, CuerpoCaballo = true,
	CuelloCaballo = true, CabezaCaballo = true, HocicoCaballo = true, CrinCaballo = true, OrejaCaballo = true, OjoCaballo = true,
	ParedCobertizo = true, TejadoCobertizo = true, FrenteCobertizo = true, DintelCobertizo = true, PuertaCobertizo = true, PomoCobertizo = true,
	VentanaCobertizo = true, MangoPala = true, HojaPala = true, CaminoTierra = true,
	Zanahoria = true, HojaZanahoria = true, Lechuga = true, Calabaza = true, Rabito = true,
	PaloEspantapajaros = true, BrazosEspantapajaros = true, CamisaEspantapajaros = true, CabezaEspantapajaros = true, Sombrero = true, CopaSombrero = true,
	Nenufar = true, CuerpoPato = true, CabezaPato = true, PicoPato = true, OjoPato = true,
	TroncoArbolGranja = true, CopaArbolGranja = true,
}

local VENTANA = rgb(255, 214, 120)

local function cajaPared(m, cf, size, color, mat)
	return part(m, { Name = "ParedCasaNavidad", Size = size, CFrame = cf, Color = color, Material = mat, CanCollide = true, CanQuery = true })
end

-- Tejado a dos aguas: cumbrera a lo largo de Z. base = CFrame en el centro de la casa a la altura del alero.
local function tejado(m, base, W, D, h, colTejado, matTejado, colHastial, matHastial, nieve)
	local half = W / 2
	local L = math.sqrt(half * half + h * h)
	local th = math.atan2(h, half)
	for _, s in ipairs({ -1, 1 }) do
		local mid = base * CFrame.new(s * half / 2, h / 2, 0) * CFrame.Angles(0, 0, -s * th)
		part(m, { Name = "TejadoNavidad", Size = Vector3.new(L + 1.6, 0.8, D + 2), CFrame = mid * CFrame.new(0, 0.4, 0), Color = colTejado, Material = matTejado })
		if nieve then
			part(m, { Name = "NieveTejado", Size = Vector3.new(L + 1.2, 0.7, D + 2.2), CFrame = mid * CFrame.new(-s * 0.2, 1.05, 0), Color = P.Nieve, Material = M.Snow })
		end
		-- hastiales (triángulos de pared) delante y detrás
		for _, z in ipairs({ -D / 2, D / 2 }) do
			local w = Instance.new("WedgePart")
			w.Name = "HastialNavidad"
			w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch = true, false, false, false
			w.Size = Vector3.new(0.6, h, half)
			w.CFrame = base * CFrame.new(s * half / 2, h / 2, z) * CFrame.Angles(0, s < 0 and math.pi / 2 or -math.pi / 2, 0)
			w.Color, w.Material = colHastial, matHastial
			w.Parent = m
		end
	end
	if nieve then
		part(m, { Name = "NieveCumbrera", Size = Vector3.new(1.6, 0.9, D + 2.2), CFrame = base * CFrame.new(0, h + 0.85, 0), Color = P.Nieve, Material = M.Snow })
	end
end

local function ventana(m, cf, w, h, marco)
	part(m, { Name = "VentanaNavidad", Size = Vector3.new(w, h, 0.3), CFrame = cf, Color = VENTANA, Material = M.Neon })
	part(m, { Name = "MarcoVentana", Size = Vector3.new(w + 0.5, 0.35, 0.45), CFrame = cf * CFrame.new(0, -h / 2 - 0.1, -0.05), Color = marco })
	part(m, { Name = "MarcoVentana", Size = Vector3.new(w + 0.5, 0.35, 0.45), CFrame = cf * CFrame.new(0, h / 2 + 0.1, -0.05), Color = marco })
	part(m, { Name = "CruzVentana", Size = Vector3.new(0.22, h, 0.4), CFrame = cf * CFrame.new(0, 0, -0.05), Color = marco })
	part(m, { Name = "CruzVentana", Size = Vector3.new(w, 0.22, 0.4), CFrame = cf * CFrame.new(0, 0, -0.05), Color = marco })
	part(m, { Name = "NieveVentana", Size = Vector3.new(w + 0.6, 0.3, 0.7), CFrame = cf * CFrame.new(0, -h / 2 - 0.35, -0.2), Color = P.Nieve, Material = M.Snow })
end

local function chimenea(m, cf, color, mat, soloHumo)
	if not soloHumo then
		part(m, { Name = "ChimeneaNavidad", Size = Vector3.new(2.4, 5, 2.4), CFrame = cf, Color = color, Material = mat })
		part(m, { Name = "BocaChimenea", Size = Vector3.new(2.9, 0.6, 2.9), CFrame = cf * CFrame.new(0, 2.6, 0), Color = rgb(70, 60, 60) })
		part(m, { Name = "NieveChimenea", Size = Vector3.new(3, 0.5, 3), CFrame = cf * CFrame.new(0, 3.05, 0), Color = P.Nieve, Material = M.Snow })
	end
	local emisor = part(m, { Name = "HumoChimenea", Size = Vector3.new(1.5, 0.2, 1.5), CFrame = cf * CFrame.new(0, 3.2, 0), Transparency = 1 })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Rate = 2.5
	pe.Lifetime = NumberRange.new(3, 4.5)
	pe.Speed = NumberRange.new(2, 3)
	pe.SpreadAngle = Vector2.new(12, 12)
	pe.Acceleration = Vector3.new(0.8, 0.6, 0)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	pe.Color = ColorSequence.new(rgb(235, 235, 240))
	pe.LightInfluence = 1
	pe.Parent = emisor
	emisor:AddTag("HumoChimenea")
end

local function campanas(m, cf)
	for _, s in ipairs({ -1, 1 }) do
		local c = cf * CFrame.new(s * 0.7, 0, 0) * CFrame.Angles(0, 0, s * math.rad(14))
		part(m, { Name = "Campana", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.2, CFrame = c, Color = P.Oro, Material = M.Metal })
		part(m, { Name = "BocaCampana", Size = Vector3.new(1.3, 0.3, 1.3), CFrame = c * CFrame.new(0, -0.45, 0), Color = P.Oro, Material = M.Metal })
	end
	part(m, { Name = "LazoCampanas", Size = Vector3.new(1.4, 0.5, 0.3), CFrame = cf * CFrame.new(0, 0.8, 0), Color = P.Rojo })
end

local function farolillo(m, cf)
	part(m, { Name = "PosteFarolillo", Size = Vector3.new(0.5, 6, 0.5), CFrame = cf * CFrame.new(0, 3, 0), Color = rgb(40, 40, 48), Material = M.Metal })
	part(m, { Name = "BaseFarolillo", Size = Vector3.new(1.2, 0.5, 1.2), CFrame = cf * CFrame.new(0, 0.25, 0), Color = rgb(40, 40, 48), Material = M.Metal })
	local luz = part(m, { Name = "Farolillo", Size = Vector3.new(1.1, 1.4, 1.1), CFrame = cf * CFrame.new(0, 6.6, 0), Color = rgb(255, 210, 120), Material = M.Neon })
	part(m, { Name = "TapaFarolillo", Size = Vector3.new(1.5, 0.35, 1.5), CFrame = cf * CFrame.new(0, 7.45, 0), Color = rgb(40, 40, 48), Material = M.Metal })
	part(m, { Name = "NieveFarolillo", Size = Vector3.new(1.3, 0.3, 1.3), CFrame = cf * CFrame.new(0, 7.75, 0), Color = P.Nieve, Material = M.Snow })
	part(m, { Name = "LazoFarolillo", Size = Vector3.new(0.9, 0.5, 0.6), CFrame = cf * CFrame.new(0, 5.6, -0.35), Color = P.Rojo })
	local l = Instance.new("PointLight")
	l.Name = "LuzNoche"
	l.Color = rgb(255, 200, 130)
	l.Range = 14
	l.Brightness = 1
	l.Parent = luz
end

function Navidad.MunecoNieve(parent, cf, s)
	s = s or 1
	local m = Instance.new("Model")
	m.Name = "MunecoNieve"
	local y = 0
	for i, r in ipairs({ 3.2, 2.4, 1.7 }) do
		y += r * s * (i == 1 and 0.5 or 0.8)
		part(m, { Name = "BolaNieve", Shape = Enum.PartType.Ball, Size = Vector3.one * r * s, CFrame = cf * CFrame.new(0, y, 0), Color = P.Nieve, Material = M.Snow })
	end
	local cabeza = cf * CFrame.new(0, y, 0)
	for _, sx in ipairs({ -1, 1 }) do
		part(m, { Name = "OjoMuneco", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3 * s, CFrame = cabeza * CFrame.new(sx * 0.32 * s, 0.25 * s, -0.75 * s), Color = rgb(25, 25, 30) })
		part(m, { Name = "BrazoMuneco", Size = Vector3.new(2.4 * s, 0.22 * s, 0.22 * s), CFrame = cf * CFrame.new(sx * 2.1 * s, 3.6 * s, 0) * CFrame.Angles(0, 0, sx * math.rad(25)), Color = P.Tronco, Material = M.Wood })
	end
	part(m, { Name = "NarizMuneco", Size = Vector3.new(0.25, 0.25, 0.9) * s, CFrame = cabeza * CFrame.new(0, 0, -1.1 * s), Color = rgb(255, 130, 30) })
	part(m, { Name = "BufandaMuneco", Size = Vector3.new(2, 0.45, 2) * s, CFrame = cabeza * CFrame.new(0, -0.8 * s, 0), Color = P.Rojo, Material = M.Fabric })
	part(m, { Name = "PuntaBufanda", Size = Vector3.new(0.5, 1.3, 0.3) * s, CFrame = cabeza * CFrame.new(0.55 * s, -1.4 * s, -0.95 * s), Color = P.Rojo, Material = M.Fabric })
	part(m, { Name = "AlaSombrero", Size = Vector3.new(1.9, 0.2, 1.9) * s, CFrame = cabeza * CFrame.new(0, 0.75 * s, 0), Color = rgb(30, 30, 36) })
	part(m, { Name = "CopaSombreroM", Size = Vector3.new(1.2, 1.2, 1.2) * s, CFrame = cabeza * CFrame.new(0, 1.4 * s, 0), Color = rgb(30, 30, 36) })
	part(m, { Name = "CintaSombrero", Size = Vector3.new(1.25, 0.3, 1.25) * s, CFrame = cabeza * CFrame.new(0, 1 * s, 0), Color = P.Rojo })
	for k = 0, 2 do
		part(m, { Name = "BotonMuneco", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3 * s, CFrame = cf * CFrame.new(0, (3.6 - k * 0.6) * s, -1.15 * s), Color = rgb(25, 25, 30) })
	end
	m.Parent = parent
	return m
end

function Navidad.ArbolNavidad(parent, cf, s)
	local m = Navidad.Pino(parent, cf, s, true)
	m.Name = "ArbolNavidad"
	local rng = Random.new(math.floor(cf.X * 7 + cf.Z * 13))
	local conico = m:FindFirstChild("Ancla", true) ~= nil -- pino de malla (Blender): bolas sobre el cono
	for i = 1, conico and 18 or 14 do
		if conico then
			local y = rng:NextNumber(2.0, 8.2)
			local r = math.max(0.8, 4.3 - (y - 1.6) * 0.45) * 0.86
			local a = (i / 18) * math.pi * 2 * 3 + rng:NextNumber(-0.3, 0.3)
			local b = part(m, { Name = "BolaArbol", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6 * s, CFrame = cf * CFrame.new(math.cos(a) * r * s, y * s, math.sin(a) * r * s),
				Color = BULBS[(i % #BULBS) + 1], Material = M.Neon })
			b:AddTag("LuzNavidad")
			continue
		end
		local tier = rng:NextInteger(1, 3)
		local w = ({ 7.5, 5.6, 3.6 })[tier] * s
		local y = (2.2 + (tier - 1) * 3.2 * 0.82 + rng:NextNumber(0.6, 2.6)) * s
		local side = rng:NextInteger(1, 4)
		local off = ({ Vector3.new(w / 2, 0, rng:NextNumber(-w / 2.5, w / 2.5)), Vector3.new(-w / 2, 0, rng:NextNumber(-w / 2.5, w / 2.5)),
			Vector3.new(rng:NextNumber(-w / 2.5, w / 2.5), 0, w / 2), Vector3.new(rng:NextNumber(-w / 2.5, w / 2.5), 0, -w / 2) })[side]
		local b = part(m, { Name = "BolaArbol", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6 * s, CFrame = cf * CFrame.new(off + Vector3.new(0, y, 0)),
			Color = BULBS[(i % #BULBS) + 1], Material = M.Neon })
		b:AddTag("LuzNavidad")
	end
	for k = 1, 3 do
		Navidad.Regalo(m, cf * CFrame.new(math.cos(k * 2.1) * 3.4 * s, 0, math.sin(k * 2.1) * 3.4 * s) * CFrame.Angles(0, k, 0), 1.3 * s,
			({ P.Rojo, rgb(60, 120, 230), rgb(90, 190, 90) })[k], ({ P.Oro, P.Nieve, P.Rojo })[k])
	end
	return m
end

-- Seis diseños. base: CFrame en el suelo en el centro de la casa, con la fachada hacia -Z (la entrada de la parcela).
local DISENOS = {}
local W, D = 20, 11

-- Casas hechas en Blender (ServerStorage.CasasNavidad.CasaNavidadN): paredes, vigas, tejado, nieve y chimenea
-- en mallas. Si no están, se construyen con piezas como antes. Colores y materiales por grupo:
local disenoActual = 1
local COLORES_MALLA = {
	[1] = { Pared = { rgb(150, 98, 58), M.Wood }, Detalle = { rgb(92, 58, 34), M.Wood }, Tejado = { rgb(244, 190, 52), M.WoodPlanks }, Chimenea = { rgb(150, 70, 55), M.Brick } },
	[2] = { Pared = { rgb(176, 62, 52), M.SmoothPlastic }, Detalle = { rgb(232, 228, 222), M.Concrete }, Tejado = { rgb(250, 200, 70), M.Metal }, Chimenea = { rgb(150, 70, 55), M.SmoothPlastic } },
	[3] = { Pared = { rgb(110, 72, 44), M.Wood }, Detalle = { rgb(70, 46, 30), M.Wood }, Zocalo = { rgb(130, 130, 138), M.Slate }, Tejado = { rgb(84, 56, 40), M.WoodPlanks }, Chimenea = { rgb(125, 125, 132), M.Slate } },
	[4] = { Pared = { rgb(196, 140, 84), M.WoodPlanks }, Detalle = { rgb(150, 40, 40), M.Wood }, Tejado = { rgb(250, 196, 50), M.SmoothPlastic }, Chimenea = { rgb(150, 70, 55), M.Brick } },
	[5] = { Pared = { rgb(170, 220, 252), M.Ice }, Detalle = { rgb(110, 170, 230), M.Ice }, Tejado = { rgb(120, 190, 246), M.Glass } },
	[6] = { Pared = { rgb(140, 88, 56), M.WoodPlanks }, Detalle = { rgb(95, 58, 36), M.Wood }, Tejado = { rgb(200, 40, 50), M.SmoothPlastic }, Chimenea = { rgb(150, 70, 55), M.Brick } },
}
local SOLIDOS = { Pared = true, Detalle = true, Zocalo = true, Tejado = true }
local function mallaCasa(m, base)
	local ss = game:GetService("ServerStorage"):FindFirstChild("CasasNavidad")
	local molde = ss and ss:FindFirstChild("CasaNavidad" .. disenoActual)
	if not molde then
		return false
	end
	local c = molde:Clone()
	local cols = COLORES_MALLA[disenoActual] or {}
	for _, p in ipairs(c:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
			local g = p.Name
			if g == "Ancla" then
				p.Transparency = 1
			elseif g == "Nieve" then
				p.Color, p.Material = P.Nieve, M.Snow
			elseif g == "Hielo" then
				p.Color, p.Material, p.Transparency = rgb(205, 235, 255), M.Ice, 0.1
			elseif cols[g] then
				p.Color, p.Material = cols[g][1], cols[g][2]
			end
			p.CanCollide = SOLIDOS[g] == true
			p.CanQuery = SOLIDOS[g] == true
			p.CanTouch = false
			p.CastShadow = g ~= "Hielo" and g ~= "Ancla"
		end
	end
	c:PivotTo(base)
	c.Name = "CasaMalla"
	c.Parent = m
	return true
end

local function casaBase(m, base, o)
	local H = o.H or 9
	local conMalla = mallaCasa(m, base)
	if conMalla then
		o = table.clone(o)
		o.zocalo = nil
	end
	if conMalla then
		-- (paredes, vigas y tejado van en la malla)
	elseif o.zocalo then
		cajaPared(m, base * CFrame.new(0, 1.6, 0), Vector3.new(W + 0.6, 3.2, D + 0.6), o.zocalo[1], o.zocalo[2])
	end
	if not conMalla then
	cajaPared(m, base * CFrame.new(0, H / 2, 0), Vector3.new(W, H, D), o.pared, o.mat)
	end
	-- esquinas de viga
	for _, sx in ipairs(conMalla and {} or { -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part(m, { Name = "VigaEsquina", Size = Vector3.new(1, H, 1), CFrame = base * CFrame.new(sx * W / 2, H / 2, sz * D / 2), Color = o.viga or P.Tronco, Material = M.Wood })
		end
	end
	if not conMalla then
		part(m, { Name = "VigaAlero", Size = Vector3.new(W + 1, 0.8, 0.8), CFrame = base * CFrame.new(0, H - 0.4, -D / 2 - 0.2), Color = o.viga or P.Tronco, Material = M.Wood })
		tejado(m, base * CFrame.new(0, H, 0), W, D, o.alto or 6, o.tejado, o.matTejado or M.SmoothPlastic, o.hastial or o.pared, o.matHastial or o.mat, true)
	end
	-- puerta con corona y campanas
	local fz = -D / 2 - 0.2
	part(m, { Name = "MarcoPuerta", Size = Vector3.new(4.6, 7, 0.5), CFrame = base * CFrame.new(0, 3.5, fz), Color = o.marco or P.Nieve })
	local puerta = part(m, { Name = "PuertaNavidad", Size = Vector3.new(3.6, 6.4, 0.5), CFrame = base * CFrame.new(0, 3.2, fz - 0.15), Color = o.puerta or rgb(120, 40, 40), Material = M.Wood })
	part(m, { Name = "PomoPuerta", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.4, CFrame = puerta.CFrame * CFrame.new(1.2, 0, -0.35), Color = P.Oro, Material = M.Metal })
	Navidad.Corona(m, base * CFrame.new(0, 4.4, fz - 0.6), 0.95)
	campanas(m, base * CFrame.new(0, H + 1.4, fz - 0.6))
	part(m, { Name = "Felpudo", Size = Vector3.new(4, 0.15, 2), CFrame = base * CFrame.new(0, 0.08, fz - 1.4), Color = P.Rojo, Material = M.Fabric })
	-- ventanas
	for _, sx in ipairs({ -1, 1 }) do
		ventana(m, base * CFrame.new(sx * 6, 4.6, fz - 0.05), 3, 2.8, o.marco or P.Nieve)
	end
	-- guirnalda con luces bajo el alero
	Navidad.Guirnalda(m, (base * CFrame.new(-W / 2, H - 0.9, fz - 0.7)).Position, (base * CFrame.new(W / 2, H - 0.9, fz - 0.7)).Position, 1.4, true)
	if o.chimenea ~= false then
		chimenea(m, base * CFrame.new(W / 4, H + (o.alto or 6) * 0.55 + 1.5, D / 5), o.colChimenea or rgb(150, 70, 55), o.matChimenea or M.Brick, conMalla)
	end
	-- cartel con el dueño encima de la puerta
	local cartel = part(m, { Name = "CartelCasa", Size = Vector3.new(11, 2.4, 0.4), CFrame = base * CFrame.new(0, H + 3.4, -D / 2 - 0.9), Color = o.cartel or rgb(60, 36, 24), Material = M.Wood })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.2
	sg.Parent = cartel
	local t = Instance.new("TextLabel")
	t.Name = "TextoCasa"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = rgb(255, 255, 255)
	t.TextStrokeTransparency = 0.4
	t.Text = "🎄 Casa libre"
	t.Parent = sg
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0.03, 0), UDim.new(0.03, 0), UDim.new(0.06, 0), UDim.new(0.06, 0)
	pad.Parent = t
	part(m, { Name = "NieveCartel", Size = Vector3.new(11.2, 0.35, 0.8), CFrame = cartel.CFrame * CFrame.new(0, 1.05, 0), Color = P.Nieve, Material = M.Snow })
	return H, fz
end

-- 1: casa de madera navideña
DISENOS[1] = function(m, base)
	casaBase(m, base, { pared = rgb(150, 98, 58), mat = M.WoodPlanks, tejado = rgb(244, 190, 52), viga = rgb(92, 58, 34), puerta = rgb(150, 40, 40) })
end
-- 2: casa de ladrillo con tejado dorado
DISENOS[2] = function(m, base)
	local H, fz = casaBase(m, base, { pared = rgb(176, 62, 52), mat = M.Brick, tejado = rgb(250, 200, 70), matTejado = M.Metal, viga = rgb(235, 235, 240),
		marco = rgb(245, 245, 250), puerta = rgb(40, 90, 60), hastial = rgb(176, 62, 52), matHastial = M.Brick })
	for _, sx in ipairs({ -1, 1 }) do
		part(m, { Name = "MacetaInvierno", Size = Vector3.new(1.6, 1.4, 1.6), CFrame = base * CFrame.new(sx * 3.2, 0.7, fz - 1.4), Color = rgb(120, 70, 50) })
		Navidad.Pino(m, base * CFrame.new(sx * 3.2, 1.3, fz - 1.4), 0.35)
	end
end
-- 3: refugio de montaña de piedra y madera
DISENOS[3] = function(m, base)
	casaBase(m, base, { pared = rgb(110, 72, 44), mat = M.Wood, zocalo = { rgb(130, 130, 138), M.Cobblestone }, tejado = rgb(84, 56, 40), matTejado = M.WoodPlanks,
		viga = rgb(70, 46, 30), alto = 7.5, colChimenea = rgb(125, 125, 132), matChimenea = M.Cobblestone, puerta = rgb(90, 56, 34) })
	for k = 1, 3 do
		part(m, { Name = "Lena", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 0.9, 0.9), CFrame = base * CFrame.new(W / 2 + 1.4, 0.45 + (k - 1) * 0.85, -2 + k * 0.4) * CFrame.Angles(0, math.rad(90), 0),
			Color = rgb(120, 80, 50), Material = M.Wood })
	end
	part(m, { Name = "NieveLena", Size = Vector3.new(1.4, 0.3, 3.2), CFrame = base * CFrame.new(W / 2 + 1.4, 2.6, -1.2), Color = P.Nieve, Material = M.Snow })
end
-- 4: taller navideño de regalos
DISENOS[4] = function(m, base)
	local H, fz = casaBase(m, base, { pared = rgb(196, 140, 84), mat = M.WoodPlanks, tejado = rgb(250, 196, 50), viga = rgb(150, 40, 40), puerta = rgb(200, 50, 50),
		marco = rgb(255, 214, 90), chimenea = true })
	-- toldo de rayas rojas y blancas
	for i = 0, 7 do
		part(m, { Name = "ToldoTaller", Size = Vector3.new(W / 8, 0.3, 3.2), CFrame = base * CFrame.new(-W / 2 + (i + 0.5) * W / 8, H - 1.6, fz - 1.4) * CFrame.Angles(math.rad(-22), 0, 0),
			Color = i % 2 == 0 and P.Rojo or P.Nieve, Material = M.Fabric })
	end
	-- mostrador con regalos a cada lado de la puerta
	for _, sx in ipairs({ -1, 1 }) do
		part(m, { Name = "MostradorTaller", Size = Vector3.new(5, 2.4, 1.6), CFrame = base * CFrame.new(sx * 6, 1.2, fz - 1.3), Color = rgb(130, 80, 45), Material = M.WoodPlanks })
		for k = 0, 2 do
			Navidad.Regalo(m, base * CFrame.new(sx * 6 + (k - 1) * 1.5, 2.4, fz - 1.3) * CFrame.Angles(0, k * 0.4, 0), 1.1, BULBS[(k + (sx > 0 and 2 or 0)) % #BULBS + 1], P.Oro)
		end
	end
	-- regalos gigantes en el tejado
	Navidad.Regalo(m, base * CFrame.new(-W / 4, H + 3.3, -0.5) * CFrame.Angles(0, 0.3, 0), 2.2, rgb(70, 140, 230), P.Oro)
end
-- 5: casa de hielo y cristales
DISENOS[5] = function(m, base)
	casaBase(m, base, { pared = rgb(170, 220, 252), mat = M.Ice, tejado = rgb(120, 190, 246), matTejado = M.Glass, viga = rgb(110, 170, 230), marco = rgb(220, 244, 255),
		puerta = rgb(80, 150, 220), hastial = rgb(170, 220, 252), matHastial = M.Ice, chimenea = false, cartel = rgb(40, 90, 160) })
	for k, c in ipairs({ { -6, 4.5, 10 }, { -3, 2.5, 7 }, { 4, 3, 8 }, { 7, 1.5, 6 } }) do
		part(m, { Name = "CristalCasa", Size = Vector3.new(1.8, c[3], 1.8), CFrame = base * CFrame.new(c[1], 9 + c[2], 1) * CFrame.Angles(0, math.rad(45), math.rad((k % 2 == 0) and 14 or -12)),
			Color = k % 2 == 0 and P.Hielo or rgb(140, 210, 255), Material = M.Glass, Transparency = 0.15 })
	end
	local brillo = part(m, { Name = "LuzHielo", Size = Vector3.one, Transparency = 1, CFrame = base * CFrame.new(0, 5, -D / 2 - 3) })
	local l = Instance.new("PointLight")
	l.Color = rgb(130, 200, 255)
	l.Range = 16
	l.Brightness = 1.6
	l.Parent = brillo
end
-- 6: edificio de fantasía con detalles luminosos
DISENOS[6] = function(m, base)
	local H, fz = casaBase(m, base, { pared = rgb(140, 88, 56), mat = M.WoodPlanks, tejado = rgb(200, 40, 50), viga = rgb(255, 200, 60), marco = rgb(140, 90, 255),
		puerta = rgb(90, 40, 140) })
	-- torrecilla con tejado puntiagudo y estrella
	local t = base * CFrame.new(0, H + 5.2, 0.5)
	cajaPared(m, t, Vector3.new(5, 4, 5), rgb(150, 96, 60), M.WoodPlanks)
	ventana(m, t * CFrame.new(0, 0.2, -2.6), 1.8, 1.8, rgb(255, 200, 60))
	for k = 1, 3 do
		local s = 6.4 - k * 1.7
		part(m, { Name = "PicoTorre", Size = Vector3.new(s, 1.5, s), CFrame = t * CFrame.new(0, 2 + k * 1.4, 0) * CFrame.Angles(0, math.rad(45), 0), Color = k % 2 == 0 and rgb(220, 50, 60) or rgb(190, 30, 45) })
	end
	local estrella = part(m, { Name = "EstrellaCasa", Size = Vector3.new(2, 2, 0.5), CFrame = t * CFrame.new(0, 8.4, 0) * CFrame.Angles(0, 0, math.rad(45)), Color = P.Oro, Material = M.Neon })
	estrella:AddTag("GiraNavidad")
	-- marco de puerta luminoso
	for _, sx in ipairs({ -1, 1 }) do
		part(m, { Name = "NeonPuerta", Size = Vector3.new(0.4, 7.2, 0.4), CFrame = base * CFrame.new(sx * 2.5, 3.6, fz - 0.55), Color = rgb(120, 255, 170), Material = M.Neon })
	end
	part(m, { Name = "NeonPuerta", Size = Vector3.new(5.4, 0.4, 0.4), CFrame = base * CFrame.new(0, 7.2, fz - 0.55), Color = rgb(120, 255, 170), Material = M.Neon })
	part(m, { Name = "AlfombraFantasia", Size = Vector3.new(3.4, 0.12, 6), CFrame = base * CFrame.new(0, 0.07, fz - 3.2), Color = rgb(200, 40, 60), Material = M.Fabric })
end
Navidad.Disenos = DISENOS

function Navidad.Parcelas(map)
	local granjas = map:FindFirstChild("Granjas")
	if not granjas then
		return
	end
	local f = map:FindFirstChild("Navidad") or Instance.new("Folder")
	f.Name = "Navidad"
	f.Parent = map
	local todo = Instance.new("Folder")
	todo.Name = "ParcelasNavidad"
	local decos = map:FindFirstChild("ZonasLobby") and map.ZonasLobby:FindFirstChild("GranjasDeco")
	local hechas = 0
	for _, plot in ipairs(granjas:GetChildren()) do
		local idx = plot:GetAttribute("Plot")
		local zona = plot:FindFirstChild("ZonaMascotas")
		local entrada = plot:FindFirstChild("Entrada")
		if idx and zona and entrada then
			local cx = zona.Position.X
			local zFondo = zona.Position.Z + zona.Size.Z / 2 -- fin de la zona de paseo de las criaturas
			local ze = entrada.Position.Z
			local m = Instance.new("Model")
			m.Name = "CasaNavidad_" .. idx
			local diseno = ((idx - 1) % #DISENOS) + 1
			m:SetAttribute("Diseno", diseno)
			-- 1) fuera granero, molino, casa vieja, establo y cobertizo; huerto nevado; estanque helado
			local deco = decos and decos:FindFirstChild("Deco_" .. plot.Name)
			local espanta
			if deco then
				for _, d in ipairs(deco:GetDescendants()) do
					if d.Name == "CabezaEspantapajaros" then
						espanta = d.Position
					end
				end
				for _, d in ipairs(deco:GetChildren()) do
					if QUITAR[d.Name] then
						d:Destroy()
					elseif d.Name == "SurcoHuerto" then
						-- huerto de invierno: los surcos desaparecen y quedan pinitos nevados
						local c = d.Position
						d:Destroy()
						for k = -1, 1, 2 do
							Navidad.Pino(m, CFrame.new(c.X, 0, c.Z + k * 3.5), 0.32)
						end
					elseif d.Name == "BordeHuerto" then
						d.Color, d.Material = rgb(110, 76, 50), M.WoodPlanks
					elseif d.Name == "AguaEstanque" then
						d.Color, d.Material, d.Transparency = rgb(170, 220, 250), M.Ice, 0
						d.Reflectance = 0.15
					elseif d.Name == "OrillaEstanque" then
						d.Color = P.NieveSombra
						d.Material = M.Snow
					elseif d.Name == "TechoCabina" then
						part(m, { Name = "NieveTractor", Size = d.Size + Vector3.new(0.2, 0.2, 0.2), CFrame = d.CFrame * CFrame.new(0, d.Size.Y / 2 + 0.15, 0), Color = P.Nieve, Material = M.Snow })
					end
				end
			end
			-- 2) la casita al fondo, mirando a la entrada
			local base = CFrame.new(cx, 0, zFondo + 1.5 + D / 2)
			disenoActual = diseno
			DISENOS[diseno](m, base)
			-- 3) árbol de Navidad, muñeco de nieve y regalos (fuera del paso de las criaturas y de la entrada)
			Navidad.ArbolNavidad(m, CFrame.new(cx - 16, 0, zFondo + 4), 0.7)
			Navidad.MunecoNieve(m, espanta and CFrame.new(espanta.X, 0, espanta.Z) * CFrame.Angles(0, math.pi, 0) or CFrame.new(cx + 13, 0, zFondo - 3) * CFrame.Angles(0, math.pi, 0), 0.9)
			for k = 1, 3 do
				Navidad.Regalo(m, CFrame.new(cx + 11.2 + k * 1.7, 0, zFondo + 10 - k * 1.2) * CFrame.Angles(0, k * 0.7, 0), 1.2 + (k % 2) * 0.4, BULBS[k], P.Oro)
			end
			-- 4) entrada: farolillos a los lados del sendero y guirnalda sobre el cartel del dueño
			for _, sx in ipairs({ -1, 1 }) do
				farolillo(m, CFrame.new(cx + sx * 4.6, 0, ze - 1))
			end
			local cd = plot:FindFirstChild("CartelDueño")
			if cd then
				local a = cd.CFrame * CFrame.new(-cd.Size.X / 2, cd.Size.Y / 2 + 0.3, 0)
				local b = cd.CFrame * CFrame.new(cd.Size.X / 2, cd.Size.Y / 2 + 0.3, 0)
				Navidad.Guirnalda(m, a.Position, b.Position, 0.01, true)
				part(m, { Name = "NieveCartelDueno", Size = Vector3.new(cd.Size.X + 0.4, 0.45, cd.Size.Z + 0.6), CFrame = cd.CFrame * CFrame.new(0, cd.Size.Y / 2 + 0.2, 0), Color = P.Nieve, Material = M.Snow })
				Navidad.Corona(m, cd.CFrame * CFrame.new(-cd.Size.X / 2 - 1.6, 0, -0.4), 1)
				Navidad.Corona(m, cd.CFrame * CFrame.new(cd.Size.X / 2 + 1.6, 0, -0.4), 1)
				-- el cartel de la casa repite el del dueño (PetFarms solo escribe en CartelDueño)
				local src = cd:FindFirstChildWhichIsA("TextLabel", true)
				local dst = m:FindFirstChild("TextoCasa", true)
				if src and dst then
					local function copia()
						local t = src.Text
						if t:find("libre") then
							dst.Text = "🎄 Casa libre"
						else
							-- "🐾 Granja de Nombre" -> "🎄 Nombre" (el nombre se lee mejor de lejos)
							local nombre = t:match("[Gg]ranja de (.+)$")
							dst.Text = nombre and ("🎄 " .. nombre) or t
						end
					end
					copia()
					src:GetPropertyChangedSignal("Text"):Connect(copia)
				end
			end
			m.Parent = todo
			hechas += 1
		end
	end
	todo:SetAttribute("Casas", hechas)
	todo.Parent = f
	return todo
end

-- =====================================================================
-- FASE D: AMBIENTACIÓN NAVIDEÑA DE TODO EL MAPA
-- Suelo nevado (terreno del lobby y colinas), árboles con nieve, setos nevados, sin flores ni mariposas,
-- farolas con lazo, bastones de caramelo, pinos, árboles de Navidad, muñecos y regalos repartidos solo en
-- césped libre (se comprueba con rayos y cajas que no haya nada). La nieve que cae, el parpadeo de las luces,
-- el viento y las campanas van en el cliente (NavidadCliente y Ambiente).
-- =====================================================================
function Navidad.Baston(parent, cf, alto)
	alto = alto or 6
	local m = Instance.new("Model")
	m.Name = "BastonCaramelo"
	local n = 6
	local seg = alto / n
	for i = 1, n do
		part(m, { Name = "Baston", Size = Vector3.new(0.7, seg, 0.7), CFrame = cf * CFrame.new(0, (i - 0.5) * seg, 0), Color = i % 2 == 0 and P.Rojo or P.Nieve })
	end
	-- gancho: 4 tramos girando
	local r = 0.9
	for k = 1, 4 do
		local a = k / 4 * math.pi
		part(m, { Name = "Baston", Size = Vector3.new(0.7, 0.75, 0.7), CFrame = cf * CFrame.new(r - math.cos(a) * r, alto + math.sin(a) * r * 0.9, 0) * CFrame.Angles(0, 0, -a + math.pi / 2),
			Color = k % 2 == 0 and P.Rojo or P.Nieve })
	end
	m.Parent = parent
	return m
end

local function terrenoNevado()
	local T = workspace.Terrain
	local hechos = 0
	for x = -896, 895, 256 do
		for z = -140, 1000, 256 do
			local r = Region3.new(Vector3.new(x, -64, z), Vector3.new(x + 256, 192, math.min(z + 256, 1016))):ExpandToGrid(4)
			pcall(function()
				T:ReplaceMaterial(r, 4, Enum.Material.Grass, Enum.Material.Snow)
				T:ReplaceMaterial(r, 4, Enum.Material.LeafyGrass, Enum.Material.Snow)
			end)
			hechos += 1
		end
		task.wait()
	end
	pcall(function()
		T:SetMaterialColor(Enum.Material.Snow, rgb(236, 243, 252))
	end)
	return hechos
end

local VERDE_INVIERNO = rgb(44, 104, 78)
local function invernizar(map, f)
	local nieves = Instance.new("Folder")
	nieves.Name = "NieveSobreCosas"
	local c = { copas = 0, setos = 0, flores = 0, techos = 0 }
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsDescendantOf(f) and not d:IsDescendantOf(map.Pasillo) and not d:FindFirstAncestor("Decoracion") then
			local n = d.Name
			if (n == "Copa" or n == "Arbusto" or n == "CopaArbolGranja" or n == "HojaArco") and d:IsA("Part") and d.Shape ~= Enum.PartType.Block then
				d.Color = VERDE_INVIERNO:Lerp(d.Color, 0.25)
				local s = math.min(d.Size.X, d.Size.Y, d.Size.Z)
				local ejeVertical = d.Shape == Enum.PartType.Cylinder and math.abs(d.CFrame.RightVector.Y) > 0.9
				if ejeVertical and plantilla("CapaNieveCopa") then
					-- piso cilíndrico de los árboles por capas: gorro de nieve sobre la cara de arriba
					local diam = math.min(d.Size.Y, d.Size.Z)
					local H = math.clamp(diam * 0.16, 0.9, 1.8)
					local top = d.Position.Y + d.Size.X / 2
					malla("CapaNieveCopa", nieves, { Name = "NieveCopa", Size = Vector3.new(diam * 1.04, H, diam * 1.04),
						CFrame = CFrame.new(d.Position.X, top - 0.05 + H * 0.25, d.Position.Z) * CFrame.Angles(0, math.rad((d.Position.Z * 41) % 360), 0),
						Color = P.Nieve, Material = M.Snow, CastShadow = false })
					c.copas += 1
				elseif s >= 2.4 and plantilla("CapaNieveCopa") then
					-- cúpula de nieve hecha en Blender que abraza la parte de arriba de la copa (con goterones)
					local H = s * 0.51
					malla("CapaNieveCopa", nieves, { Name = "NieveCopa", Size = Vector3.new(s * 1.04, H, s * 1.04),
						CFrame = CFrame.new(d.Position + Vector3.new(0, s * 0.18 + H * 0.25, 0)) * CFrame.Angles(0, math.rad((d.Position.X * 37) % 360), 0),
						Color = P.Nieve, Material = M.Snow, CastShadow = false })
					c.copas += 1
				elseif s >= 2.4 then
					part(nieves, { Name = "NieveCopa", Shape = Enum.PartType.Ball, Size = Vector3.one * s * 0.72, CFrame = CFrame.new(d.Position + Vector3.new(0, s * 0.24, 0)),
						Color = P.Nieve, Material = M.Snow })
					c.copas += 1
				end
			elseif n == "Seto" or n == "SetoParque" or n == "SetoMurete" then
				part(nieves, { Name = "NieveSeto", Size = Vector3.new(d.Size.X + 0.2, 0.6, d.Size.Z + 0.2), CFrame = d.CFrame * CFrame.new(0, d.Size.Y / 2 + 0.25, 0),
					Color = P.Nieve, Material = M.Snow })
				c.setos += 1
			elseif n == "Flor" or n == "FlorSilvestre" or n == "Tallo" or n == "FlorArco" or n == "FloresMirador" or n == "Mariposas" then
				d:Destroy()
				c.flores += 1
			elseif (n:find("Techo") or n:find("Cornisa")) and d.Size.Y <= 2.5 and d.Size.X >= 4 and d.Size.Z >= 4 and d.Transparency < 0.5 then
				local up = d.CFrame.UpVector
				if up.Y > 0.95 then
					part(nieves, { Name = "NieveTecho", Size = Vector3.new(d.Size.X - 0.2, 0.7, d.Size.Z - 0.2), CFrame = d.CFrame * CFrame.new(0, d.Size.Y / 2 + 0.3, 0),
						Color = P.Nieve, Material = M.Snow })
					c.techos += 1
				end
			end
		end
	end
	-- farolas del lobby: nieve encima y lazo rojo
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("Model") and (d.Name == "Farola") and not d:IsDescendantOf(f) then
			local cf, size = d:GetBoundingBox()
			part(nieves, { Name = "NieveFarola", Size = Vector3.new(math.min(size.X, 2.4), 0.4, math.min(size.Z, 2.4)), CFrame = CFrame.new(cf.Position + Vector3.new(0, size.Y / 2 + 0.2, 0)),
				Color = P.Nieve, Material = M.Snow })
			part(nieves, { Name = "LazoFarola", Size = Vector3.new(1.4, 0.7, 0.5), CFrame = CFrame.new(cf.Position + Vector3.new(0, size.Y * 0.05, 0)), Color = P.Rojo })
		end
	end
	-- líquenes y patos fuera: el agua de los estanques de las granjas compradas (Deco) se queda
	for _, l in ipairs(map:GetDescendants()) do
		if l:IsA("ParticleEmitter") and l.Parent and (l.Parent.Name == "Mariposas") then
			l.Enabled = false
		end
	end
	nieves.Parent = f
	return c
end

-- ¿Hay césped libre (terreno) en este punto, sin piezas alrededor?
local function libre(map, f, pos, radio)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { f }
	local hit = workspace:Raycast(pos + Vector3.new(0, 90, 0), Vector3.new(0, -140, 0), rp)
	if not hit or hit.Instance ~= workspace.Terrain or hit.Position.Y > 3 or hit.Position.Y < -2 then
		return nil
	end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { f, workspace.Terrain }
	local cajas = workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.new(0, 7, 0)), Vector3.new(radio * 2, 13, radio * 2), op)
	for _, p in ipairs(cajas) do
		if p.Transparency < 1 or p.CanCollide then
			return nil
		end
	end
	return hit.Position
end

local function decorarLobby(map, f)
	local m = Instance.new("Model")
	m.Name = "DecoNavidadLobby"
	m.Parent = f
	local C = require(game.ReplicatedStorage.Config)
	local hx, hz, sz = C.Map.HalfX, C.Map.HalfZ, C.Map.SurZ or C.Map.HalfZ
	local rng = Random.new(2512)
	local puestos = { pinos = 0, arboles = 0, munecos = 0, regalos = 0, bastones = 0 }
	local usados = {}
	local function lejos(p, d)
		for _, q in ipairs(usados) do
			if (q - p).Magnitude < d then
				return false
			end
		end
		return true
	end
	local centro = Vector3.new(2, 0, -50) -- plaza central: se deja despejada
	-- dentro de las parcelas no se pone nada (ahí van las casitas, las mascotas y la decoración que compra el jugador)
	local rects = {}
	local granjas = map:FindFirstChild("Granjas")
	for _, pc in ipairs(granjas and granjas:GetChildren() or {}) do
		local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, d in ipairs(pc:GetDescendants()) do
			if d:IsA("BasePart") then
				mn = mn:Min(d.Position - d.Size / 2)
				mx = mx:Max(d.Position + d.Size / 2)
			end
		end
		if mn.X < mx.X then
			table.insert(rects, { mn - Vector3.new(4, 0, 4), mx + Vector3.new(4, 0, 4) })
		end
	end
	local function enParcela(p)
		for _, r in ipairs(rects) do
			if p.X > r[1].X and p.X < r[2].X and p.Z > r[1].Z and p.Z < r[2].Z then
				return true
			end
		end
		return false
	end
	local cand = {}
	for x = -hx + 10, hx - 10, 9 do
		for z = -hz + 10, sz - 10, 9 do
			table.insert(cand, Vector3.new(x + rng:NextNumber(-3, 3), 0, z + rng:NextNumber(-3, 3)))
		end
	end
	-- barajar
	for i = #cand, 2, -1 do
		local j = rng:NextInteger(1, i)
		cand[i], cand[j] = cand[j], cand[i]
	end
	local comprobados = 0
	for _, c in ipairs(cand) do
		if (Vector3.new(c.X, 0, c.Z) - centro).Magnitude > 30 and not enParcela(c)
			and not (math.abs(c.X - centro.X) < 20 and c.Z < centro.Z) then -- el paso de la plaza al lanzador queda libre
			local pos = libre(map, f, c, 5)
			comprobados += 1
			if pos and lejos(pos, 13) then
				local r = rng:NextNumber()
				local giro = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				if puestos.arboles < 6 and r < 0.12 then
					Navidad.ArbolNavidad(m, CFrame.new(pos) * giro, 1.1)
					puestos.arboles += 1
				elseif puestos.munecos < 6 and r < 0.24 then
					local look = CFrame.lookAt(pos, Vector3.new(centro.X, pos.Y, centro.Z))
					Navidad.MunecoNieve(m, look, 1.1)
					puestos.munecos += 1
				elseif puestos.regalos < 8 and r < 0.38 then
					for k = 1, 3 do
						local b = Navidad.Regalo(m, CFrame.new(pos + Vector3.new(math.cos(k * 2.2) * 1.6, 0, math.sin(k * 2.2) * 1.6)) * CFrame.Angles(0, k, 0), rng:NextNumber(1.2, 2), BULBS[rng:NextInteger(1, #BULBS)], k == 2 and P.Nieve or P.Oro)
						if k == 1 then
							b:AddTag("BrilloRegalo")
						end
					end
					puestos.regalos += 1
				elseif puestos.bastones < 10 and r < 0.5 then
					Navidad.Baston(m, CFrame.new(pos) * giro, rng:NextNumber(5, 7))
					puestos.bastones += 1
				elseif puestos.pinos < 55 then
					Navidad.Pino(m, CFrame.new(pos) * giro, rng:NextNumber(0.8, 1.3), false, rng)
					puestos.pinos += 1
				else
					continue
				end
				table.insert(usados, pos)
			end
			if comprobados % 60 == 0 then
				task.wait()
			end
		end
	end
	for k, v in pairs(puestos) do
		m:SetAttribute(k, v)
	end
	-- (el arco de entrada al pasillo es muy alto: la guirnalda quedaba flotando, así que no se decora)
	local ent = nil
	if ent then
		local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, p in ipairs(ent:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 then
				mn = mn:Min(p.Position - p.Size / 2)
				mx = mx:Max(p.Position + p.Size / 2)
			end
		end
		local cf, size = CFrame.new((mn + mx) / 2), mx - mn
		local y = cf.Y + size.Y / 2 - 1
		local zf = cf.Z + size.Z / 2 + 0.6
		Navidad.Guirnalda(m, Vector3.new(cf.X - size.X / 2 + 2, y, zf), Vector3.new(cf.X + size.X / 2 - 2, y, zf), 3, true)
		for _, sx in ipairs({ -1, 1 }) do
			Navidad.Corona(m, CFrame.new(cf.X + sx * (size.X / 2 - 6), y - 6, zf) * CFrame.Angles(0, math.pi, 0), 2.4)
		end
	end
	return puestos
end

function Navidad.Ambiente(map)
	local f = map:FindFirstChild("Navidad") or Instance.new("Folder")
	f.Name = "Navidad"
	f.Parent = map
	local c = invernizar(map, f)
	local t = terrenoNevado()
	local d = decorarLobby(map, f)
	f:SetAttribute("Copas", c.copas)
	f:SetAttribute("Flores", c.flores)
	f:SetAttribute("Techos", c.techos)
	f:SetAttribute("TerrenoTrozos", t)
	f:SetAttribute("PinosLobby", d.pinos)
	workspace:SetAttribute("Navidad", true)
end

function Navidad.Build(map)
	local fases = { { "Muros", Navidad.Muros }, { "Parcelas", Navidad.Parcelas }, { "Ambiente", Navidad.Ambiente } }
	for _, f in ipairs(fases) do
		local ok, err = pcall(f[2], map)
		if not ok then
			warn("[Navidad] " .. f[1] .. ": " .. tostring(err))
		end
	end
	-- Fase G (optimización): las piezas pequeñas de adorno no proyectan sombra
	pcall(function()
		local carpeta = map:FindFirstChild("Navidad")
		local n = 0
		for _, d in ipairs(carpeta and carpeta:GetDescendants() or {}) do
			if d:IsA("BasePart") and d.CastShadow and d.Size.Magnitude < 7 then
				d.CastShadow = false
				n += 1
			end
		end
		if carpeta then
			carpeta:SetAttribute("SombrasQuitadas", n)
		end
	end)
end

return Navidad
