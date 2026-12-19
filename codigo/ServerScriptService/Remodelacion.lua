-- ModuleScript: ServerScriptService.Remodelacion
-- Remodelación total (17 dic 2026, nota Obsidian 82). Lo llama GameServer después de ZonasLobby y Navidad.
-- Solo decorado: no cambia precios, datos, remotos ni ProximityPrompts (las tiendas se abren por atributos
-- de sus prompts, no por la posición). Las plantillas son modelos de Blender en ServerStorage.Remodelacion.
-- Todo lo nuevo va en Map.Remodelacion. Si falta una plantilla, esa pieza se salta y el juego sigue igual.
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local M = {}

local PLAZA = Vector3.new(2.5, 0, -50)

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local Mat = Enum.Material

-- Material y color por nombre de pieza (las piezas de Blender se llaman igual que su grupo)
M.Paleta = {
	Piedra = { Mat.Limestone, rgb(206, 196, 178) },
	PiedraOscura = { Mat.Slate, rgb(146, 138, 128) },
	PiedraClara = { Mat.Limestone, rgb(214, 206, 190) },
	Remate = { Mat.Marble, rgb(226, 218, 202) },
	Junta = { Mat.Concrete, rgb(78, 74, 70) },
	Bordillo = { Mat.Granite, rgb(150, 146, 140) },
	Oro = { Mat.Metal, rgb(206, 166, 82) },
	Tierra = { Mat.Ground, rgb(92, 66, 48) },
	Seto = { Mat.LeafyGrass, rgb(70, 112, 60) },
	Flores1 = { Mat.SmoothPlastic, rgb(222, 112, 132) },
	Flores2 = { Mat.SmoothPlastic, rgb(236, 196, 96) },
	Madera = { Mat.WoodPlanks, rgb(148, 102, 66) },
	Hierro = { Mat.Metal, rgb(46, 46, 52) },
	Cristal = { Mat.Neon, rgb(255, 196, 128) },
	Tejado = { Mat.ClayRoofTiles, rgb(150, 72, 58) },
	Tablero = { Mat.WoodPlanks, rgb(112, 74, 46) },
	Letras = { Mat.SmoothPlastic, rgb(246, 210, 126) },
	Acento = { Mat.SmoothPlastic, rgb(196, 72, 64) },
	Tabla1 = { Mat.WoodPlanks, rgb(160, 112, 64) },
	Tabla2 = { Mat.WoodPlanks, rgb(160, 112, 64) },
	Tabla3 = { Mat.WoodPlanks, rgb(160, 112, 64) },
	Tabla4 = { Mat.WoodPlanks, rgb(160, 112, 64) },
}
-- Piezas que chocan (el resto es decorado sin colisión)
local SOLIDAS = { Piedra = true, PiedraOscura = true, Remate = true }

local function plantilla(nombre)
	local f = ServerStorage:FindFirstChild("Remodelacion")
	return f and f:FindFirstChild(nombre)
end

-- Coloca una copia de la plantilla. extra[nombrePieza] = { material, color } cambia la paleta.
function M.Colocar(nombre, cf, parent, extra, opts)
	local t = plantilla(nombre)
	if not t then
		warn("[Remodelacion] falta la plantilla " .. nombre)
		return nil
	end
	opts = opts or {}
	local m = t:Clone()
	-- Las plantillas importadas de GLB traen cada pieza dentro de un Model "<Nombre>_Node": se aplana para que
	-- FindFirstChild("Cristal") y los efectos por nombre encuentren las piezas
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Parent ~= m then
			d.Parent = m
		end
	end
	for _, d in ipairs(m:GetChildren()) do
		if d:IsA("Model") and #d:GetDescendants() == 0 then
			d:Destroy()
		end
	end
	local anime = m:GetAttribute("Anime")
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and anime then
			-- remodelación anime (nota 84): sin paleta; la colisión la marca el atributo Solida de cada pieza
			d.Anchored = true
			d.CanTouch = false
			local solida = d:GetAttribute("Solida") == true and not opts.sinChoque
			d.CanCollide, d.CanQuery = solida, solida
			if opts.sombra == false then
				d.CastShadow = false
			end
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			local pal = (extra and extra[d.Name]) or M.Paleta[d.Name]
			if pal then
				d.Material = pal[1]
				d.Color = pal[2]
			end
			local solida = SOLIDAS[d.Name] and not opts.sinChoque
			d.CanCollide = solida or false
			d.CanQuery = solida or false
			d.CastShadow = opts.sombra ~= false and d.Name ~= "Cristal" and d.Name ~= "Letras" and d.Name ~= "Flores1" and d.Name ~= "Flores2"
		end
	end
	if opts.escala then
		m:ScaleTo(opts.escala)
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- Luz cálida de noche dentro de una pieza (Ambiente enciende las que se llaman LuzNoche)
function M.Luz(part, rango, brillo, color)
	if not part then
		return
	end
	local l = Instance.new("PointLight")
	l.Name = "LuzNoche"
	l.Range = rango or 16
	l.Brightness = brillo or 1.2
	l.Color = color or rgb(255, 200, 140)
	l.Shadows = false
	l.Enabled = false
	l.Parent = part
	return l
end

local function cartel(part, cara, texto, color)
	local sg = Instance.new("SurfaceGui")
	sg.Face = cara
	sg.LightInfluence = 0.6
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.Parent = part
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = texto
	l.TextColor3 = color or rgb(255, 240, 210)
	l.Parent = sg
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.16, 0)
	pad.Parent = l
	local st = Instance.new("UIStroke")
	st.Color = rgb(60, 36, 20)
	st.Thickness = 2
	st.Parent = l
end

-- ---------------------------------------------------------------- limpieza de lo viejo
local function quitarNieveCerca(map, pos)
	local nav = map:FindFirstChild("Navidad")
	if not nav then
		return
	end
	for _, d in ipairs(nav:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "NieveFarola" or d.Name == "LazoFarola") then
			local p = d.Position
			if math.abs(p.X - pos.X) < 2.5 and math.abs(p.Z - pos.Z) < 2.5 then
				d:Destroy()
			end
		end
	end
end

local function retirar(map, inst)
	if inst:IsA("Model") and inst.Name == "Farola" then
		quitarNieveCerca(map, inst:GetPivot().Position)
	end
	inst:Destroy()
end

local function ocultar(p)
	if p and p:IsA("BasePart") then
		p.Transparency = 1
		p.CastShadow = false
		for _, d in ipairs(p:GetChildren()) do
			if d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceGui") then
				d:Destroy()
			end
		end
	end
end

-- ---------------------------------------------------------------- F2: plaza mayor
local function plaza(map, R)
	local lobby = map:FindFirstChild("Lobby")
	if lobby then
		for _, n in ipairs({ "Plaza", "PlazaBorde", "PlazaAnillo", "PlazaCentro" }) do
			ocultar(lobby:FindFirstChild(n)) -- siguen siendo el suelo que pisa el jugador
		end
		for _, d in ipairs(lobby:GetChildren()) do
			local p = d:IsA("Model") and d:GetPivot().Position or (d:IsA("BasePart") and d.Position)
			local cerca = p and (Vector3.new(p.X, 0, p.Z) - PLAZA).Magnitude < 27
			if cerca and (d.Name == "Banco" or d.Name == "Jardinera" or d.Name == "Farola" or d.Name == "PosteDirecciones"
				or (d.Name == "Cartel" and p.Z < -60)) then
				retirar(map, d)
			end
		end
	end
	M.Colocar("SueloPlaza", CFrame.new(PLAZA), R, nil, { sinChoque = true, sombra = false })
	-- 4 bancales con banco en las diagonales (las 4 entradas quedan libres)
	for k = 0, 3 do
		local a = math.rad(45 + 90 * k)
		M.Colocar("BancalArco", CFrame.new(PLAZA) * CFrame.Angles(0, a, 0), R)
	end
	-- 8 farolas que enmarcan las 4 entradas
	for k = 0, 3 do
		for _, s in ipairs({ -1, 1 }) do
			local a = math.rad(90 * k + 21 * s)
			local pos = PLAZA + Vector3.new(math.cos(a) * 24, 0, math.sin(a) * 24)
			local f = M.Colocar("FarolaSLOP", CFrame.new(pos), R)
			if f then
				M.Luz(f:FindFirstChild("Cristal"), 18, 1.1)
			end
		end
	end
	-- poste de señales (sustituye al de tablas planas). Va en la entrada oeste (camino del Mercado): en la sur
	-- sus tablas se metían en el tejado del santuario del centro.
	local poste = M.Colocar("PosteSenales", CFrame.new(PLAZA + Vector3.new(-26, 0, 0)), R)
	if poste then
		local T = {
			Tabla1 = { "◀ MERCADO", { Enum.NormalId.Front, Enum.NormalId.Back } },
			Tabla2 = { "▼ GRANJAS", { Enum.NormalId.Left, Enum.NormalId.Right } },
			Tabla3 = { "ENTRENAMIENTO ▶", { Enum.NormalId.Front, Enum.NormalId.Back } },
			Tabla4 = { "▲ CARRERAS", { Enum.NormalId.Left, Enum.NormalId.Right } },
		}
		for n, v in pairs(T) do
			local p = poste:FindFirstChild(n)
			if p then
				for _, cara in ipairs(v[2]) do
					cartel(p, cara, v[1])
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- F2: pórticos de distrito
local DISTRITOS = {
	{ "PorticoMercado", Vector3.new(-57, 0, -50), -90, rgb(198, 74, 66), rgb(140, 64, 52) },
	{ "PorticoEntrenamiento", Vector3.new(60, 0, -28), 90, rgb(226, 134, 58), rgb(176, 92, 48) },
	{ "PorticoGranjas", Vector3.new(2.5, 0, -1.5), 0, rgb(96, 164, 88), rgb(72, 110, 64) },
}
local function porticos(map, R)
	-- carteles viejos de las entradas (postes con tabla plana)
	local merc = map:FindFirstChild("Mercado")
	local ent = map:FindFirstChild("Entrenamiento")
	for _, f in ipairs({ merc, ent }) do
		if f then
			for _, d in ipairs(f:GetChildren()) do
				if d:IsA("BasePart") and (d.Name == "Poste" or d.Name == "Cartel") then
					local p = d.Position
					if (f == merc and math.abs(p.X + 55) < 3 and math.abs(p.Z + 50) < 10)
						or (f == ent and math.abs(p.X - 60) < 3 and math.abs(p.Z + 28) < 13) then
						d:Destroy()
					end
				end
			end
		end
	end
	for _, d in ipairs(DISTRITOS) do
		local m = M.Colocar(d[1], CFrame.new(d[2]) * CFrame.Angles(0, math.rad(d[3]), 0), R, {
			Acento = { Mat.SmoothPlastic, d[4] },
			Tejado = { Mat.ClayRoofTiles, d[5] },
		})
		if m then
			M.Luz(m:FindFirstChild("Cristal"), 16, 1)
			local tab = m:FindFirstChild("Tablero")
			if tab then
				local txt = string.upper((string.gsub(d[1], "Portico", "")))
				for _, cara in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
					cartel(tab, cara, txt, rgb(255, 226, 150))
				end
			end
		end
	end
	-- caminos: adoquín cálido y bordillos de piedra (mismo suelo en los tres caminos)
	local lobby = map:FindFirstChild("Lobby")
	if lobby then
		for _, d in ipairs(lobby:GetChildren()) do
			if d:IsA("BasePart") then
				if d.Name == "CaminoMercado" or d.Name == "CaminoEntrenamiento" or d.Name == "CaminoGranjas" then
					d.Material = Mat.Cobblestone
					d.Color = rgb(176, 164, 146)
				elseif d.Name == "Bordillo" then
					d.Material = Mat.Limestone
					d.Color = rgb(196, 188, 172)
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- F3: edificios del Mercado y escenario
-- Paleta de los edificios (encima de M.Paleta)
local EDIF = {
	Zocalo = { Mat.Cobblestone, rgb(132, 124, 114) },
	Muro = { Mat.Plaster, rgb(236, 224, 200) },
	Entramado = { Mat.Wood, rgb(104, 68, 42) },
	Vidrio = { Mat.Glass, rgb(170, 210, 226) },
	MonedaGigante = { Mat.Metal, rgb(232, 182, 64) },
	CartelTienda = { Mat.WoodPlanks, rgb(98, 62, 38) },
	Mostrador = { Mat.WoodPlanks, rgb(134, 86, 50) },
	ToldoA = { Mat.Fabric, rgb(178, 60, 54) },
	ToldoB = { Mat.Fabric, rgb(238, 228, 208) },
	Monedas = { Mat.Metal, rgb(226, 180, 70) },
	Estante = { Mat.WoodPlanks, rgb(120, 80, 48) },
	Saco = { Mat.Fabric, rgb(170, 132, 90) },
	Cupula = { Mat.Slate, rgb(64, 132, 108) },
	Diamante = { Mat.Glass, rgb(150, 230, 255) },
	Telon = { Mat.SmoothPlastic, rgb(176, 44, 60) },
	Escenario = { Mat.WoodPlanks, rgb(150, 100, 60) },
	Planta = { Mat.LeafyGrass, rgb(86, 136, 72) },
	Maceta = { Mat.Brick, rgb(170, 96, 70) },
	Engranaje = { Mat.Metal, rgb(150, 152, 160) },
	Chimenea = { Mat.Brick, rgb(150, 88, 70) },
	Puerta = { Mat.Fabric, rgb(120, 40, 44) },
	Reloj = { Mat.SmoothPlastic, rgb(244, 238, 222) },
}
local EDIF_SOLIDAS = { Zocalo = true, Muro = true, Entramado = true, Mostrador = true, Remate = true, Escenario = true }

local function colocarEdificio(nombre, cf, parent, extra)
	local pal = table.clone(EDIF)
	for k, v in pairs(extra or {}) do
		pal[k] = v
	end
	local m = M.Colocar(nombre, cf, parent, pal)
	if not m then
		return nil
	end
	if m:GetAttribute("Anime") then
		return m
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local s = EDIF_SOLIDAS[d.Name] or false
			d.CanCollide, d.CanQuery = s, s
			if d.Name == "Vidrio" then
				d.Transparency = 0.45
				d.CastShadow = false
			elseif d.Name == "Diamante" then
				d.Transparency = 0.2
			end
		end
	end
	return m
end

-- Esconde el edificio viejo sin borrar lo que usa el juego: el ProximityPrompt (y su pieza) se queda tal cual,
-- 'Persona' conserva el nombre (TiendasVivas pone ahí al tendero). El resto pasa a llamarse _<nombre>
-- para que los efectos de VFXEdificios se enganchen a las piezas nuevas (CartelTienda, MonedaGigante, Puerta...).
local function esconderViejo(model, conservar)
	conservar = conservar or {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsDescendantOf(model:FindFirstChild("Remodelado") or Instance.new("Folder")) then
			local esPrompt = d:FindFirstChildWhichIsA("ProximityPrompt") ~= nil
			local keep = conservar[d.Name]
			if not keep then
				if not esPrompt and d.Name ~= "Persona" and not d:FindFirstAncestor("Persona") then
					d.Name = "_" .. d.Name
				end
				d.Transparency = 1
				d.CastShadow = false
				d.CanCollide = esPrompt and d.CanCollide or false
				d.CanQuery = esPrompt
				for _, c in ipairs(d:GetChildren()) do
					if c:IsA("Decal") or c:IsA("Texture") or c:IsA("SurfaceGui") or c:IsA("BillboardGui")
						or c:IsA("ParticleEmitter") or c:IsA("Beam") or c:IsA("Trail") or c:IsA("Light") then
						c:Destroy()
					end
				end
			end
		elseif d:IsA("Model") and d.Name ~= "Persona" and not conservar[d.Name] then
			d.Name = "_" .. d.Name
		end
	end
end

local function rot(deg)
	return CFrame.Angles(0, math.rad(deg), 0)
end

-- Reparto A (18 dic, alberto eligió "anillo"): la Tienda+ y la de lanzables están en la plaza del spawn, mirando
-- al centro. ZonasLobby ya las crea en su sitio nuevo (así los scripts del cliente las encuentran donde están);
-- aquí solo va encima el edificio. Antes: lanzables (-82, -91.1) giro 180, premium (-107, -80) giro -90.
local TIENDAS = {
	-- modelo, carpeta, plantilla, origen (punto del mostrador/puerta), giro (la fachada mira a -Z sin girar), piezas que se quedan
	{ "TiendaMonedas", "ZonasLobby", "EdificioMonedas", Vector3.new(35.2, 0, -76), 90, {} }, -- noreste de la plaza, mira al oeste
	{ "Puesto_Rebirth", "Mercado", "EdificioRebirth", Vector3.new(-118, 0, -96.2), 180, {},
		{ Tejado = { Mat.Slate, rgb(96, 82, 128) } } },
	{ "Puesto_Auto", "Mercado", "EdificioAuto", Vector3.new(-82, 0, -23.8), 0, {},
		{ Tejado = { Mat.CorrodedMetal, rgb(120, 116, 112) } } },
	{ "Puesto_Biomas", "Mercado", "EdificioBiomas", Vector3.new(-118, 0, -23.8), 0, {} },
	{ "TiendaPremium", "ZonasLobby", "EdificioPremium", Vector3.new(-32, 0, -76.5), -90, { -- noroeste de la plaza, mira al este
		AlfombraPremium = true, PedestalPremium = true, GemaPremium = true,
		-- (18 dic) con el santuario de la Academia fuera Vitrina, CristalVitrina, Joya, CartelVIP y SueloPremium:
		-- se metían en sus muros, su cartel y su suelo
		PlataformaProducto = true, AroPlataforma = true, ProductoHuevo = true,
		ProductoHuevoFranja = true, ProductoPocion = true, ProductoPocionCuello = true, ProductoPocionTapon = true,
		FocoPremium = true, LuzPremium = true,
	}, { Muro = { Mat.Marble, rgb(238, 234, 226) }, Zocalo = { Mat.Marble, rgb(196, 190, 180) },
		Remate = { Mat.Marble, rgb(244, 240, 232) }, Oro = { Mat.Metal, rgb(214, 172, 84) } } },
}

local function tiendas(map, R)
	for _, t in ipairs(TIENDAS) do
		local carpeta = map:FindFirstChild(t[2])
		local model = carpeta and carpeta:FindFirstChild(t[1])
		if model then
			esconderViejo(model, t[6])
			local nuevo = colocarEdificio(t[3], CFrame.new(t[4]) * rot(t[5]), model, t[7])
			if nuevo then
				nuevo.Name = "Remodelado"
				for _, n in ipairs({ "Cristal" }) do
					local c = nuevo:FindFirstChild(n)
					M.Luz(c, 14, 0.9)
				end
				-- luz cálida interior (deja ver el interior sin quemar)
				local mostr = nuevo:FindFirstChild("Mostrador") or nuevo:FindFirstChild("Muro")
				if mostr then
					local l = Instance.new("PointLight")
					l.Name = "LuzInterior"
					l.Range = 14
					l.Brightness = 0.7
					l.Color = rgb(255, 214, 170)
					l.Shadows = false
					l.Parent = mostr
				end
			end
		end
	end
	-- Escenario de emotes al este de la plaza
	local arbol = map:FindFirstChild("Contorno") and map.Contorno:FindFirstChild("Arbol54")
	if arbol then
		arbol:Destroy()
	end
	-- (reparto A) el escenario pasa al Jardín (donde estaba la tienda de lanzables), mirando a la fuente del Mercado;
	-- su sitio en la plaza es ahora de la ruleta. ESC0 es dónde estaba, para llevar el punto del prompt con él.
	local ESC0 = CFrame.new(31.5, 0, -52) * rot(90)
	local ESC = CFrame.new(-82, 0, -89.4) * rot(180)
	-- (Academia F5) la Sala de Técnicas sustituye al escenario: mismo sitio, el punto del prompt queda en su escenario
	local esc = colocarEdificio(plantilla("SalaTecnicas") and "SalaTecnicas" or "EscenarioEmotes", ESC, R)
	if esc then
		for _, c in ipairs(esc:GetChildren()) do
			if c.Name == "Cristal" then
				local l = Instance.new("SpotLight")
				l.Name = "FocoEscenario"
				l.Range = 22
				l.Angle = 50
				l.Brightness = 1.6
				l.Color = rgb(255, 220, 180)
				l.Face = Enum.NormalId.Back
				l.Parent = c
			end
		end
		local centro = Instance.new("Part")
		centro.Name = "PuntoEmotes"
		centro.Anchored, centro.CanCollide, centro.CanQuery, centro.CanTouch = true, false, false, false
		centro.Transparency = 1
		centro.Size = Vector3.new(1, 1, 1)
		centro.CFrame = ESC * ESC0:ToObjectSpace(CFrame.new(39, 3.5, -52))
		centro.Parent = esc
		local pp = Instance.new("ProximityPrompt")
		pp.ActionText = "Elegir baile"
		pp.ObjectText = "Escenario de emotes"
		pp.HoldDuration = 0
		pp.MaxActivationDistance = 12
		pp.RequiresLineOfSight = false
		pp:SetAttribute("AbreEmotes", true)
		pp.Parent = centro
	end
end

-- ---------------------------------------------------------------- F4: decoración del Mercado
local MERCADO = Vector3.new(-100, 0, -60)
local DECO = {
	Agua = { Mat.Glass, rgb(96, 170, 200) },
	Fruta1 = { Mat.SmoothPlastic, rgb(200, 70, 60) },
	Fruta2 = { Mat.SmoothPlastic, rgb(232, 168, 60) },
	Fruta3 = { Mat.SmoothPlastic, rgb(120, 170, 70) },
	ToldoA = { Mat.Fabric, rgb(62, 112, 160) },
	ToldoB = { Mat.Fabric, rgb(236, 228, 210) },
	Caja = { Mat.WoodPlanks, rgb(170, 122, 76) },
	Rueda = { Mat.Wood, rgb(100, 66, 40) },
	Hojas = { Mat.LeafyGrass, rgb(84, 128, 66) },
	Tronco = { Mat.Wood, rgb(102, 72, 48) },
}
local function deco(nombre, cf, parent, extra)
	local pal = table.clone(DECO)
	for k, v in pairs(extra or {}) do
		pal[k] = v
	end
	local m = M.Colocar(nombre, cf, parent, pal)
	if m and not m:GetAttribute("Anime") then
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				if d.Name == "Agua" then
					d.Transparency = 0.25
					d.CastShadow = false
					d.CanCollide, d.CanQuery = false, false
				elseif d.Name == "Madera" or d.Name == "Caja" then
					d.CanCollide, d.CanQuery = true, true
				end
			end
		end
	end
	return m
end

local function mercado(map, R)
	local merc = map:FindFirstChild("Mercado")
	if not merc then
		return
	end
	-- fuente pequeña vieja y farolas viejas
	for _, d in ipairs(merc:GetChildren()) do
		if d:IsA("BasePart") and (d.Name == "Fuente" or d.Name == "AguaFuente" or d.Name == "Pilar" or d.Name == "Copa") then
			d:Destroy()
		elseif d:IsA("Model") and d.Name == "Farola" then
			local p = d:GetPivot().Position
			retirar(map, d)
			local f = M.Colocar("FarolaSLOP", CFrame.new(p.X, 0, p.Z), R)
			if f then
				M.Luz(f:FindFirstChild("Cristal"), 18, 1.1)
			end
		end
	end
	local F = Instance.new("Folder")
	F.Name = "Mercado"
	F.Parent = R
	local fuente = deco("FuenteMercado", CFrame.new(MERCADO), F)
	if fuente then
		local agua = fuente:FindFirstChild("Agua")
		if agua then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "Salpicadura"
			pe.Rate = 6
			pe.Lifetime = NumberRange.new(0.6, 1)
			pe.Speed = NumberRange.new(1, 2)
			pe.SpreadAngle = Vector2.new(30, 30)
			pe.Size = NumberSequence.new(0.3, 0)
			pe.Transparency = NumberSequence.new(0.3, 1)
			pe.Color = ColorSequence.new(rgb(220, 240, 255))
			pe.LightEmission = 0.2
			pe.Parent = agua
		end
	end
	-- bancos mirando a la fuente y maceteros con árbol en las esquinas
	-- la esquina suroeste (-x, -z) la ocupa el santuario Premium: su banco va al oeste y su macetero no se pone
	for k = 0, 3 do
		local a = math.rad(45 + 90 * k)
		local pos = MERCADO + Vector3.new(math.cos(a) * 12, 0, math.sin(a) * 12)
		if pos.X < MERCADO.X and pos.Z < MERCADO.Z then
			pos = MERCADO + Vector3.new(-12, 0, 0)
		end
		deco("BancoSLOP", CFrame.lookAt(pos, MERCADO) * CFrame.Angles(0, math.pi, 0), F)
	end
	for _, o in ipairs({ { 16, -16 }, { -16, 16 }, { 16, 16 } }) do
		deco("MaceteroArbol", CFrame.new(MERCADO + Vector3.new(o[1], 0, o[2])) * rot(math.random(0, 3) * 90), F)
	end
	-- carros de mercado a los lados del camino de entrada
	deco("CarroFruta", CFrame.new(-82, 0, -70) * rot(15), F)
	deco("CarroFruta", CFrame.new(-82, 0, -36) * rot(-20), F, { ToldoA = { Mat.Fabric, rgb(170, 64, 56) } })
	-- vallas de hierro que cierran la entrada de cada distrito junto a su pórtico
	for _, d in ipairs(DISTRITOS) do
		local base = CFrame.new(d[2]) * CFrame.Angles(0, math.rad(d[3]), 0)
		for _, s in ipairs({ -1, 1 }) do
			deco("VallaHierro", base * CFrame.new(s * 14.8, 0, 0), F)
		end
	end
end

-- ---------------------------------------------------------------- F4: materiales propios (MaterialService.SLOP_*)
-- Cada material base del mapa usa su variante SLOP (texturas hechas a medida). El Pasillo
-- (carreras) se queda como está. Solo cambia el aspecto, no la colisión ni los nombres.
local VARIANTES = {
	[Mat.Cobblestone] = "SLOP_Adoquin",
	[Mat.Plaster] = "SLOP_Estuco",
	[Mat.ClayRoofTiles] = "SLOP_Teja",
	[Mat.Limestone] = "SLOP_Piedra",
	[Mat.WoodPlanks] = "SLOP_Madera",
	[Mat.Pavement] = "SLOP_Losa",
}
function M.Materiales(map)
	local MS = game:GetService("MaterialService")
	local hay = {}
	for _, nombre in pairs(VARIANTES) do
		hay[nombre] = MS:FindFirstChild(nombre) ~= nil
	end
	local n = 0
	for _, hijo in ipairs(map:GetChildren()) do
		if hijo.Name ~= "Pasillo" then
			for _, d in ipairs(hijo:GetDescendants()) do
				if d:IsA("BasePart") and d.MaterialVariant == "" then
					local v = VARIANTES[d.Material]
					if v and hay[v] then
						d.MaterialVariant = v
						n += 1
					end
				end
			end
		end
	end
	return n
end

-- ---------------------------------------------------------------- Academia F11: materiales de la Academia (nota 87)
-- Lo viejo que sigue a la vista en la lobby (tiendas, bancos, fuentes, árboles del contorno, zonas de ZonasLobby...)
-- pasa a los mismos materiales PBR que los edificios de Blender (ACA_*). Solo aspecto: no cambia la forma, la
-- colisión ni el nombre. No se tocan: el Pasillo de carreras, la Navidad (evento de temporada), las parcelas y
-- granjas (Granjas), las máquinas del gimnasio (Equipment), lo que ya es de Blender (Anime/Academia), el neón, el
-- cristal, la nieve, el hielo, la hierba y las telas, ni los plásticos de color (carteles y acentos).
local ACA_SI = { Lobby = true, ZonasLobby = true, Mercado = true, Entrenamiento = true, ZonaFuerza = true, ZonaDureza = true,
	Contorno = true, Remodelacion = true }
local ACA_MAT = {
	[Mat.Wood] = "ACA_MaderaNatural", [Mat.WoodPlanks] = "ACA_MaderaOscura", [Mat.Slate] = "ACA_Piedra",
	[Mat.Cobblestone] = "ACA_Piedra", [Mat.Rock] = "ACA_Piedra", [Mat.Basalt] = "ACA_Piedra", [Mat.Limestone] = "ACA_Piedra",
	[Mat.Brick] = "ACA_Piedra", [Mat.Granite] = "ACA_Piedra", [Mat.Concrete] = "ACA_Piedra", [Mat.Pavement] = "ACA_Losa",
	[Mat.Marble] = "ACA_Losa", [Mat.ClayRoofTiles] = "ACA_Teja", [Mat.RoofShingles] = "ACA_Teja", [Mat.Plaster] = "ACA_Estuco",
	[Mat.CorrodedMetal] = "ACA_Hierro", [Mat.DiamondPlate] = "ACA_Hierro",
}
function M.MaterialesAcademia(map)
	local MS = game:GetService("MaterialService")
	local base = {}
	for _, v in ipairs(MS:GetChildren()) do
		if v:IsA("MaterialVariant") and v.Name:sub(1, 4) == "ACA_" then
			base[v.Name] = v.BaseMaterial
		end
	end
	local blanco = Color3.new(1, 1, 1)
	local n = 0
	local function esAnime(d)
		local a = d.Parent
		while a and a ~= map do
			if a:GetAttribute("Anime") or a:GetAttribute("Academia") or a.Name == "Equipment" then
				return true
			end
			a = a.Parent
		end
		return false
	end
	for _, hijo in ipairs(map:GetChildren()) do
		if ACA_SI[hijo.Name] then
			for _, d in ipairs(hijo:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 1 and not d:GetAttribute("Anime") and not esAnime(d) then
					local h, s, v = d.Color:ToHSV()
					local var = ACA_MAT[d.Material]
					if d.Material == Mat.Metal then
						if h > 0.08 and h < 0.18 and s > 0.4 then
							var = "ACA_OroViejo"
						elseif v < 0.5 then
							var = "ACA_Hierro"
						end
					elseif (d.Material == Mat.SmoothPlastic or d.Material == Mat.Plastic) and s < 0.3
						and math.max(d.Size.X, d.Size.Y, d.Size.Z) >= 4 and not d:FindFirstChildWhichIsA("SurfaceGui") then
						var = v < 0.35 and "ACA_Piedra" or "ACA_Estuco" -- muros y suelos lisos grises o blancos
					end
					if var and base[var] then
						d.Material = base[var]
						d.MaterialVariant = var
						-- el color se acerca al de la textura (sin perder del todo el tono de cada pieza)
						d.Color = d.Color:Lerp(blanco, 0.45)
						n += 1
					end
				end
			end
		end
	end
	return n
end

-- ---------------------------------------------------------------- F6: tono (neones menos chillones, blancos sin quemar)
-- Solo color. Los neones muy saturados pierden algo de saturación y brillo (el bloom los convertía en manchas) y los
-- blancos puros bajan un poco para que la nieve y el mármol no se quemen al sol. El Pasillo de carreras no se toca.
function M.Tono(map)
	local n = 0
	for _, hijo in ipairs(map:GetChildren()) do
		if hijo.Name ~= "Pasillo" then
			for _, d in ipairs(hijo:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 1 and not d:GetAttribute("Anime") then
					local h, sat, v = d.Color:ToHSV()
					if d.Material == Enum.Material.Neon then
						if sat > 0.55 then
							d.Color = Color3.fromHSV(h, sat * 0.78, v * 0.86)
							n += 1
						end
					elseif sat < 0.06 and v > 0.96 then
						d.Color = Color3.fromHSV(h, sat, 0.92)
						n += 1
					end
				end
			end
		end
	end
	return n
end

-- ---------------------------------------------------------------- Anime F3: zonas de ZonasLobby (nota 84)
-- Las piezas viejas no se borran (otros scripts las buscan por nombre): se hacen invisibles y sin choque,
-- y encima se pone la versión de Blender. Las máquinas, pedestales y prompts se quedan como están.
local function esconder(p)
	p:SetAttribute("Escondida", true) -- VFXLobby no la anima ni la devuelve a visible
	p.Transparency = 1
	p.CastShadow = false
	p.CanCollide = false
	p.CanQuery = false
	for _, c in ipairs(p:GetChildren()) do
		if c:IsA("Decal") or c:IsA("Texture") or c:IsA("SurfaceGui") or c:IsA("ParticleEmitter") or c:IsA("Beam") then
			c:Destroy()
		end
	end
end

local function textoDe(p, defecto)
	local sg = p and p:FindFirstChildWhichIsA("SurfaceGui")
	local l = sg and sg:FindFirstChildWhichIsA("TextLabel", true)
	local t = l and l.Text or defecto
	t = string.gsub(t, "[^%w%sÁÉÍÓÚÑáéíóúñ%-]", "")
	t = string.gsub(t, "^%s+", "")
	return t ~= "" and t or defecto
end

local function rotularTablero(m, texto)
	local tab = m and m:FindFirstChild("Tablero")
	if tab then
		for _, cara in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			cartel(tab, cara, texto, rgb(255, 226, 150))
		end
	end
end

local function zonasAnime(map, R)
	local zl = map:FindFirstChild("ZonasLobby")
	if not zl then
		return
	end
	local F = Instance.new("Folder")
	F.Name = "Zonas"
	F.Parent = R
	-- glorieta-fuente del spawn → santuario con pagoda de 8 lados (mismas 8 columnas a r 12,5)
	local monu = zl:FindFirstChild("MonumentoPlaza")
	-- (Academia F8, 18 dic) el monumento «Sello del Origen» sustituye al santuario-pagoda: centrado en el spawn
	-- (2,5, -50), simétrico, con la grada de arriba a la altura del SpawnLocation. Sus luces ya vienen en la plantilla.
	local selloOrigen = plantilla("SelloOrigen") ~= nil
	if monu and (selloOrigen or plantilla("SantuarioPlaza")) then
		for _, d in ipairs(monu:GetDescendants()) do
			if d:IsA("BasePart") then
				esconder(d)
			end
		end
		if selloOrigen then
			M.Colocar("SelloOrigen", CFrame.new(2.5, 0, -50), F)
			-- la bola dorada del mástil de fiesta (MapBuilder.lobbyExtras) quedaba flotando dentro de la barrera
			local lobby = map:FindFirstChild("Lobby")
			for _, n in ipairs({ "Remate", "MastilFiesta" }) do
				for _, d in ipairs(lobby and lobby:GetChildren() or {}) do
					if d.Name == n and d:IsA("BasePart") and (Vector3.new(d.Position.X, 0, d.Position.Z) - Vector3.new(2.5, 0, -50)).Magnitude < 16 then
						esconder(d)
					end
				end
			end
		else
			local s = M.Colocar("SantuarioPlaza", CFrame.new(2, 0, -50), F)
			if s then
				M.Luz(s:FindFirstChild("Cristal"), 20, 1.2)
			end
		end
	end
	-- Salón de Mascotas: fuera columnas, techo, cúpula y cartel; se quedan tarima, pedestales, vitrinas y mural
	local salon = zl:FindFirstChild("SalonMascotas")
	-- (Academia F5, 18 dic) el Santuario de Invocaciones sustituye a SalonAnime; se modeló con la fachada mirando a la
	-- plaza sin giro (las demás plantillas van giradas 180)
	local invoc = plantilla("SantuarioInvocaciones") ~= nil
	if salon and (invoc or plantilla("SalonAnime")) then
		local QUITAR = { Columna = true, Capitel = true, Techo = true, CornisaTecho = true, Cupula = true, Pinaculo = true,
			CartelSalon = true, CristalMagico = true, DovelaSalon = true, ClaveSalon = true, EnjutaSalon = true, FocoColumna = true }
		local texto = textoDe(salon:FindFirstChild("CartelSalon"), "SALÓN DE MASCOTAS")
		for _, d in ipairs(salon:GetDescendants()) do
			if d:IsA("BasePart") and QUITAR[d.Name] then
				esconder(d)
			end
		end
		-- (18 dic) el muro del fondo con el mural se metía en la cuerda, faroles y vigas del salón nuevo: 1,7 studs al sur
		if not salon:GetAttribute("Ordenado") then
			salon:SetAttribute("Ordenado", true)
			local FONDO = { MuroFondo = true, PlacaFondo = true, MuralSalon = true, HuellaNeon = true, DedoNeon = true, CartelTrasero = true }
			for _, d in ipairs(salon:GetDescendants()) do
				if d:IsA("BasePart") and FONDO[d.Name] then
					d.CFrame = d.CFrame + Vector3.new(0, 0, -1.7)
				end
			end
		end
		-- el árbol 52 del contorno quedaba dentro del muro oeste del santuario nuevo
		local arbol = invoc and map:FindFirstChild("Contorno") and map.Contorno:FindFirstChild("Arbol52")
		if arbol then
			retirar(map, arbol)
		end
		local m = invoc and M.Colocar("SantuarioInvocaciones", CFrame.new(-27, 0, -18), F)
			or M.Colocar("SalonAnime", CFrame.new(-27, 0, -18) * CFrame.Angles(0, math.pi, 0), F)
		if m then
			M.Luz(m:FindFirstChild("Cristal"), 16, 1)
			rotularTablero(m, texto)
		end
	end
	-- Incubadoras: fuera el cartel y sus postes; templo con tejado encima de las 3 máquinas
	local inc = zl:FindFirstChild("Incubadoras")
	-- (Academia F5) el Santuario de Reliquias sustituye al templo: mismo sitio y giro
	local reliq = plantilla("SantuarioReliquias") and "SantuarioReliquias" or "TemploIncubadoras"
	if inc and plantilla(reliq) then
		for _, d in ipairs(inc:GetChildren()) do
			if d:IsA("BasePart") and (d.Name == "CartelIncubadoras" or d.Name == "PosteCartel") then
				esconder(d)
			end
		end
		-- (18 dic) 4 studs al este: su esquina oeste se metía en el pórtico de Granjas (sigue cubriendo las 3 máquinas)
		local m = M.Colocar(reliq, CFrame.new(35, 0, -13) * CFrame.Angles(0, math.pi, 0), F)
		if m then
			M.Luz(m:FindFirstChild("Cristal"), 16, 1)
			rotularTablero(m, "INCUBADORAS")
		end
	end
end

-- ---------------------------------------------------------------- Orden (18 dic): setos y árboles del contorno
-- Los setos del borde pasaban por dentro de los pórticos, sus vallas y la trasera del templo de incubadoras, y el
-- Arbol53 atravesaba el tejado del templo. Se abre cada seto (y su nieve) donde están esas piezas.
local HUECOS_SETO = {
	-- eje del seto, línea, desde, hasta
	{ "X", -55, -92, -30.6 }, -- pórtico del Mercado y sus 2 vallas; (reparto A) y la trasera del Santuario Premium
	{ "X", 60, -47.4, -8.6 }, -- pórtico de Entrenamiento y sus 2 vallas
	{ "Z", -1, -16.9, 60.5 }, -- pórtico de Granjas, sus vallas y la trasera del templo
}
local function abrirSeto(p)
	for _, h in ipairs(HUECOS_SETO) do
		local largoX = p.Size.X > p.Size.Z
		local enLinea = (h[1] == "X" and not largoX and math.abs(p.Position.X - h[2]) < 1.5)
			or (h[1] == "Z" and largoX and math.abs(p.Position.Z - h[2]) < 1.5)
		if enLinea then
			local c = largoX and p.Position.X or p.Position.Z
			local L = largoX and p.Size.X or p.Size.Z
			local a0, a1 = c - L / 2, c + L / 2
			if a1 > h[3] and a0 < h[4] then
				for _, t in ipairs({ { a0, h[3] }, { h[4], a1 } }) do
					local len = t[2] - t[1]
					if len > 0.5 then
						local q = p:Clone()
						local mid = (t[1] + t[2]) / 2
						if largoX then
							q.Size = Vector3.new(len, p.Size.Y, p.Size.Z)
							q.Position = Vector3.new(mid, p.Position.Y, p.Position.Z)
						else
							q.Size = Vector3.new(p.Size.X, p.Size.Y, len)
							q.Position = Vector3.new(p.Position.X, p.Position.Y, mid)
						end
						q.Parent = p.Parent
					end
				end
				p:Destroy()
				return
			end
		end
	end
end
local function ordenar(map, R)
	local cont = map:FindFirstChild("Contorno")
	if not cont or cont:GetAttribute("Ordenado") then
		return
	end
	cont:SetAttribute("Ordenado", true)
	local setos = {}
	for _, d in ipairs(cont:GetChildren()) do
		if d:IsA("BasePart") and d.Name == "Seto" then
			table.insert(setos, d)
		end
	end
	local nav = map:FindFirstChild("Navidad")
	local nieve = nav and nav:FindFirstChild("NieveSobreCosas")
	if nieve then
		for _, d in ipairs(nieve:GetChildren()) do
			if d:IsA("BasePart") and d.Name == "NieveSeto" then
				table.insert(setos, d)
			end
		end
	end
	for _, s in ipairs(setos) do
		abrirSeto(s)
	end
	-- árbol del contorno que atravesaba el tejado del templo (y la nieve de su copa)
	local arbol = cont:FindFirstChild("Arbol53")
	if arbol then
		local p = arbol:GetPivot().Position
		arbol:Destroy()
		if nav then
			for _, d in ipairs(nav:GetDescendants()) do
				if d:IsA("BasePart") and d.Name:find("Nieve") and (Vector3.new(d.Position.X - p.X, 0, d.Position.Z - p.Z)).Magnitude < 6 then
					d:Destroy()
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- Academia F3 (18 dic): Gran Puerta de la Academia
-- El Portal SLOP (salida a las carreras) era solo decorado: se esconde (no se borra, VFXLobby y otros lo buscan
-- por nombre) y en su sitio va la Gran Puerta de Blender, con las columnas en los mismos ejes (x -17,5 y 22,5).
-- El CaminoPortal se queda. Los efectos del portal pasan a la puerta nueva (VFXLobby busca "GranPuerta").
local function granPuerta(map, R)
	if not plantilla("GranPuerta") then
		return
	end
	local portal = map:FindFirstChild("PortalSLOP", true)
	if not portal then
		return
	end
	local CONSERVAR = { CaminoPortal = true }
	local cx, cz = 2.5, -98
	for _, d in ipairs(portal:GetDescendants()) do
		if d:IsA("BasePart") and not CONSERVAR[d.Name] then
			esconder(d)
			for _, l in ipairs(d:GetDescendants()) do
				if l:IsA("Light") then
					l.Enabled = false
				end
			end
		end
	end
	-- la puerta mira a la plaza (+Z); su origen es el centro entre las dos columnas, a ras de suelo
	M.Colocar("GranPuerta", CFrame.new(cx, 0, cz) * CFrame.Angles(0, math.pi, 0), R)
end

-- ---------------------------------------------------------------- Reparto A (18 dic): anillo alrededor del spawn
-- Noroeste: Santuario Premium. Noreste: tienda de lanzables y, al sur de ella, la ruleta (antes en el noroeste),
-- las dos mirando al centro. El escenario de emotes va al Jardín (ver tiendas()). La decoración que quedaba debajo
-- se lleva al Jardín o a huecos libres; los dos árboles de la plaza que pisaban los edificios se quitan con su nieve.
-- (la ruleta la crea MapBuilder ya en su sitio nuevo, (42.65, -48.25), mirando al spawn)
-- decoración navideña: {centro de antes, radio, centro nuevo}
local MOVER_NAVIDAD = {
	{ Vector3.new(41, 0, -83), 4, Vector3.new(-101, 0, -82) }, -- 3 regalos
	{ Vector3.new(28, 0, -73.5), 7.5, Vector3.new(-100, 0, -36) }, -- pino nevado (al norte de la fuente del Jardín)
	{ Vector3.new(49.35, 0, -46.45), 4, Vector3.new(45, 0, -32) }, -- muñeco de nieve
	{ Vector3.new(-23.9, 0, -84.35), 4, Vector3.new(-103, 0, -90) }, -- muñeco de nieve
}
local function plano(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function repartoA(map, R)
	local lobby = map:FindFirstChild("Lobby")
	local nav = map:FindFirstChild("Navidad")
	local deco = nav and nav:FindFirstChild("DecoNavidadLobby")
	local nieve = nav and nav:FindFirstChild("NieveSobreCosas")
	if deco and not deco:GetAttribute("Repartida") then
		deco:SetAttribute("Repartida", true)
		for _, mv in ipairs(MOVER_NAVIDAD) do
			local d = mv[3] - mv[1]
			for _, carpeta in ipairs({ deco, nieve }) do
				if carpeta then
					for _, c in ipairs(carpeta:GetChildren()) do
						local pos = c:IsA("BasePart") and c.Position or (c:IsA("Model") and c:GetPivot().Position)
						if pos and (plano(pos) - mv[1]).Magnitude < mv[2] then
							if c:IsA("BasePart") then
								c.CFrame = c.CFrame + d
							else
								c:PivotTo(c:GetPivot() + d)
							end
						end
					end
				end
			end
		end
	end
	-- árboles de la plaza que quedaban dentro del Santuario Premium y de la tienda de lanzables
	local ps = lobby and lobby:FindFirstChild("PlazaSLOP")
	for _, n in ipairs({ "Arbol103", "Arbol104" }) do
		local a = ps and ps:FindFirstChild(n)
		if a then
			local p = plano(a:GetPivot().Position)
			a:Destroy()
			if nav then
				for _, d in ipairs(nav:GetDescendants()) do
					if d:IsA("BasePart") and d.Name:find("Nieve") and (plano(d.Position) - p).Magnitude < 6 then
						d:Destroy()
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- Academia F4 (18 dic): Pabellón de la Fuerza
-- El edificio central de la Academia envuelve el gimnasio sin mover sus 5 máquinas (Equipment) ni el suelo.
-- El edificio viejo (EdificioGimnasio) se esconde entero: VFXEdificios ve el atributo Academia y apaga sus efectos.
-- La colisión del pabellón son cajas invisibles ("Colision") que vienen en la plantilla.
local FUERZA_VIEJO = { TorreFocos = true, Focos = true, Borde = true, Heno1 = true, Heno2 = true, Heno3 = true }
local function pabellon(map, R)
	if not plantilla("PabellonFuerza") then
		return
	end
	local zf = map:FindFirstChild("ZonaFuerza")
	local gym = zf and zf:FindFirstChild("EdificioGimnasio")
	if not gym then
		return
	end
	gym:SetAttribute("Academia", true)
	for _, d in ipairs(gym:GetDescendants()) do
		if d:IsA("BasePart") then
			esconder(d)
		elseif d:IsA("Light") then
			d.Enabled = false
		end
	end
	for _, d in ipairs(zf:GetChildren()) do
		if d:IsA("BasePart") and FUERZA_VIEJO[d.Name] then
			esconder(d)
			for _, l in ipairs(d:GetDescendants()) do
				if l:IsA("Light") then
					l.Enabled = false
				end
			end
		end
	end
	-- la farola del patio que quedaba dentro del porche
	local ent = map:FindFirstChild("Entrenamiento")
	if ent then
		for _, c in ipairs(ent:GetChildren()) do
			if c:IsA("Model") and c.Name == "Farola" then
				local p = c:GetPivot().Position
				if math.abs(p.X - 96) < 3 and math.abs(p.Z + 40) < 3 then
					retirar(map, c)
				end
			end
		end
	end
	-- la roca de la cascada (decorado metido en el acantilado) tocaba la escalera este: se mete 1,6 m más hacia el acantilado
	local zd = map:FindFirstChild("ZonaDureza")
	local roca = zd and zd:FindFirstChild("Roca")
	if roca and roca:IsA("BasePart") and math.abs(roca.Position.X - 140) < 1 and math.abs(roca.Position.Z + 34) < 1 then
		roca.CFrame = roca.CFrame + Vector3.new(0, 0, 1.6)
	end
	-- mismo centro que el gimnasio; la fachada (porche y escaleras) mira al patio de entrenamiento (+Z)
	M.Colocar("PabellonFuerza", CFrame.new(107, 0, -80) * CFrame.Angles(0, math.pi, 0), R)
end

-- ---------------------------------------------------------------- Academia F6 (18 dic): recinto de cada parcela
-- La valla de madera (Valla y Tabla) se esconde y en su línea se pone el recinto de Blender: muro de sillares con
-- celosía, albardilla de tejas, pilares con farol y una puerta japonesa en la entrada. Mismas medidas: el centro se
-- saca de las propias vallas. No se toca nada que use PetFarms (CartelDueño, Poste, Entrada, ZonaMascotas...).
local function parcelas(map, R)
	if not plantilla("RecintoParcela") then
		return
	end
	local granjas = map:FindFirstChild("Granjas")
	if not granjas then
		return
	end
	local F = Instance.new("Folder")
	F.Name = "Parcelas"
	F.Parent = R
	for _, plot in ipairs(granjas:GetChildren()) do
		if plot:IsA("Model") and plot:GetAttribute("Plot") then
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, d in ipairs(plot:GetChildren()) do
				if d:IsA("BasePart") and d.Name == "Valla" then
					local p = d.Position
					x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
				end
			end
			-- solo si la valla es la de siempre (46,5 x 105)
			if math.abs((x1 - x0) - 46.5) < 0.6 and math.abs((z1 - z0) - 105) < 0.6 then
				for _, d in ipairs(plot:GetChildren()) do
					-- los dos Poste solo sujetaban el cartel del dueño (en el cliente ya es un holograma): dentro de la puerta
					if d:IsA("BasePart") and (d.Name == "Valla" or d.Name == "Tabla" or d.Name == "Poste") then
						esconder(d)
					end
				end
				local m = M.Colocar("RecintoParcela", CFrame.new((x0 + x1) / 2, 0, z0 + 51.75), F)
				if m then
					m.Name = "Recinto_" .. plot.Name
					-- con la casa de Navidad al fondo, el tramo central del muro de atrás sobra: la casa cierra el hueco
					local nav = map:FindFirstChild("Navidad")
					local casas = nav and nav:FindFirstChild("ParcelasNavidad")
					if casas and casas:FindFirstChild("CasaNavidad_" .. tostring(plot:GetAttribute("Plot"))) then
						-- (la caja de choque se queda: la casa no choca y por ahí se podía entrar a la parcela)
						for _, c in ipairs(m:GetChildren()) do
							if c:GetAttribute("Fondo") and c.Name ~= "Colision" then
								c:Destroy()
							end
						end
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- Academia F7: caminos y terreno (nota 87)
-- Losas, pasarelas, bordes, faroles, plantas, señales y el puente se ponen ENCIMA de los caminos de siempre.
-- Los Part viejos se quedan invisibles con su colisión (se sigue andando sobre ellos) y las luces guía (LuzCamino)
-- suben a ras de las losas. Las piezas son de Blender (herramientas/academia_caminos.py).
local CLIP = { -- donde ya hay suelo propio: plaza central (con su bordillo), plaza del mercado y patio de entrenamiento
	{ -20.4, 25.4, -72.9, -27.1 },
	{ -138, -62, -105, -15 },
	{ 65, 97, -42, 42 },
}
local LINTERNAS = { { -106, -1.8 }, { 38, -1.8 }, { -50, -56.8 }, { -34, -56.8 }, { -50, -43.2 }, { -34, -43.2 }, { 35, -34.8 },
	{ -4.3, -17 }, { 82.5, 206.6 }, { 100.7, 199.4 }, { 100.7, 206.6 } }
local MATORRALES = { { -94, -1.8 }, { 26, -1.8 }, { 50, -1.8 }, { -42, -56.8 }, { -42, -43.2 }, { 43, -34.8 }, { -4.3, -10 }, { 9.3, -17 } }
local BAMBUES = { { -66, -43 }, { -64, -62 }, { -60, -36 }, { 63, -36 }, { 63, -20 }, { 80, 210 }, { 103, 210 }, { 103, 196 } }
-- bordillos que no se cambian por piedra: pilares de los pórticos, la nieve de la plaza y un farolillo
local SIN_BORDE = { { -61.5, -44.6 }, { -61.5, -55.4 }, { -54.9, -44.6 }, { -54.9, -55.4 }, { -21.8, -44.6 }, { -21.8, -55.4 },
	{ 60.6, -33.4 }, { 60.6, -22.6 }, { 30.0, -33.4 }, { 7.9, -3.6 }, { -2.9, -3.6 } }
local SENALES = { -- Tablero1 apunta al oeste (-X) y Tablero2 al este
	{ -26.5, -57, "MERCADO", "PLAZA CENTRAL" },
	{ 47, -35, "PLAZA CENTRAL", "ENTRENAMIENTO" },
}

local function dentroClip(x, z)
	for _, c in ipairs(CLIP) do
		if x > c[1] and x < c[2] and z > c[3] and z < c[4] then
			return true
		end
	end
	return false
end

-- estira una pieza a lo largo de su Z local (las piezas de Blender no traen giro dentro del modelo)
local function estirar(m, f)
	if math.abs(f - 1) < 0.005 then
		return
	end
	local piv = m:GetPivot()
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			local rel = piv:ToObjectSpace(p.CFrame)
			p.Size = Vector3.new(p.Size.X, p.Size.Y, p.Size.Z * f)
			p.CFrame = piv * CFrame.new(rel.X, rel.Y, rel.Z * f) * rel.Rotation
		end
	end
end

-- tramos libres de [a, b] en el eje dado (la línea central fija en c) quitando las plazas
local function tramosLibres(a, b, eje, c)
	local cortes = { { a, b } }
	for _, r in ipairs(CLIP) do
		local u0, u1, v0, v1
		if eje == "x" then
			u0, u1, v0, v1 = r[1], r[2], r[3], r[4]
		else
			u0, u1, v0, v1 = r[3], r[4], r[1], r[2]
		end
		if c > v0 and c < v1 then
			local nuevos = {}
			for _, s in ipairs(cortes) do
				if s[1] < u0 then
					table.insert(nuevos, { s[1], math.min(s[2], u0) })
				end
				if s[2] > u1 then
					table.insert(nuevos, { math.max(s[1], u1), s[2] })
				end
			end
			cortes = nuevos
		end
	end
	local ok = {}
	for _, s in ipairs(cortes) do
		if s[2] - s[1] >= 3 then
			table.insert(ok, s)
		end
	end
	return ok
end

local function caminos(map, R)
	if not plantilla("Losas10A") then
		return
	end
	local F = Instance.new("Folder")
	F.Name = "Caminos"
	F.Parent = R
	local GIRO = CFrame.Angles(0, math.pi / 2, 0)
	local function marco(eje, u, c)
		return eje == "x" and CFrame.new(u, 0, c) * GIRO or CFrame.new(c, 0, u)
	end
	local function cubrir(part, piezas, largo)
		local cf = part.CFrame
		local eje = math.abs(cf.LookVector.X) > 0.9 and "x" or (math.abs(cf.LookVector.Z) > 0.9 and "z" or nil)
		if not eje then
			return 0
		end
		local L = part.Size.Z
		local c = eje == "x" and cf.Z or cf.X
		local u = eje == "x" and cf.X or cf.Z
		local n = 0
		for _, s in ipairs(tramosLibres(u - L / 2, u + L / 2, eje, c)) do
			local len = s[2] - s[1]
			local k = math.max(1, math.floor(len / largo + 0.5))
			for i = 1, k do
				n += 1
				local m = M.Colocar(piezas[(n - 1) % #piezas + 1], marco(eje, s[1] + (i - 0.5) * len / k, c), F)
				if m then
					estirar(m, len / (k * largo))
					m.Name = part.Name .. "_" .. n
				end
			end
		end
		-- el Part viejo se queda tal cual debajo (las losas lo tapan y donde no hay losas, como el trozo del camino de
		-- entrenamiento que roza la plaza, sigue siendo suelo)
		return n
	end
	local lobby = map:FindFirstChild("Lobby")
	local granjas = map:FindFirstChild("Granjas")
	local L10 = { "Losas10A", "Losas10C", "Losas10A", "Losas10B" }
	local L8 = { "Losas8A", "Losas8C", "Losas8A", "Losas8B" }
	for _, nombre in ipairs({ "CaminoParcelas", "CaminoMercado", "CaminoEntrenamiento", "CaminoGranjas" }) do
		local p = lobby and lobby:FindFirstChild(nombre)
		if p and p:IsA("BasePart") and math.abs(p.Size.X - 10) < 0.1 then
			cubrir(p, L10, 10)
		end
	end
	local p2 = granjas and granjas:FindFirstChild("CaminoParcelas2")
	if p2 and math.abs(p2.Size.X - 8) < 0.1 then
		cubrir(p2, L8, 10)
	elseif p2 and math.abs(p2.Size.X - 10) < 0.1 then -- ALPHA 1.3: paseo entre filas más ancho
		cubrir(p2, L10, 10)
	end
	-- pasarelas de madera entre parcelas: del camino de delante al de atrás (sin pisar el cruce)
	if granjas then
		local zFin = p2 and (p2.Position.Z - p2.Size.X / 2) or 120.5
		for _, p in ipairs(granjas:GetChildren()) do
			if p:IsA("BasePart") and p.Name == "PasoParcelas" and math.abs(p.Size.X - 4) < 0.1 then
				-- (las Farola de Granjas están en las dos bocas del paso: la pasarela empieza y acaba justo después)
				local a, b = p.Position.Z - p.Size.Z / 2 + 2.2, math.min(p.Position.Z + p.Size.Z / 2, zFin) - 1.7
				local k = math.max(1, math.floor((b - a) / 6 + 0.5))
				for i = 1, k do
					local m = M.Colocar("Pasarela", CFrame.new(p.Position.X, 0, a + (i - 0.5) * (b - a) / k), F)
					if m then
						estirar(m, (b - a) / (k * 6))
					end
				end
			end
		end
	end
	-- bordillos blancos -> bloques de piedra con musgo (mismo sitio y largo; ya respetaban los cruces)
	if lobby then
		for _, b in ipairs(lobby:GetChildren()) do
			if b:IsA("BasePart") and b.Name == "Bordillo" and not dentroClip(b.Position.X, b.Position.Z) then
				local libre = true
				for _, s in ipairs(SIN_BORDE) do
					if math.abs(b.Position.X - s[1]) < 0.6 and math.abs(b.Position.Z - s[2]) < 0.6 then
						libre = false
					end
				end
				if libre then
					local m = M.Colocar("Borde", CFrame.new(b.Position.X, 0, b.Position.Z) * b.CFrame.Rotation, F)
					if m then
						estirar(m, b.Size.Z / 6)
					end
				end
				esconder(b)
			end
		end
		-- las luces guía suben a ras de las losas (siguen encendiéndose en ola)
		for _, l in ipairs(lobby:GetChildren()) do
			if l:IsA("BasePart") and CollectionService:HasTag(l, "LuzCamino") and not dentroClip(l.Position.X, l.Position.Z) then
				l.CFrame = CFrame.new(l.Position.X, 0.45, l.Position.Z) * l.CFrame.Rotation
			end
		end
	end
	-- faroles, vegetación y señales (sitios comprobados sin choques)
	local rnd = Random.new(707)
	for _, t in ipairs({ { "Linterna", LINTERNAS }, { "Matorral", MATORRALES }, { "Bambu", BAMBUES } }) do
		for _, p in ipairs(t[2]) do
			M.Colocar(t[1], CFrame.new(p[1], 0, p[2]) * CFrame.Angles(0, rnd:NextNumber(0, 2 * math.pi), 0), F)
		end
	end
	for _, s in ipairs(SENALES) do
		local m = M.Colocar("Senal", CFrame.new(s[1], 0, s[2]), F)
		if m then
			for i, nom in ipairs({ "Tablero1", "Tablero2" }) do
				local tb = m:FindFirstChild(nom)
				if tb then
					for _, cara in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
						cartel(tb, cara, s[2 + i], rgb(255, 226, 150))
					end
				end
			end
		end
	end
	-- puente lacado sobre el arroyo: los tablones, postes y barandas viejos se quedan invisibles con su colisión
	local zl = map:FindFirstChild("ZonasLobby")
	local arroyo = zl and zl:FindFirstChild("Arroyo")
	if arroyo and plantilla("Puente") then
		local sx, sz, n = 0, 0, 0
		for _, d in ipairs(arroyo:GetChildren()) do
			if d:IsA("BasePart") and d.Name == "TablonPuente" then
				sx += d.Position.X
				sz += d.Position.Z
				n += 1
			end
		end
		if n == 9 then
			for _, d in ipairs(arroyo:GetChildren()) do
				if d:IsA("BasePart") and (d.Name == "TablonPuente" or d.Name == "PostePuente" or d.Name == "BarandaPuente") then
					ocultar(d)
					d:SetAttribute("Escondida", true)
				end
			end
			M.Colocar("Puente", CFrame.new(sx / n, 0, sz / n), F)
		end
	end
end

-- ---------------------------------------------------------------- Academia F9: decoración ambiental (nota 87)
-- 15 piezas de Blender (herramientas/academia_decor.py). Los 40 sitios salen de un barrido en Play: cada pieza se
-- probó con su malla contra todo el mapa (0 choques), lejos de caminos, agua, parcelas, botones (10) y spawns (10),
-- a 15 o más entre sí. Cada una mira al centro de zona más cercano. {pieza, x, z, giro en grados}
local DECOR = {
	{ "Guardian", 81, 173, -81 }, { "Cristales", -96, -106, 175 }, { "MuroRuina", 69, 221, -31 }, { "Pergaminos", -138, -28, -50 },
	{ "Tsukubai", -93, -40, 19 }, { "RocasB", -78, -10, 24 }, { "Cadenas", 87, 59, 7 }, { "ToriiB", 120, 59, 34 },
	{ "CerezoA", 102, 152, 174 }, { "Cristales", 138, 206, 47 }, { "RocasA", -9, -106, -118 }, { "CerezoA", 81, 197, -35 },
	{ "Guardian", 147, 143, 120 }, { "Hokora", 30, -103, 96 }, { "Cristales", 147, 95, 148 }, { "Pergaminos", 63, 164, -99 },
	{ "Cadenas", -6, -16, -14 }, { "ToriiB", -48, -28, -66 }, { "Cristales", -24, -115, -120 }, { "CerezoB", 138, 170, 90 },
	{ "RocasA", -117, -55, -74 }, { "Guardian", -66, -46, 68 }, { "Hokora", 99, -115, 99 }, { "Campana", 54, -52, 92 },
	{ "Cristales", -135, -97, -137 }, { "MuroRuina", -63, -64, 96 }, { "Pergaminos", 135, -22, 112 }, { "Tsukubai", -123, -115, -157 },
	{ "RocasB", -120, -10, -22 }, { "Cadenas", 90, 134, -164 }, { "SelloSuelo", -105, -94, -172 }, { "ToriiB", -126, -37, -49 },
	{ "Pergaminos", 51, -73, 115 }, { "Tsukubai", -108, -43, -25 }, { "Cadenas", 63, -1, -93 }, { "ToriiB", -90, -73, 142 },
	{ "Pergaminos", 63, -91, 82 }, { "Cadenas", -81, -118, 162 }, { "ToriiB", -30, -97, -85 }, { "Cristales", -69, -22, 39 },
}

local function decoracion(map, R)
	local F = Instance.new("Folder")
	F.Name = "Decoracion"
	F.Parent = R
	for _, d in ipairs(DECOR) do
		if plantilla(d[1]) then
			M.Colocar(d[1], CFrame.new(d[2], 0, d[3]) * CFrame.Angles(0, math.rad(d[4]), 0), F)
		end
	end
	-- F14: las piezas pequeñas y el neón no proyectan sombra (RenderFidelity ya va en Automatic en las plantillas:
	-- no se puede cambiar desde un script en juego)
	for _, p in ipairs(F:GetDescendants()) do
		if p:IsA("MeshPart") then
			if p.Material == Enum.Material.Neon or p.Size.Magnitude < 3 then
				p.CastShadow = false
			end
		end
	end
end

-- ---------------------------------------------------------------- Academia F10: barreras sobrenaturales (nota 87)
-- Una barrera de energía en el hueco de cada pórtico de distrito: velo translúcido con glifos que suben, vidrio que
-- deforma un poco lo de detrás, marco de líneas, 3 ondas (Beam) y glifos sueltos. Todo sin choque ni consulta: no
-- bloquea el paso. El cliente (StarterPlayerScripts.BarrerasVivas) la hace latir y lanza una onda al cruzarla.
local TEX_GLIFO = "rbxassetid://140605831733276"
local TEX_ONDA = "rbxassetid://93227078315231"
local TEX_ESQUIRLA = "rbxassetid://138529982898778"
local BARRERAS = { "PorticoMercado", "PorticoEntrenamiento", "PorticoGranjas" }

local function piezaBarrera(nombre, size, cf, padre, material, color, transp)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Size = size
	p.CFrame = cf
	p.Material = material
	p.Color = color
	p.Transparency = transp
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = padre
	return p
end

function M.Barrera(cf, ancho, alto, padre, nombre)
	local b = Instance.new("Model")
	b.Name = nombre or "Barrera"
	b:SetAttribute("Barrera", true)
	b:SetAttribute("Ancho", ancho)
	b:SetAttribute("Alto", alto)
	local morado = rgb(130, 90, 255)
	local velo = piezaBarrera("Velo", Vector3.new(ancho, alto, 0.06), cf * CFrame.new(0, alto / 2, 0), b, Enum.Material.Neon, morado, 0.9)
	piezaBarrera("Vidrio", Vector3.new(ancho, alto, 0.05), cf * CFrame.new(0, alto / 2, 0.12), b, Enum.Material.Glass, rgb(170, 150, 255), 0.9)
	for _, cara in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local t = Instance.new("Texture")
		t.Name = "Glifos"
		t.Texture = TEX_GLIFO
		t.Face = cara
		t.StudsPerTileU = 3.2
		t.StudsPerTileV = 3.2
		t.Color3 = rgb(190, 150, 255)
		t.Transparency = 0.72
		t.Parent = velo
	end
	-- marco de líneas geométricas
	local g = 0.14
	piezaBarrera("Linea", Vector3.new(g, alto, g), cf * CFrame.new(-ancho / 2, alto / 2, 0), b, Enum.Material.Neon, morado, 0.25)
	piezaBarrera("Linea", Vector3.new(g, alto, g), cf * CFrame.new(ancho / 2, alto / 2, 0), b, Enum.Material.Neon, morado, 0.25)
	piezaBarrera("Linea", Vector3.new(ancho, g, g), cf * CFrame.new(0, alto, 0), b, Enum.Material.Neon, morado, 0.25)
	for _, h in ipairs({ 0.25, 0.55, 0.85 }) do
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(-ancho / 2, alto * (h - 0.5), 0)
		a0.Parent = velo
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(ancho / 2, alto * (h - 0.5), 0)
		a1.Parent = velo
		local bm = Instance.new("Beam")
		bm.Name = "Onda"
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Texture = TEX_ONDA
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.TextureSpeed = 0.35
		bm.Width0, bm.Width1 = 1.4, 1.4
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.Color = ColorSequence.new(rgb(160, 120, 255))
		bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) })
		bm.Segments = 4
		bm.Parent = velo
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Glifos"
	pe.Texture = TEX_ESQUIRLA
	pe.Rate = 3
	pe.Lifetime = NumberRange.new(3, 4.5)
	pe.Speed = NumberRange.new(0.4, 1)
	pe.Acceleration = Vector3.new(0, 0.6, 0)
	pe.SpreadAngle = Vector2.new(20, 20)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.5), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new(0.25)
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Color = ColorSequence.new(rgb(185, 140, 255))
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-30, 30)
	pe.Parent = velo
	CollectionService:AddTag(b, "Barrera")
	b.Parent = padre
	return b
end

local function barreras(map, R)
	local F = Instance.new("Folder")
	F.Name = "Barreras"
	F.Parent = R
	for _, n in ipairs(BARRERAS) do
		local p = R:FindFirstChild(n)
		if p and p:IsA("Model") then
			-- por fuera del grueso de los pilares redondos (z local 1,75; con rayos: libre desde y 4 a ese fondo) y por
			-- encima del camino y de sus luces guía (0,55); 15,2 de ancho entre pilares que dejan 16,7 de hueco
			M.Barrera(p:GetPivot() * CFrame.new(0, 0.6, 1.75), 15.2, 12.7, F, "Barrera" .. n:gsub("Portico", ""))
		end
	end
end

-- ---------------------------------------------------------------- Academia F12: iluminación de noche (nota 87)
-- Focos que solo se encienden de noche o con mal tiempo (se llaman LuzNoche: los enciende el script Ambiente):
-- luz morada desde el suelo en los 4 monolitos del Sello del Origen, acentos rojos en los pilares de la Gran Puerta y
-- de los 3 pórticos de distrito. Van en anclas invisibles sin choque.
local function foco(F, cf, clase, rango, brillo, color, angulo)
	local a = piezaBarrera("FocoAcademia", Vector3.new(0.2, 0.2, 0.2), cf, F, Enum.Material.SmoothPlastic, color, 1)
	local l = Instance.new(clase)
	l.Name = "LuzNoche"
	l.Range = rango
	l.Brightness = brillo
	l.Color = color
	l.Shadows = false
	l.Enabled = false
	if clase == "SpotLight" then
		l.Angle = angulo or 45
		l.Face = Enum.NormalId.Top
	end
	l.Parent = a
	return a
end

local function lucesAcademia(map, R)
	local F = Instance.new("Folder")
	F.Name = "LucesAcademia"
	F.Parent = R
	local morado, rojo = rgb(150, 100, 255), rgb(255, 86, 70)
	local so = R:FindFirstChild("Zonas") and R.Zonas:FindFirstChild("SelloOrigen")
	if so then
		local c = so:GetPivot()
		for _, s in ipairs({ { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } }) do
			-- delante de cada monolito, hacia fuera, mirando arriba
			local p = c * CFrame.new(s[1] * 10.4, 1.0, s[2] * 10.4)
			foco(F, p * CFrame.Angles(math.rad(-s[2] * 22), 0, math.rad(s[1] * 22)), "SpotLight", 26, 2.2, morado, 38)
		end
	end
	local gp = R:FindFirstChild("GranPuerta")
	if gp then
		for _, x in ipairs({ -20, 20 }) do
			foco(F, gp:GetPivot() * CFrame.new(x, 3.6, -4.2) * CFrame.Angles(math.rad(18), 0, 0), "SpotLight", 30, 2.4, rojo, 35)
		end
	end
	for _, n in ipairs(BARRERAS) do
		local p = R:FindFirstChild(n)
		if p then
			for _, x in ipairs({ -9.6, 9.6 }) do
				foco(F, p:GetPivot() * CFrame.new(x, 14.5, 2.4), "PointLight", 12, 0.9, rojo)
			end
		end
	end
end

function M.Build(map)
	local old = map:FindFirstChild("Remodelacion")
	if old then
		old:Destroy()
	end
	local R = Instance.new("Folder")
	R.Name = "Remodelacion"
	R.Parent = map
	local pasos = {
		{ "plaza", plaza },
		{ "porticos", porticos },
		{ "tiendas", tiendas },
		{ "mercado", mercado },
		{ "zonasAnime", zonasAnime },
		{ "ordenar", ordenar },
		{ "granPuerta", granPuerta },
		{ "repartoA", repartoA },
		{ "pabellon", pabellon },
		{ "parcelas", parcelas },
		{ "caminos", caminos },
		{ "decoracion", decoracion },
		{ "barreras", barreras },
		{ "lucesAcademia", lucesAcademia },
		{ "materiales", function(mp)
			M.Materiales(mp)
		end },
		{ "materialesAcademia", function(mp)
			M.MaterialesAcademia(mp)
		end },
		{ "tono", function(mp)
			M.Tono(mp)
		end },
	}
	for _, extraPaso in ipairs(M.Pasos or {}) do
		table.insert(pasos, extraPaso)
	end
	for _, p in ipairs(pasos) do
		local ok, err = pcall(p[2], map, R)
		if not ok then
			warn("[Remodelacion] " .. p[1] .. ": " .. tostring(err))
		end
	end
	return R
end

return M
