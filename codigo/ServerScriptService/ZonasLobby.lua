-- ModuleScript: ServerScriptService/ZonasLobby
-- Edificios del lobby que se añadieron en las fases C-E del prompt maestro (los construye el servidor al arrancar,
-- igual que MapBuilder y Pasillo; GameServer llama a ZonasLobby.Build(map) justo después del pasillo).
--   · Fase C: 🏆 Salón de Mascotas (pedestales por rareza; las criaturas las pone cada cliente: SalonMascotas)
--             🥚 Incubadoras (una por huevo de la tienda; abren Tienda+ en la pestaña Huevos)
-- Los ProximityPrompt llevan el atributo "AbreTienda" con la pestaña que abren (lo escucha TiendaCliente).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))

local ZonasLobby = {}

local WHITE = Color3.new(1, 1, 1)
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function cyl(parent, name, height, diameter, cf, color, mat, extra)
	local props = { Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = mat or Enum.Material.SmoothPlastic }
	for k, v in pairs(extra or {}) do
		props[k] = v
	end
	return part(parent, props)
end

local function textOn(p, face, txt, color, ppS, font)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.LightInfluence = 0
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppS or 20
	sg.Parent = p
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = font or Enum.Font.FredokaOne
	l.TextScaled = true
	l.RichText = true
	l.TextColor3 = color or WHITE
	l.Text = txt
	l.Parent = sg
	local st = Instance.new("UIStroke")
	st.Color = rgb(20, 16, 35)
	st.Thickness = 2
	st.Parent = l
	return l
end

local function light(p, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
	return l
end

-- Quita del suelo lo que quede debajo de un edificio nuevo (árboles, luciérnagas, jardineras...).
-- Solo toca decorado: nunca caminos, setos del contorno ni teletransportes.
local NO_TOCAR = { CaminoParcelas = true, CaminoEntrenamiento = true, Seto = true, Bordillo = true }
local function despejar(map, cx, cz, hx, hz)
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and d.Parent and not NO_TOCAR[d.Name] and d.Size.X < 30 and d.Size.Z < 30 then
			local p = d.Position
			if math.abs(p.X - cx) < hx and math.abs(p.Z - cz) < hz and p.Y < 30 then
				local m = d.Parent
				if m:IsA("Model") and m.Parent and m.Parent:IsA("Folder") and string.sub(m.Name, 1, 5) == "Arbol" then
					m:Destroy()
				elseif d.Parent.Name == "Lobby" and (d.Name == "Flor" or d.Name == "Jardinera" or d.Name == "Luciernagas") then
					d:Destroy()
				end
			end
		end
	end
end

-- Orden de los pedestales (Súper Raro y Legendario comparten tier, así que el orden va escrito)
local ORDEN = { "Comun", "Raro", "Epico", "SuperRaro", "Legendario", "Mitico", "Secreto" }
ZonasLobby.OrdenRarezas = ORDEN
local function rarityList()
	local list = {}
	for _, id in ipairs(ORDEN) do
		if Config.Rarities[id] then
			table.insert(list, { id = id, r = Config.Rarities[id] })
		end
	end
	return list
end

-- =====================================================================
-- 🏆 SALÓN DE MASCOTAS (cuadrante suroeste de la plaza)
-- =====================================================================
local SALON_C = Vector3.new(-27, 0, -18)

local function salon(f)
	local m = Instance.new("Model")
	m.Name = "SalonMascotas"
	m.Parent = f
	local cx, cz = SALON_C.X, SALON_C.Z
	local W, D = 30, 24
	-- tarima de mármol con escalón y borde dorado
	part(m, { Name = "Tarima", Size = Vector3.new(W, 1, D), CFrame = CFrame.new(cx, 0.5, cz), Color = rgb(240, 236, 228),
		Material = Enum.Material.Marble })
	part(m, { Name = "Escalon", Size = Vector3.new(12, 0.5, 2), CFrame = CFrame.new(cx, 0.25, cz + D / 2 + 1), Color = rgb(225, 220, 210),
		Material = Enum.Material.Marble })
	part(m, { Name = "BordeTarima", Size = Vector3.new(W + 0.4, 0.3, D + 0.4), CFrame = CFrame.new(cx, 0.95, cz), Color = rgb(255, 200, 60),
		Material = Enum.Material.Metal, CanCollide = false })
	part(m, { Name = "Alfombra", Size = Vector3.new(6, 0.12, D - 2), CFrame = CFrame.new(cx, 1.06, cz + 1), Color = rgb(190, 40, 60),
		Material = Enum.Material.Fabric, CanCollide = false })
	-- columnas y techo (pérgola)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local x, z = cx + sx * (W / 2 - 1.2), cz + sz * (D / 2 - 1.2)
			cyl(m, "Columna", 13, 1.8, CFrame.new(x, 7.5, z), rgb(250, 248, 240), Enum.Material.Marble)
			part(m, { Name = "Capitel", Size = Vector3.new(2.6, 0.8, 2.6), CFrame = CFrame.new(x, 14.3, z), Color = rgb(255, 200, 60),
				Material = Enum.Material.Metal })
		end
	end
	part(m, { Name = "Techo", Size = Vector3.new(W + 2, 1, D + 2), CFrame = CFrame.new(cx, 15.2, cz), Color = rgb(110, 70, 200) })
	part(m, { Name = "CornisaTecho", Size = Vector3.new(W + 2.6, 0.6, D + 2.6), CFrame = CFrame.new(cx, 14.6, cz), Color = rgb(255, 200, 60),
		Material = Enum.Material.Metal })
	local tejado = part(m, { Name = "Cupula", Shape = Enum.PartType.Ball, Size = Vector3.new(12, 12, 12), CFrame = CFrame.new(cx, 15.6, cz),
		Color = rgb(130, 90, 220), Material = Enum.Material.SmoothPlastic })
	-- Solo la mitad de arriba: la de abajo colgaba bajo el techo y tapaba el salón por dentro.
	-- Se recorta todo lo que queda por debajo de la cara de arriba del techo (y = 15.7). Si falla, se queda la bola entera.
	do
		local cutter = Instance.new("Part")
		cutter.Anchored = true
		cutter.Size = Vector3.new(14, 7, 14)
		cutter.CFrame = CFrame.new(cx, 15.7 - 3.5, cz)
		local okCut, res = pcall(function()
			return game:GetService("GeometryService"):SubtractAsync(tejado, { cutter }, { SplitApart = false })
		end)
		cutter:Destroy()
		if okCut and res and res[1] then
			local dome = res[1]
			dome.Name = "Cupula"
			dome.Anchored = true
			dome.Parent = m
			tejado:Destroy()
			tejado = dome
		else
			warn("[ZonasLobby] No se pudo recortar la cúpula del salón: " .. tostring(res))
		end
	end
	part(m, { Name = "Pinaculo", Size = Vector3.new(1.4, 1.4, 1.4), CFrame = CFrame.new(cx, 22.4, cz) * CFrame.Angles(0, math.rad(45), math.rad(45)),
		Color = rgb(255, 210, 70), Material = Enum.Material.Neon })
	-- cartel frontal
	local cartel = part(m, { Name = "CartelSalon", Size = Vector3.new(22, 3.6, 0.8), CFrame = CFrame.new(cx, 13, cz + D / 2 + 0.2),
		Color = rgb(110, 70, 200) })
	textOn(cartel, Enum.NormalId.Back, "🏆 SALÓN DE MASCOTAS", WHITE, 20)
	-- muro de fondo con la explicación
	part(m, { Name = "MuroFondo", Size = Vector3.new(W - 4, 13, 1), CFrame = CFrame.new(cx, 7.5, cz - D / 2 + 1.5),
		Color = rgb(80, 55, 150) })
	local placa = part(m, { Name = "PlacaFondo", Size = Vector3.new(W - 8, 2.4, 0.3), CFrame = CFrame.new(cx, 12.3, cz - D / 2 + 2.1),
		Color = rgb(60, 40, 120), CanCollide = false })
	textOn(placa, Enum.NormalId.Back, "Tu mejor criatura de cada rareza · ¿Las tienes todas?", rgb(255, 230, 140), 24)
	-- 7 pedestales en arco, uno por rareza (de Común a Secreto)
	local list = rarityList()
	local n = #list
	local ped = Instance.new("Folder")
	ped.Name = "Pedestales"
	ped.Parent = m
	for i, e in ipairs(list) do
		local a = (i - (n + 1) / 2) / (n - 1) -- -0.5 .. 0.5
		local x = cx + a * (W - 7)
		local z = cz - 3 + math.abs(a) * 9
		local h = 2.4 + (i - 1) * 0.4
		local base = cyl(ped, "Pedestal", h, 4.2, CFrame.new(x, 1 + h / 2, z), rgb(245, 242, 235), Enum.Material.Marble)
		base.Name = "Pedestal_" .. e.id
		base:SetAttribute("Rareza", e.id)
		local ring = cyl(ped, "AnilloRareza", 0.4, 4.6, CFrame.new(x, 1 + h - 0.3, z), e.r.color, Enum.Material.Neon, { CanCollide = false })
		ring.CastShadow = false
		light(ring, e.r.color, 9, 1.2)
		-- Apartado 11: cada pedestal con zócalo, plataforma superior y adornos (antes era un cilindro con anillo)
		cyl(ped, "ZocaloPedestal", 0.5, 5.2, CFrame.new(x, 1.25, z), rgb(110, 70, 200), Enum.Material.SmoothPlastic, { CanCollide = false })
		cyl(ped, "PlataformaPedestal", 0.35, 5, CFrame.new(x, 1 + h + 0.175, z), rgb(255, 200, 60), Enum.Material.Metal)
		base:SetAttribute("TopY", 1 + h + 0.35)
		for _, sx in ipairs({ -1, 1 }) do
			local gema = part(ped, { Name = "GemaPedestal", Size = Vector3.new(0.6, 0.6, 0.6), Color = sx < 0 and rgb(160, 110, 255) or rgb(90, 180, 255),
				Material = Enum.Material.Neon, CanCollide = false, CastShadow = false,
				CFrame = CFrame.new(x + sx * 2.1, 1 + h * 0.75, z + 1.2) * CFrame.Angles(math.rad(45), 0, math.rad(45)) })
			gema:SetAttribute("Decor", true)
		end
		local tag = part(ped, { Name = "PlacaRareza", Size = Vector3.new(3.6, 1, 0.3), CFrame = CFrame.new(x, 1 + h * 0.45, z + 2.15),
			Color = e.r.color, Material = Enum.Material.SmoothPlastic, CanCollide = false })
		textOn(tag, Enum.NormalId.Back, e.r.label, WHITE, 30)
	end
	local p = part(m, { Name = "LuzSalon", Size = Vector3.one, CFrame = CFrame.new(cx, 13, cz), Transparency = 1, CanCollide = false })
	light(p, rgb(255, 235, 200), 26, 1.4)
	-- Apartado 11 (arcos): arco de medio punto rebajado entre columnas, delante y a los lados (detrás está el muro)
	local MORADO, ORO_S = rgb(130, 90, 220), rgb(255, 200, 60)
	local function arco(a, b)
		local mid = (a + b) / 2
		local dir = (b - a).Unit
		local half = (b - a).Magnitude / 2
		local rise = 4.4
		local prev
		for k = 0, 10 do
			local t = math.pi * k / 10
			local pt = mid - dir * math.cos(t) * half + Vector3.new(0, math.sin(t) * rise, 0)
			if prev then
				local seg = pt - prev
				part(m, { Name = "DovelaSalon", Size = Vector3.new(1.2, 0.8, seg.Magnitude + 0.3), CFrame = CFrame.lookAt((pt + prev) / 2, pt),
					Color = MORADO, Material = Enum.Material.SmoothPlastic, CanCollide = false })
			end
			prev = pt
		end
		local top = mid + Vector3.new(0, rise, 0)
		part(m, { Name = "ClaveSalon", Size = Vector3.new(1.4, 1.4, 1), CFrame = CFrame.lookAt(top, top + dir), Color = ORO_S, Material = Enum.Material.Metal,
			CanCollide = false })
		-- relleno entre el arco y el techo (enjuta) para que el arco se lea como parte del edificio
		part(m, { Name = "EnjutaSalon", Size = Vector3.new(0.5, 0.9, half * 2), CFrame = CFrame.lookAt(top + Vector3.new(0, 0.55, 0), top + Vector3.new(0, 0.55, 0) + dir)
			* CFrame.new(0, 0, 0), Color = MORADO, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end
	local xo, zo = W / 2 - 1.2, D / 2 - 1.2
	local y0 = 6.4 -- arranque bajo: la clave queda por debajo del cartel de la fachada
	arco(Vector3.new(cx - xo, y0, cz + zo), Vector3.new(cx + xo, y0, cz + zo)) -- delante
	arco(Vector3.new(cx - xo, y0, cz - zo), Vector3.new(cx - xo, y0, cz + zo)) -- lado
	arco(Vector3.new(cx + xo, y0, cz - zo), Vector3.new(cx + xo, y0, cz + zo)) -- lado
	-- Apartado 11 (iluminación especial): foco de color al pie de cada columna, morado y azul alternos, hacia arriba
	local k = 0
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			k += 1
			local col = (k % 2 == 0) and rgb(90, 170, 255) or rgb(180, 110, 255)
			local fo = part(m, { Name = "FocoColumna", Size = Vector3.new(1.2, 0.4, 1.2), CFrame = CFrame.new(cx + sx * xo, 1.2, cz + sz * zo + sz * 1.3),
				Color = col, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
			local sp = Instance.new("SpotLight")
			sp.Face = Enum.NormalId.Top
			sp.Angle = 50
			sp.Range = 16
			sp.Brightness = 2
			sp.Color = col
			sp.Shadows = false
			sp.Parent = fo
		end
	end
	-- Apartado 11 (símbolos de huellas): huellas moradas a los lados de la alfombra, de la entrada hacia los pedestales
	for i = 0, 4 do
		for _, sx in ipairs({ -1, 1 }) do
			local hx, hz = cx + sx * (4.4 + (i % 2) * 0.8), cz + D / 2 - 2.5 - i * 2.6
			cyl(m, "HuellaSuelo", 0.06, 1.3, CFrame.new(hx, 1.08, hz), rgb(170, 110, 255), Enum.Material.Neon, { CanCollide = false, CastShadow = false })
			for d = -1, 1 do
				cyl(m, "DedoSuelo", 0.06, 0.5, CFrame.new(hx + d * 0.55, 1.08, hz - 0.95 + math.abs(d) * 0.2), rgb(170, 110, 255), Enum.Material.Neon,
					{ CanCollide = false, CastShadow = false })
			end
		end
	end
	-- Apartado 11 (escaparates): dos vitrinas de cristal a los lados de la entrada con una gema mágica que flota
	for _, sx in ipairs({ -1, 1 }) do
		local vx, vz = cx + sx * (W / 2 - 4.2), cz + D / 2 - 2.2
		part(m, { Name = "PieVitrina", Size = Vector3.new(3.2, 2.4, 2.4), CFrame = CFrame.new(vx, 2.2, vz), Color = rgb(110, 70, 200),
			Material = Enum.Material.SmoothPlastic })
		part(m, { Name = "MolduraVitrina", Size = Vector3.new(3.4, 0.25, 2.6), CFrame = CFrame.new(vx, 3.5, vz), Color = ORO_S, Material = Enum.Material.Metal })
		part(m, { Name = "CristalVitrina", Size = Vector3.new(3, 3.2, 2.2), CFrame = CFrame.new(vx, 5.2, vz), Color = rgb(190, 220, 255),
			Material = Enum.Material.Glass, Transparency = 0.6 })
		part(m, { Name = "TapaVitrina", Size = Vector3.new(3.4, 0.3, 2.6), CFrame = CFrame.new(vx, 6.95, vz), Color = ORO_S, Material = Enum.Material.Metal })
		local gem = part(m, { Name = "GemaVitrina", Size = Vector3.new(1.1, 1.6, 1.1), CFrame = CFrame.new(vx, 5.2, vz) * CFrame.Angles(0, math.rad(45), 0),
			Color = sx < 0 and rgb(180, 110, 255) or rgb(90, 180, 255), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		light(gem, gem.Color, 8, 1)
	end
	-- Apartado 20.7: la trasera del muro (lo que se ve al llegar desde la fuente) era una pared morada lisa.
	-- Mural mágico morado y azul con huellas de neón, cartel y cristales brillantes en las esquinas.
	local zb = cz - D / 2 + 0.95 -- cara exterior del muro
	part(m, { Name = "MuralSalon", Size = Vector3.new(W - 6, 9, 0.2), CFrame = CFrame.new(cx, 6.8, zb), Color = rgb(40, 60, 160),
		Material = Enum.Material.SmoothPlastic, CanCollide = false })
	for k, hx in ipairs({ -9, -4.5, 0, 4.5, 9 }) do
		local hy = 4.2 + (k % 2) * 2.4
		local col = k % 2 == 0 and rgb(120, 220, 255) or rgb(220, 140, 255)
		part(m, { Name = "HuellaNeon", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1.8, 1.8),
			CFrame = CFrame.new(cx + hx, hy, zb - 0.15) * CFrame.Angles(0, math.rad(90), 0), Color = col, Material = Enum.Material.Neon, CanCollide = false })
		for d = -1, 1 do
			part(m, { Name = "DedoNeon", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 0.7, 0.7),
				CFrame = CFrame.new(cx + hx + d * 0.8, hy + 1.3 - math.abs(d) * 0.25, zb - 0.15) * CFrame.Angles(0, math.rad(90), 0), Color = col,
				Material = Enum.Material.Neon, CanCollide = false })
		end
	end
	local cartelT = part(m, { Name = "CartelTrasero", Size = Vector3.new(W - 10, 2.6, 0.3), CFrame = CFrame.new(cx, 10.4, zb - 0.2), Color = rgb(60, 30, 120),
		CanCollide = false })
	textOn(cartelT, Enum.NormalId.Front, "🐾 SALÓN DE MASCOTAS", rgb(255, 230, 140), 20)
	for _, sx in ipairs({ -1, 1 }) do
		local x = cx + sx * (W / 2 - 1)
		local cr = part(m, { Name = "CristalMagico", Size = Vector3.new(1.6, 4, 1.6), CFrame = CFrame.new(x, 17.4, cz - D / 2 + 0.5) * CFrame.Angles(0, math.rad(45), 0),
			Color = sx > 0 and rgb(140, 200, 255) or rgb(200, 130, 255), Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.15 })
		light(cr, cr.Color, 14, 1.2)
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = cr.Color
		sp.Parent = cr
	end
	return m
end

-- =====================================================================
-- 🥚 INCUBADORAS (cuadrante sureste de la plaza)
-- =====================================================================
local INCU_C = Vector3.new(31, 0, -13)

local function incubadoras(f)
	local m = Instance.new("Model")
	m.Name = "Incubadoras"
	m.Parent = f
	local cx, cz = INCU_C.X, INCU_C.Z
	part(m, { Name = "SueloIncubadoras", Size = Vector3.new(36, 0.6, 18), CFrame = CFrame.new(cx, 0.3, cz), Color = rgb(70, 80, 105),
		Material = Enum.Material.DiamondPlate })
	part(m, { Name = "FranjaSuelo", Size = Vector3.new(36.4, 0.3, 0.8), CFrame = CFrame.new(cx, 0.55, cz + 9), Color = rgb(255, 200, 40),
		Material = Enum.Material.Neon, CanCollide = false })
	local cartel = part(m, { Name = "CartelIncubadoras", Size = Vector3.new(20, 3.4, 0.6), CFrame = CFrame.new(cx, 12.5, cz - 6),
		Color = rgb(40, 120, 200) })
	textOn(cartel, Enum.NormalId.Back, "🥚 INCUBADORAS", WHITE, 20)
	for _, s in ipairs({ -1, 1 }) do
		part(m, { Name = "PosteCartel", Size = Vector3.new(0.8, 12, 0.8), CFrame = CFrame.new(cx + s * 9.5, 6.5, cz - 6.2), Color = rgb(60, 65, 80),
			Material = Enum.Material.Metal })
	end
	for i, egg in ipairs(Config.Tienda.Huevos) do
		local x = cx + (i - 2) * 11.5
		local z = cz + 1
		local inc = Instance.new("Model")
		inc.Name = "Incubadora_" .. egg.id
		inc:SetAttribute("Huevo", egg.id)
		inc.Parent = m
		-- base de máquina
		local base = cyl(inc, "BaseIncubadora", 2.4, 7.4, CFrame.new(x, 1.8, z), rgb(225, 228, 238), Enum.Material.Metal)
		cyl(inc, "AroColor", 0.5, 7.8, CFrame.new(x, 2.9, z), egg.color, Enum.Material.Neon, { CanCollide = false })
		-- cúpula de cristal
		part(inc, { Name = "Cupula", Shape = Enum.PartType.Ball, Size = Vector3.new(7, 7, 7), CFrame = CFrame.new(x, 5.4, z),
			Color = rgb(200, 235, 255), Material = Enum.Material.Glass, Transparency = 0.65, CanCollide = false, CastShadow = false })
		cyl(inc, "Tapa", 0.8, 3, CFrame.new(x, 8.8, z), rgb(225, 228, 238), Enum.Material.Metal)
		local bulb = part(inc, { Name = "Bombilla", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), CFrame = CFrame.new(x, 9.6, z),
			Color = egg.color, Material = Enum.Material.Neon, CanCollide = false })
		light(bulb, egg.color, 14, 1.6)
		-- ancla donde el cliente pone el huevo 3D (el servidor deja una esfera invisible)
		local anchor = part(inc, { Name = "AnclaHuevo", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(x, 5.6, z), Transparency = 1,
			CanCollide = false, CanQuery = false, CanTouch = false })
		anchor:SetAttribute("Huevo", egg.id)
		-- panel con nombre y precio
		local panel = part(inc, { Name = "PanelIncubadora", Size = Vector3.new(6.6, 2.6, 0.4), CFrame = CFrame.new(x, 1.6, z + 3.9) * CFrame.Angles(math.rad(-15), 0, 0),
			Color = rgb(30, 32, 48), CanCollide = false })
		local minTxt = "desde 💰 " .. Formulas.Abbrev(egg.minimo or 0)
		textOn(panel, Enum.NormalId.Back, egg.nombre .. "\n<font size='12' color='#FFE27A'>" .. minTxt .. "</font>", WHITE, 22)
		-- prompt: abre Tienda+ en Huevos
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Abrir huevos"
		pr.ObjectText = egg.nombre
		pr.KeyboardKeyCode = Enum.KeyCode.E
		pr.HoldDuration = 0
		pr.MaxActivationDistance = 11
		pr.RequiresLineOfSight = false
		pr:SetAttribute("AbreTienda", "Huevos")
		pr.Parent = base
		-- Apartado 12: soporte, detalles tecnológicos y efectos ambientales (antes: base, aro, cúpula y bombilla)
		local METAL, OSCURO = rgb(190, 195, 210), rgb(45, 50, 65)
		-- soporte: tres garras metálicas que sujetan el huevo
		for k = 0, 2 do
			local a = k * 2 * math.pi / 3 + math.pi / 2
			local px, pz = x + math.cos(a) * 1.75, z + math.sin(a) * 1.75
			part(inc, { Name = "GarraSoporte", Size = Vector3.new(0.35, 1.8, 0.5), Color = METAL, Material = Enum.Material.Metal, CanCollide = false,
				CFrame = CFrame.lookAt(Vector3.new(px, 3.9, pz), Vector3.new(x, 3.9, z)) * CFrame.Angles(math.rad(-18), 0, 0) })
			part(inc, { Name = "PuntaGarra", Shape = Enum.PartType.Ball, Size = Vector3.new(0.45, 0.45, 0.45), Color = egg.color,
				Material = Enum.Material.Neon, CanCollide = false, CastShadow = false,
				CFrame = CFrame.new(x + math.cos(a) * 1.45, 4.8, z + math.sin(a) * 1.45) })
		end
		-- detalles tecnológicos: consola trasera con pilotos, barra de carga y dos tubos hasta la base
		local bz = z - 4.6
		part(inc, { Name = "ConsolaIncubadora", Size = Vector3.new(3.2, 6.2, 1.2), CFrame = CFrame.new(x, 3.7, bz), Color = OSCURO,
			Material = Enum.Material.Metal })
		part(inc, { Name = "RejillaConsola", Size = Vector3.new(2.6, 0.9, 0.1), CFrame = CFrame.new(x, 4.4, bz + 0.62), Color = rgb(90, 95, 110),
			Material = Enum.Material.DiamondPlate, CanCollide = false })
		for j, col in ipairs({ rgb(90, 255, 120), rgb(255, 210, 60), rgb(255, 80, 80) }) do
			part(inc, { Name = "Piloto", Shape = Enum.PartType.Ball, Size = Vector3.new(0.35, 0.35, 0.35), Color = col, Material = Enum.Material.Neon,
				CanCollide = false, CastShadow = false, CFrame = CFrame.new(x - 0.9 + (j - 1) * 0.9, 6.2, bz + 0.62) })
		end
		part(inc, { Name = "BarraCarga", Size = Vector3.new(2.4, 0.35, 0.1), CFrame = CFrame.new(x, 5.4, bz + 0.62), Color = egg.color,
			Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		for _, sx in ipairs({ -1, 1 }) do
			cyl(inc, "TuboIncubadora", 2.2, 0.45, CFrame.new(x + sx * 1.1, 2.6, bz + 1.7) * CFrame.Angles(math.rad(90), 0, 0), METAL, Enum.Material.Metal,
				{ CanCollide = false })
		end
		-- efecto ambiental: vapor suave que sale del aro
		local vapor = Instance.new("ParticleEmitter")
		vapor.Name = "Vapor"
		vapor.Texture = "rbxasset://textures/particles/smoke_main.dds"
		vapor.Color = ColorSequence.new(Color3.new(1, 1, 1), egg.color)
		vapor.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) })
		vapor.Size = NumberSequence.new(1.2, 2.6)
		vapor.Lifetime = NumberRange.new(1.5, 2.5)
		vapor.Rate = 3
		vapor.Speed = NumberRange.new(0.6, 1.2)
		vapor.SpreadAngle = Vector2.new(60, 60)
		vapor.LightEmission = 0.2
		vapor.Parent = inc:FindFirstChild("AroColor")
		-- huevo premium (el último y más caro): halo dorado inclinado alrededor de la cúpula y estrellas
		if i == #Config.Tienda.Huevos then
			-- anillo de 12 piezas doradas inclinado alrededor de la cúpula
			local inclin = CFrame.new(x, 5.6, z) * CFrame.Angles(math.rad(18), 0, 0)
			for k = 0, 11 do
				local a = k * math.pi / 6
				part(inc, { Name = "HaloPremium", Size = Vector3.new(0.3, 0.3, 2.5), Color = rgb(255, 210, 80), Material = Enum.Material.Neon,
					CanCollide = false, CastShadow = false,
					CFrame = inclin * CFrame.Angles(0, a, 0) * CFrame.new(4.6, 0, 0) })
			end
			local st = Instance.new("ParticleEmitter")
			st.Name = "EstrellasPremium"
			st.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			st.Color = ColorSequence.new(rgb(255, 230, 140), rgb(200, 140, 255))
			st.Size = NumberSequence.new(0.35, 0)
			st.Lifetime = NumberRange.new(1, 1.8)
			st.Rate = 8
			st.Speed = NumberRange.new(0.5, 1.5)
			st.SpreadAngle = Vector2.new(180, 180)
			st.Parent = inc:FindFirstChild("Bombilla")
		end
	end
	return m
end

-- =====================================================================
-- 🏪 TIENDAS (fase D) en la plaza del Mercado. Se construyen en el origen mirando a +Z y luego se colocan.
-- =====================================================================
local function wedge(parent, props)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	w.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		w[k] = v
	end
	w.Parent = parent
	return w
end

local function prompt(parent, action, object, attr, value)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = object
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false
	pr:SetAttribute(attr, value)
	pr.Parent = parent
	return pr
end

-- 💰 Tienda de monedas: madera, toldos de rayas, barriles y cajas. Abre Tienda+ por los huevos (ALPHA 1.4: antes, lanzables).
local function tiendaMonedas(f)
	local m = Instance.new("Model")
	m.Name = "TiendaMonedas"
	m.Parent = f
	local W, D, H = 22, 14, 11
	local WOOD, WOOD2, DARKW = rgb(170, 115, 65), rgb(140, 92, 50), rgb(95, 60, 35)
	part(m, { Name = "SueloTienda", Size = Vector3.new(W, 0.8, D), CFrame = CFrame.new(0, 0.4, 0), Color = DARKW, Material = Enum.Material.WoodPlanks })
	-- paredes (fondo y laterales) de tablones
	part(m, { Name = "ParedFondo", Size = Vector3.new(W, H, 1), CFrame = CFrame.new(0, H / 2 + 0.8, -D / 2 + 0.5), Color = WOOD, Material = Enum.Material.WoodPlanks })
	for _, s in ipairs({ -1, 1 }) do
		part(m, { Name = "ParedLado", Size = Vector3.new(1, H, D), CFrame = CFrame.new(s * (W / 2 - 0.5), H / 2 + 0.8, 0), Color = WOOD,
			Material = Enum.Material.WoodPlanks })
		part(m, { Name = "Viga", Size = Vector3.new(1.4, H + 1, 1.4), CFrame = CFrame.new(s * (W / 2 - 0.5), H / 2 + 1.2, D / 2 - 0.4), Color = DARKW,
			Material = Enum.Material.Wood })
	end
	part(m, { Name = "VigaFrente", Size = Vector3.new(W, 1.4, 1.4), CFrame = CFrame.new(0, H + 0.8, D / 2 - 0.4), Color = DARKW, Material = Enum.Material.Wood })
	-- tejado a dos aguas (cuñas con el lado alto hacia el centro)
	for _, s in ipairs({ -1, 1 }) do
		wedge(m, { Name = "TejadoTienda", Size = Vector3.new(D + 3, 5, W / 2 + 1), Color = rgb(190, 60, 50), Material = Enum.Material.Slate,
			CFrame = CFrame.new(s * (W / 4 + 0.25), H + 4, 0) * CFrame.Angles(0, -s * math.rad(90), 0) })
	end
	-- toldo de rayas sobre el mostrador
	local stripes = 11
	for i = 1, stripes do
		local x = -W / 2 + (i - 0.5) * (W / stripes)
		wedge(m, { Name = "Toldo", Size = Vector3.new(W / stripes, 2, 4.5), CFrame = CFrame.new(x, H - 0.6, D / 2 + 2.1) * CFrame.Angles(0, math.pi, 0),
			Color = i % 2 == 0 and rgb(255, 205, 50) or rgb(255, 135, 30), Material = Enum.Material.Fabric, CanCollide = false }) -- apartado 13: toldo amarillo y naranja
	end
	-- mostrador
	local counter = part(m, { Name = "Mostrador", Size = Vector3.new(W - 6, 3.4, 2.4), CFrame = CFrame.new(0, 2.5, D / 2 - 2.5), Color = WOOD2,
		Material = Enum.Material.WoodPlanks })
	part(m, { Name = "TapaMostrador", Size = Vector3.new(W - 5.4, 0.4, 3), CFrame = CFrame.new(0, 4.4, D / 2 - 2.5), Color = DARKW, Material = Enum.Material.Wood })
	-- monedas apiladas sobre el mostrador
	for i = 1, 4 do
		for k = 1, i do
			cyl(m, "MonedaPila", 0.35, 1.4, CFrame.new(-6 + i * 1.8, 4.6 + k * 0.36, D / 2 - 2.5), rgb(255, 200, 40), Enum.Material.Metal, { CanCollide = false })
		end
	end
	-- estanterías al fondo con cajas de colores
	for row = 0, 1 do
		part(m, { Name = "Estante", Size = Vector3.new(W - 4, 0.4, 2), CFrame = CFrame.new(0, 3.5 + row * 3.2, -D / 2 + 2), Color = DARKW, Material = Enum.Material.Wood })
		for i = 1, 7 do
			part(m, { Name = "Caja", Size = Vector3.new(1.6, 1.6, 1.6), CFrame = CFrame.new(-8.5 + i * 2.4, 4.5 + row * 3.2, -D / 2 + 2),
				Color = ({ rgb(90, 170, 255), rgb(255, 180, 60), rgb(120, 220, 120), rgb(235, 90, 120) })[(i + row) % 4 + 1], CanCollide = false })
		end
	end
	-- barriles y sacos en la puerta
	for _, s in ipairs({ -1, 1 }) do
		cyl(m, "Barril", 3, 2.6, CFrame.new(s * (W / 2 + 1.8), 2.3, D / 2 - 1), WOOD2, Enum.Material.Wood)
		cyl(m, "AroBarril", 0.3, 2.75, CFrame.new(s * (W / 2 + 1.8), 3.2, D / 2 - 1), rgb(80, 80, 90), Enum.Material.Metal, { CanCollide = false })
		part(m, { Name = "Saco", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), CFrame = CFrame.new(s * (W / 2 + 1.6), 1.9, D / 2 + 1.8),
			Color = rgb(215, 185, 130), Material = Enum.Material.Fabric })
	end
	-- cartel y moneda gigante
	local cartel = part(m, { Name = "CartelTienda", Size = Vector3.new(14, 3.4, 0.6), CFrame = CFrame.new(0, H + 2.6, D / 2 + 2.6), Color = rgb(255, 200, 40) })
	textOn(cartel, Enum.NormalId.Back, "💰 TIENDA", rgb(110, 60, 20), 20)
	local coin = cyl(m, "MonedaGigante", 0.8, 5, CFrame.new(0, H + 7.5, 0) * CFrame.Angles(0, math.rad(90), 0), rgb(255, 205, 50), Enum.Material.Metal,
		{ CanCollide = false })
	textOn(coin, Enum.NormalId.Right, "$", rgb(160, 100, 10), 40)
	textOn(coin, Enum.NormalId.Left, "$", rgb(160, 100, 10), 40)
	local lamp = part(m, { Name = "LuzTienda", Size = Vector3.one, CFrame = CFrame.new(0, H - 1, 0), Transparency = 1, CanCollide = false })
	light(lamp, rgb(255, 220, 160), 20, 1.3)
	-- Apartado 13 (escaparates): ventana con marco en cada pared lateral y productos en el alféizar
	for _, s in ipairs({ -1, 1 }) do
		local wx = s * (W / 2 + 0.05)
		part(m, { Name = "MarcoEscaparate", Size = Vector3.new(0.3, 4.6, 6.4), CFrame = CFrame.new(wx, 6, -0.5), Color = DARKW, Material = Enum.Material.Wood,
			CanCollide = false })
		part(m, { Name = "CristalEscaparate", Size = Vector3.new(0.35, 3.8, 5.6), CFrame = CFrame.new(wx, 6, -0.5), Color = rgb(200, 230, 255),
			Material = Enum.Material.Glass, Transparency = 0.45, CanCollide = false })
		part(m, { Name = "AlfeizarEscaparate", Size = Vector3.new(1.6, 0.35, 6.6), CFrame = CFrame.new(wx + s * 0.7, 3.95, -0.5), Color = DARKW,
			Material = Enum.Material.Wood })
		-- apartado 22: foco cálido sobre lo que se expone (el prompt pide luz puntual en los escaparates)
		local foco = part(m, { Name = "FocoEscaparate", Size = Vector3.new(0.6, 0.25, 1.4), CFrame = CFrame.new(wx + s * 0.6, 8.2, -0.5),
			Color = rgb(255, 225, 150), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Color = rgb(255, 215, 150)
		sl.Range = 9
		sl.Brightness = 1.6
		sl.Angle = 70
		sl.Parent = foco
		for k = -1, 1 do
			local px = wx + s * 0.75
			if k == 0 then
				cyl(m, "ProductoEscaparate", 0.3, 1.2, CFrame.new(px, 4.3, -0.5), rgb(255, 205, 50), Enum.Material.Metal, { CanCollide = false })
				cyl(m, "ProductoEscaparate", 0.3, 1.2, CFrame.new(px, 4.6, -0.5), rgb(255, 205, 50), Enum.Material.Metal, { CanCollide = false })
			else
				part(m, { Name = "ProductoEscaparate", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(px, 4.62, -0.5 + k * 2),
					Color = k < 0 and rgb(90, 170, 255) or rgb(235, 90, 120), CanCollide = false })
			end
		end
	end
	-- Apartado 13 (decoración comercial): banderines de colores bajo la viga (no se llaman "Banderin": SlopLimpieza borra ese nombre) y cartel "ABIERTO" en el mostrador
	for i = 0, 10 do
		local bx = -W / 2 + 1.5 + i * ((W - 3) / 10)
		wedge(m, { Name = "GuirnaldaTienda", Size = Vector3.new(0.1, 1.2, 1.1), Color = ({ rgb(255, 90, 90), rgb(255, 205, 50), rgb(90, 200, 120), rgb(90, 170, 255) })[i % 4 + 1],
			CFrame = CFrame.new(bx, H - 2.3, D / 2 - 0.2) * CFrame.Angles(0, math.rad(90), math.pi), CanCollide = false, CastShadow = false })
	end
	-- cuerda de la guirnalda
	part(m, { Name = "CuerdaGuirnalda", Size = Vector3.new(W - 2, 0.12, 0.12), CFrame = CFrame.new(0, H - 1.7, D / 2 - 0.2), Color = rgb(240, 230, 210),
		CanCollide = false, CastShadow = false })
	local abierto = part(m, { Name = "CartelAbierto", Size = Vector3.new(4.4, 1.3, 0.2), CFrame = CFrame.new(0, 2.4, D / 2 - 1.18), Color = rgb(60, 140, 70),
		CanCollide = false })
	textOn(abierto, Enum.NormalId.Back, "✔ ABIERTO", WHITE, 30)
	prompt(counter, "Ver la tienda", "💰 Tienda", "AbreTienda", "Huevos")
	return m
end

-- 💎 Tienda premium: cristal morado y azul, neón y un diamante gigante. Abre Tienda+.
local function tiendaPremium(f)
	local m = Instance.new("Model")
	m.Name = "TiendaPremium"
	m.Parent = f
	local W, D, H = 18, 16, 13
	local PURP, BLUE, NEON = rgb(120, 60, 220), rgb(60, 120, 255), rgb(120, 220, 255)
	part(m, { Name = "SueloPremium", Size = Vector3.new(W + 2, 0.8, D + 2), CFrame = CFrame.new(0, 0.4, 0), Color = rgb(30, 25, 55), Material = Enum.Material.Marble })
	part(m, { Name = "BordeSuelo", Size = Vector3.new(W + 2.4, 0.3, D + 2.4), CFrame = CFrame.new(0, 0.7, 0), Color = NEON, Material = Enum.Material.Neon, CanCollide = false })
	-- paredes de cristal (la del frente con hueco de puerta)
	part(m, { Name = "CristalFondo", Size = Vector3.new(W, H, 0.6), CFrame = CFrame.new(0, H / 2 + 0.8, -D / 2), Color = PURP, Material = Enum.Material.Glass, Transparency = 0.35 })
	for _, s in ipairs({ -1, 1 }) do
		part(m, { Name = "CristalLado", Size = Vector3.new(0.6, H, D), CFrame = CFrame.new(s * W / 2, H / 2 + 0.8, 0), Color = BLUE, Material = Enum.Material.Glass, Transparency = 0.35 })
		part(m, { Name = "CristalFrente", Size = Vector3.new(W / 2 - 3.5, H, 0.6), CFrame = CFrame.new(s * (W / 4 + 1.75), H / 2 + 0.8, D / 2), Color = PURP,
			Material = Enum.Material.Glass, Transparency = 0.35 })
	end
	part(m, { Name = "DintelPuerta", Size = Vector3.new(7, H - 8, 0.6), CFrame = CFrame.new(0, 8.8 + (H - 8) / 2, D / 2), Color = PURP, Material = Enum.Material.Glass, Transparency = 0.35 })
	-- aristas de neón
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part(m, { Name = "AristaNeon", Size = Vector3.new(0.8, H, 0.8), CFrame = CFrame.new(sx * W / 2, H / 2 + 0.8, sz * D / 2), Color = NEON, Material = Enum.Material.Neon,
				CanCollide = false })
		end
		part(m, { Name = "MarcoPuerta", Size = Vector3.new(0.6, 8, 0.8), CFrame = CFrame.new(sx * 3.5, 4.8, D / 2), Color = NEON, Material = Enum.Material.Neon, CanCollide = false })
	end
	part(m, { Name = "TechoPremium", Size = Vector3.new(W + 1, 1, D + 1), CFrame = CFrame.new(0, H + 1.3, 0), Color = rgb(40, 30, 80), Material = Enum.Material.SmoothPlastic })
	part(m, { Name = "CornisaNeon", Size = Vector3.new(W + 1.4, 0.4, D + 1.4), CFrame = CFrame.new(0, H + 0.7, 0), Color = rgb(200, 120, 255), Material = Enum.Material.Neon, CanCollide = false })
	-- diamante gigante encima
	local gem = part(m, { Name = "Diamante", Size = Vector3.new(4.5, 4.5, 4.5), CFrame = CFrame.new(0, H + 6, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = rgb(150, 220, 255), Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false, Reflectance = 0.2 })
	light(gem, rgb(150, 200, 255), 22, 2)
	-- interior: pedestal con gema y alfombra
	part(m, { Name = "AlfombraPremium", Size = Vector3.new(5, 0.12, D - 2), CFrame = CFrame.new(0, 0.86, 0), Color = rgb(170, 40, 120), Material = Enum.Material.Fabric, CanCollide = false })
	local ped = cyl(m, "PedestalPremium", 3.2, 3.6, CFrame.new(0, 2.4, -D / 2 + 4), rgb(240, 240, 250), Enum.Material.Marble)
	local g2 = part(m, { Name = "GemaPremium", Size = Vector3.new(1.8, 1.8, 1.8), CFrame = CFrame.new(0, 5, -D / 2 + 4) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		Color = rgb(200, 120, 255), Material = Enum.Material.Neon, CanCollide = false })
	light(g2, rgb(200, 140, 255), 16, 1.6)
	for _, s in ipairs({ -1, 1 }) do
		part(m, { Name = "Vitrina", Size = Vector3.new(2.4, 3, 6), CFrame = CFrame.new(s * (W / 2 - 2.2), 2.3, -1), Color = rgb(60, 50, 110) })
		part(m, { Name = "CristalVitrina", Size = Vector3.new(2.4, 2, 6), CFrame = CFrame.new(s * (W / 2 - 2.2), 4.8, -1), Color = rgb(200, 230, 255),
			Material = Enum.Material.Glass, Transparency = 0.6, CanCollide = false })
		for k = -1, 1 do
			part(m, { Name = "Joya", Size = Vector3.new(0.8, 0.8, 0.8), CFrame = CFrame.new(s * (W / 2 - 2.2), 4.3, -1 + k * 1.8) * CFrame.Angles(0, math.rad(45), math.rad(45)),
				Color = ({ rgb(255, 90, 160), rgb(120, 220, 255), rgb(255, 220, 80) })[k + 2], Material = Enum.Material.Neon, CanCollide = false })
		end
	end
	local cartel = part(m, { Name = "CartelPremium", Size = Vector3.new(14, 3.2, 0.5), CFrame = CFrame.new(0, H + 3.1, D / 2 + 0.6), Color = rgb(40, 30, 80) })
	textOn(cartel, Enum.NormalId.Back, "💎 TIENDA+", rgb(200, 230, 255), 20)
	local lamp = part(m, { Name = "LuzPremium", Size = Vector3.one, CFrame = CFrame.new(0, H - 1, 0), Transparency = 1, CanCollide = false })
	light(lamp, rgb(190, 160, 255), 22, 1.5)
	-- Apartado 13: el prompt pide morado, VERDE y azul eléctrico, plataformas para productos, carteles premium e iluminación especial
	local VERDE, AZUL_E = rgb(40, 220, 80), rgb(40, 140, 255)
	part(m, { Name = "FranjaVerde", Size = Vector3.new(W + 1.6, 0.25, D + 1.6), CFrame = CFrame.new(0, H + 0.35, 0), Color = VERDE, Material = Enum.Material.Neon,
		CanCollide = false, CastShadow = false })
	-- dos plataformas de exposición con anillo de neón: un huevo premium y una poción de boost
	for _, s in ipairs({ -1, 1 }) do
		local px, pz = s * 5.6, D / 2 - 3.6
		cyl(m, "PlataformaProducto", 1.4, 3.2, CFrame.new(px, 1.5, pz), rgb(35, 30, 70), Enum.Material.SmoothPlastic)
		local aro = cyl(m, "AroPlataforma", 0.25, 3.5, CFrame.new(px, 2.25, pz), s < 0 and VERDE or AZUL_E, Enum.Material.Neon, { CanCollide = false, CastShadow = false })
		light(aro, aro.Color, 8, 1.2)
		if s < 0 then
			-- huevo premium expuesto
			part(m, { Name = "ProductoHuevo", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 2.1, 1.6), CFrame = CFrame.new(px, 3.4, pz), Color = rgb(150, 90, 255),
				Material = Enum.Material.SmoothPlastic, CanCollide = false })
			part(m, { Name = "ProductoHuevoFranja", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.7, 1.7), CFrame = CFrame.new(px, 3.4, pz) * CFrame.Angles(0, 0, math.rad(90)),
				Color = VERDE, Material = Enum.Material.Neon, CanCollide = false })
		else
			-- poción de boost expuesta
			part(m, { Name = "ProductoPocion", Shape = Enum.PartType.Ball, Size = Vector3.new(1.7, 1.7, 1.7), CFrame = CFrame.new(px, 3.1, pz), Color = AZUL_E,
				Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false })
			cyl(m, "ProductoPocionCuello", 0.9, 0.6, CFrame.new(px, 4.2, pz), rgb(200, 230, 255), Enum.Material.Glass, { CanCollide = false })
			cyl(m, "ProductoPocionTapon", 0.35, 0.7, CFrame.new(px, 4.75, pz), rgb(255, 205, 50), Enum.Material.Metal, { CanCollide = false })
		end
	end
	-- cartel premium sobre la puerta (además del de arriba)
	local vip = part(m, { Name = "CartelVIP", Size = Vector3.new(6.4, 1.6, 0.3), CFrame = CFrame.new(0, 10.6, D / 2 + 0.5), Color = rgb(30, 25, 60), CanCollide = false })
	textOn(vip, Enum.NormalId.Back, "★ PREMIUM ★", VERDE, 24)
	-- iluminación especial: focos verdes y azules en el suelo que iluminan el cristal desde fuera
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local col = (sx * sz > 0) and VERDE or AZUL_E
			local fo = part(m, { Name = "FocoPremium", Size = Vector3.new(1, 0.5, 1), CFrame = CFrame.new(sx * (W / 2 + 1.6), 1.05, sz * (D / 2 + 1.6)), Color = col,
				Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
			local sp = Instance.new("SpotLight")
			sp.Face = Enum.NormalId.Top
			sp.Angle = 60
			sp.Range = 18
			sp.Brightness = 2.5
			sp.Color = col
			sp.Shadows = false
			sp.Parent = fo
		end
	end
	prompt(ped, "Abrir Tienda+", "💎 Tienda premium", "AbreTienda", "Boosts")
	return m
end

-- =====================================================================
-- 🌾 GRANJAS (fase E): granero, molino y casita al fondo de cada parcela, fuera de la zona donde pasean las
-- criaturas (ZonaMascotas). Solo decoran: no cambian el guardado ni el aforo. Las aspas las gira el cliente
-- (SalonMascotas), así no gastan red.
-- =====================================================================
local function granero(m, x, z)
	local RED, WHITE2 = rgb(185, 50, 45), rgb(245, 240, 230)
	local W, D, H = 12, 8, 7
	part(m, { Name = "ParedGranero", Size = Vector3.new(W, H, D), CFrame = CFrame.new(x, H / 2, z), Color = RED, Material = Enum.Material.WoodPlanks })
	for _, s in ipairs({ -1, 1 }) do
		wedge(m, { Name = "TejadoGranero", Size = Vector3.new(D + 1, 3.5, W / 2 + 0.6), Color = rgb(110, 70, 45), Material = Enum.Material.WoodPlanks,
			CFrame = CFrame.new(x + s * (W / 4 + 0.15), H + 1.75, z) * CFrame.Angles(0, -s * math.rad(90), 0) })
	end
	local door = part(m, { Name = "PortonGranero", Size = Vector3.new(5, 5.2, 0.3), CFrame = CFrame.new(x, 2.6, z - D / 2 - 0.1), Color = WHITE2, Material = Enum.Material.WoodPlanks })
	for _, a in ipairs({ 1, -1 }) do
		part(m, { Name = "AspaPorton", Size = Vector3.new(0.4, 6.6, 0.2), CFrame = door.CFrame * CFrame.new(0, 0, -0.2) * CFrame.Angles(0, 0, a * math.atan2(5, 5.2)),
			Color = RED, CanCollide = false })
	end
	part(m, { Name = "VentanaGranero", Size = Vector3.new(2.2, 2.2, 0.3), CFrame = CFrame.new(x, H + 1, z - D / 2 - 0.1), Color = WHITE2 })
	-- pacas de heno junto a la puerta
	for i = 0, 1 do
		part(m, { Name = "PacaGranero", Size = Vector3.new(2.6, 1.8, 1.8), CFrame = CFrame.new(x + W / 2 - 1 - i * 2.8, 0.9, z - D / 2 - 1.6), Color = rgb(230, 195, 90),
			Material = Enum.Material.Grass })
	end
end

local function molino(m, x, z, tag)
	cyl(m, "TorreMolinoParcela", 12, 4.6, CFrame.new(x, 6, z), rgb(235, 225, 205), Enum.Material.Brick)
	-- tejado cónico hecho con 4 cuñas
	for k = 0, 3 do
		wedge(m, { Name = "TejadoMolinoParcela", Size = Vector3.new(5.2, 3, 2.6), Color = rgb(110, 70, 160),
			CFrame = CFrame.new(x, 13.5, z) * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0, -1.3) })
	end
	local hub = cyl(m, "EjeMolino", 1.2, 1.2, CFrame.new(x, 10, z - 2.8) * CFrame.Angles(0, math.rad(90), 0), rgb(80, 60, 45), Enum.Material.Wood,
		{ CanCollide = false })
	local aspas = Instance.new("Model")
	aspas.Name = "AspasMolinoParcela"
	aspas.Parent = m
	for k = 0, 3 do
		local a = k * math.pi / 2
		part(aspas, { Name = "Aspa", Size = Vector3.new(1.3, 6, 0.2), CFrame = CFrame.new(x, 10, z - 3.5) * CFrame.Angles(0, 0, a) * CFrame.new(0, 3.4, 0),
			Color = rgb(245, 240, 225), Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false, CanTouch = false })
	end
	aspas.PrimaryPart = hub
	aspas:SetAttribute("Centro", Vector3.new(x, 10, z - 3.5))
	game:GetService("CollectionService"):AddTag(aspas, tag)
	part(m, { Name = "PuertaMolino", Size = Vector3.new(1.8, 3, 0.3), CFrame = CFrame.new(x, 1.5, z - 2.35), Color = rgb(110, 75, 45), Material = Enum.Material.Wood })
end

local function casita(m, x, z, pal)
	local W, D, H = 9, 7, 6
	pal = pal or { pared = rgb(250, 235, 200), tejado = rgb(150, 95, 55) }
	part(m, { Name = "ParedCasa", Size = Vector3.new(W, H, D), CFrame = CFrame.new(x, H / 2, z), Color = pal.pared, Material = Enum.Material.Plaster })
	for _, s in ipairs({ -1, 1 }) do
		wedge(m, { Name = "TejadoCasa", Size = Vector3.new(D + 1, 3, W / 2 + 0.6), Color = pal.tejado, Material = Enum.Material.WoodPlanks,
			CFrame = CFrame.new(x + s * (W / 4 + 0.15), H + 1.5, z) * CFrame.Angles(0, -s * math.rad(90), 0) })
		part(m, { Name = "VentanaCasa", Size = Vector3.new(1.8, 1.8, 0.3), CFrame = CFrame.new(x + s * 2.6, H * 0.6, z - D / 2 - 0.1), Color = rgb(150, 210, 255),
			Material = Enum.Material.Glass, Transparency = 0.2 })
	end
	part(m, { Name = "PuertaCasa", Size = Vector3.new(2, 3.6, 0.3), CFrame = CFrame.new(x, 1.8, z - D / 2 - 0.1), Color = rgb(120, 80, 50), Material = Enum.Material.Wood })
	part(m, { Name = "Chimenea", Size = Vector3.new(1.2, 3, 1.2), CFrame = CFrame.new(x + 2.4, H + 2.6, z + 1.5), Color = rgb(150, 80, 70), Material = Enum.Material.Brick })
	local flowers = { rgb(255, 120, 160), rgb(255, 220, 80), rgb(180, 130, 255) }
	for i = -1, 1 do
		part(m, { Name = "MacetaCasa", Size = Vector3.new(1.2, 0.8, 0.8), CFrame = CFrame.new(x + i * 2.8, 0.4, z - D / 2 - 1), Color = rgb(170, 90, 60) })
		part(m, { Name = "FlorCasa", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(x + i * 2.8, 1.2, z - D / 2 - 1), Color = flowers[i + 2],
			CanCollide = false })
	end
end

-- Apartado 20.11: huerto y tractor de serie en cada parcela (sin colisión el huerto; el tractor sí choca).
-- Huerto: esquina del fondo a la derecha de la zona de paseo (deja libres el estanque, la fuente y el bebedero).
-- Tractor: esquina de delante a la izquierda, dentro de la zona (fuera quedan farolas, bancos y la entrada).
local TIERRA, HOJA = rgb(96, 64, 42), rgb(70, 165, 70)
local function huerto(m, x0, z0)
	-- x0..x0+9, z0..z0+11
	part(m, { Name = "BordeHuerto", Size = Vector3.new(10, 0.5, 12), CFrame = CFrame.new(x0 + 4.5, 0.25, z0 + 5.5), Color = rgb(150, 100, 60),
		Material = Enum.Material.WoodPlanks, CanCollide = false })
	for r = 0, 3 do
		local x = x0 + 0.9 + r * 2.4
		part(m, { Name = "SurcoHuerto", Size = Vector3.new(1.7, 0.35, 11), CFrame = CFrame.new(x, 0.6, z0 + 5.5), Color = TIERRA,
			Material = Enum.Material.Ground, CanCollide = false })
		for k = 0, 4 do
			local z = z0 + 1 + k * 2.2
			if r % 3 == 0 then -- zanahorias: hojas y punta naranja
				part(m, { Name = "Zanahoria", Size = Vector3.new(0.45, 0.5, 0.45), CFrame = CFrame.new(x, 0.95, z), Color = rgb(255, 140, 40), CanCollide = false })
				for h = -1, 1 do
					part(m, { Name = "HojaZanahoria", Size = Vector3.new(0.15, 0.9, 0.15), CFrame = CFrame.new(x, 1.6, z) * CFrame.Angles(0, 0, math.rad(h * 22)),
						Color = HOJA, CanCollide = false })
				end
			elseif r % 3 == 1 then -- lechugas
				part(m, { Name = "Lechuga", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), CFrame = CFrame.new(x, 1.15, z),
					Color = rgb(120, 210, 90), Material = Enum.Material.Grass, CanCollide = false })
			else -- calabazas
				part(m, { Name = "Calabaza", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.1, 1.4), CFrame = CFrame.new(x, 1.2, z),
					Color = rgb(240, 130, 30), CanCollide = false })
				part(m, { Name = "Rabito", Size = Vector3.new(0.2, 0.4, 0.2), CFrame = CFrame.new(x, 1.9, z), Color = rgb(90, 130, 50), CanCollide = false })
			end
		end
	end
	-- espantapájaros
	local sx, sz = x0 + 9.6, z0 + 11.2
	part(m, { Name = "PaloEspantapajaros", Size = Vector3.new(0.35, 5, 0.35), CFrame = CFrame.new(sx, 2.5, sz), Color = rgb(120, 85, 50), Material = Enum.Material.Wood })
	part(m, { Name = "BrazosEspantapajaros", Size = Vector3.new(3.6, 0.3, 0.3), CFrame = CFrame.new(sx, 3.6, sz), Color = rgb(120, 85, 50), Material = Enum.Material.Wood,
		CanCollide = false })
	part(m, { Name = "CamisaEspantapajaros", Size = Vector3.new(1.6, 1.8, 0.7), CFrame = CFrame.new(sx, 3.3, sz), Color = rgb(60, 120, 200), Material = Enum.Material.Fabric,
		CanCollide = false })
	part(m, { Name = "CabezaEspantapajaros", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), CFrame = CFrame.new(sx, 4.8, sz), Color = rgb(225, 195, 120),
		Material = Enum.Material.Fabric, CanCollide = false })
	cyl(m, "Sombrero", 0.15, 2, CFrame.new(sx, 5.35, sz), rgb(200, 160, 70), Enum.Material.Fabric, { CanCollide = false })
	cyl(m, "CopaSombrero", 0.6, 1, CFrame.new(sx, 5.7, sz), rgb(200, 160, 70), Enum.Material.Fabric, { CanCollide = false })
end

local function tractor(m, x, z)
	local RED, DARK, YEL = rgb(215, 45, 40), rgb(35, 35, 40), rgb(255, 200, 40)
	local function rueda(px, py, pz, d, w)
		part(m, { Name = "Rueda", Shape = Enum.PartType.Cylinder, Size = Vector3.new(w, d, d), CFrame = CFrame.new(px, py, pz), Color = DARK })
		part(m, { Name = "Tapacubos", Shape = Enum.PartType.Cylinder, Size = Vector3.new(w + 0.1, d * 0.45, d * 0.45), CFrame = CFrame.new(px, py, pz),
			Color = YEL, Material = Enum.Material.Metal, CanCollide = false })
	end
	-- mira hacia el fondo (+Z)
	part(m, { Name = "ChasisTractor", Size = Vector3.new(2.6, 1.2, 6.4), CFrame = CFrame.new(x, 1.7, z), Color = RED })
	part(m, { Name = "CapoTractor", Size = Vector3.new(2.2, 1.4, 3), CFrame = CFrame.new(x, 2.9, z + 1.6), Color = RED })
	part(m, { Name = "RejillaTractor", Size = Vector3.new(2, 1.2, 0.2), CFrame = CFrame.new(x, 2.8, z + 3.2), Color = rgb(60, 60, 66), Material = Enum.Material.DiamondPlate,
		CanCollide = false })
	for _, s in ipairs({ -0.6, 0.6 }) do
		part(m, { Name = "FaroTractor", Size = Vector3.new(0.5, 0.5, 0.2), CFrame = CFrame.new(x + s, 3.4, z + 3.2), Color = rgb(255, 245, 200),
			Material = Enum.Material.Neon, CanCollide = false })
	end
	cyl(m, "TuboEscape", 2.2, 0.35, CFrame.new(x + 0.7, 4.6, z + 2.2), rgb(80, 80, 88), Enum.Material.Metal, { CanCollide = false })
	-- cabina
	for _, s in ipairs({ -1, 1 }) do
		for _, dz in ipairs({ -2.6, -0.4 }) do
			part(m, { Name = "BarraCabina", Size = Vector3.new(0.25, 3.2, 0.25), CFrame = CFrame.new(x + s * 1.2, 3.9, z + dz), Color = DARK, Material = Enum.Material.Metal,
				CanCollide = false })
		end
	end
	part(m, { Name = "TechoCabina", Size = Vector3.new(3, 0.3, 3), CFrame = CFrame.new(x, 5.6, z - 1.5), Color = YEL })
	part(m, { Name = "AsientoTractor", Size = Vector3.new(1.4, 0.4, 1.2), CFrame = CFrame.new(x, 2.5, z - 2), Color = DARK, CanCollide = false })
	part(m, { Name = "Volante", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1, 1), CFrame = CFrame.new(x, 3.3, z - 0.7) * CFrame.Angles(0, math.rad(90), math.rad(60)),
		Color = DARK, CanCollide = false })
	rueda(x - 1.85, 1.6, z - 1.8, 3.2, 1)
	rueda(x + 1.85, 1.6, z - 1.8, 3.2, 1)
	rueda(x - 1.5, 0.9, z + 2.4, 1.8, 0.7)
	rueda(x + 1.5, 0.9, z + 2.4, 1.8, 0.7)
	-- balas de paja al lado
	for i, o in ipairs({ { 3.6, -1.5 }, { 3.6, 1.2 }, { 3.6, -0.1, 1.2 } }) do
		part(m, { Name = "Paja", Size = Vector3.new(1.8, 1.2, 2.4), CFrame = CFrame.new(x + o[1], 0.6 + (o[3] or 0), z + o[2]),
			Color = rgb(225, 190, 90), Material = Enum.Material.Fabric })
	end
end

-- =====================================================================
-- Apartado 14: establo, cobertizo, estanque con puente y patos, árbol y camino de tierra.
-- Establo y cobertizo miden lo mismo (5,4 x 6) para poder intercambiar su sitio según la parcela.
-- =====================================================================
local MADERA_G = rgb(150, 100, 60)
local function caseta(m, x, z, tipo, tejadoCol)
	local W, D, H = 5.4, 6, 5
	part(m, { Name = "Pared" .. tipo, Size = Vector3.new(W, H, 0.4), CFrame = CFrame.new(x, H / 2, z + D / 2 - 0.2), Color = MADERA_G,
		Material = Enum.Material.WoodPlanks })
	for _, s in ipairs({ -1, 1 }) do
		part(m, { Name = "Pared" .. tipo, Size = Vector3.new(0.4, H, D), CFrame = CFrame.new(x + s * (W / 2 - 0.2), H / 2, z), Color = MADERA_G,
			Material = Enum.Material.WoodPlanks })
	end
	-- tejado de tablas a un agua (más alto detrás)
	part(m, { Name = "Tejado" .. tipo, Size = Vector3.new(W + 0.8, 0.35, D + 1.2), CFrame = CFrame.new(x, H + 0.5, z) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = tejadoCol, Material = Enum.Material.WoodPlanks })
	local fz = z - D / 2 + 0.2 -- frente (mira a la zona de paseo)
	if tipo == "Establo" then
		-- media puerta roja con cruz blanca y un caballo asomado
		local puerta = part(m, { Name = "MediaPuertaEstablo", Size = Vector3.new(W - 0.8, 2.2, 0.3), CFrame = CFrame.new(x, 1.1, fz), Color = rgb(185, 50, 45),
			Material = Enum.Material.WoodPlanks })
		for _, a in ipairs({ 1, -1 }) do
			part(m, { Name = "CruzPuerta", Size = Vector3.new(0.3, 4.9, 0.1), CFrame = puerta.CFrame * CFrame.new(0, 0, -0.2) * CFrame.Angles(0, 0, a * math.atan2(4.6, 2.2)),
				Color = rgb(245, 240, 230), CanCollide = false })
		end
		part(m, { Name = "HenoEstablo", Size = Vector3.new(2.4, 1.2, 1.4), CFrame = CFrame.new(x - 1, 0.6, z + 1.8), Color = rgb(230, 195, 90),
			Material = Enum.Material.Grass })
		local PELO, CRIN = rgb(140, 90, 55), rgb(60, 40, 30)
		part(m, { Name = "CuerpoCaballo", Size = Vector3.new(1.6, 1.7, 3.2), CFrame = CFrame.new(x + 0.6, 2.2, z + 0.4), Color = PELO, CanCollide = false })
		part(m, { Name = "CuelloCaballo", Size = Vector3.new(0.8, 1.8, 0.9), CFrame = CFrame.new(x + 0.6, 3.2, fz + 1.1) * CFrame.Angles(math.rad(-25), 0, 0), Color = PELO,
			CanCollide = false })
		part(m, { Name = "CabezaCaballo", Size = Vector3.new(0.8, 0.85, 1.6), CFrame = CFrame.new(x + 0.6, 3.9, fz - 0.1), Color = PELO, CanCollide = false })
		part(m, { Name = "HocicoCaballo", Size = Vector3.new(0.75, 0.6, 0.5), CFrame = CFrame.new(x + 0.6, 3.7, fz - 0.95), Color = rgb(225, 200, 175), CanCollide = false })
		part(m, { Name = "CrinCaballo", Size = Vector3.new(0.3, 1.6, 0.9), CFrame = CFrame.new(x + 0.6, 3.6, fz + 1.4) * CFrame.Angles(math.rad(-25), 0, 0), Color = CRIN,
			CanCollide = false })
		for _, s in ipairs({ -1, 1 }) do
			part(m, { Name = "OrejaCaballo", Size = Vector3.new(0.2, 0.45, 0.2), CFrame = CFrame.new(x + 0.6 + s * 0.25, 4.5, fz + 0.4), Color = PELO, CanCollide = false })
			part(m, { Name = "OjoCaballo", Shape = Enum.PartType.Ball, Size = Vector3.new(0.22, 0.22, 0.22), CFrame = CFrame.new(x + 0.6 + s * 0.42, 4.05, fz - 0.3),
				Color = rgb(20, 20, 25), CanCollide = false })
		end
	else
		-- cobertizo cerrado: frente con puerta verde, ventana y una pala apoyada fuera
		for _, s in ipairs({ -1, 1 }) do
			part(m, { Name = "FrenteCobertizo", Size = Vector3.new(1.5, H, 0.4), CFrame = CFrame.new(x + s * (W / 2 - 0.75), H / 2, fz), Color = MADERA_G,
				Material = Enum.Material.WoodPlanks })
		end
		part(m, { Name = "DintelCobertizo", Size = Vector3.new(W - 3, H - 3.6, 0.4), CFrame = CFrame.new(x, 3.6 + (H - 3.6) / 2, fz), Color = MADERA_G,
			Material = Enum.Material.WoodPlanks })
		part(m, { Name = "PuertaCobertizo", Size = Vector3.new(W - 3, 3.6, 0.3), CFrame = CFrame.new(x, 1.8, fz - 0.05), Color = rgb(70, 150, 80),
			Material = Enum.Material.WoodPlanks })
		part(m, { Name = "PomoCobertizo", Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), CFrame = CFrame.new(x + 0.8, 1.8, fz - 0.25),
			Color = rgb(255, 200, 60), Material = Enum.Material.Metal, CanCollide = false })
		part(m, { Name = "VentanaCobertizo", Size = Vector3.new(0.3, 1.2, 1.6), CFrame = CFrame.new(x + W / 2 + 0.02, 3, z), Color = rgb(150, 210, 255),
			Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false })
		part(m, { Name = "MangoPala", Size = Vector3.new(0.15, 3.2, 0.15), CFrame = CFrame.new(x - W / 2 - 0.35, 1.6, fz + 1.2) * CFrame.Angles(0, 0, math.rad(-12)),
			Color = rgb(120, 80, 50), Material = Enum.Material.Wood, CanCollide = false })
		part(m, { Name = "HojaPala", Size = Vector3.new(0.1, 0.9, 0.7), CFrame = CFrame.new(x - W / 2 - 0.05, 0.4, fz + 1.2) * CFrame.Angles(0, 0, math.rad(-12)),
			Color = rgb(150, 150, 160), Material = Enum.Material.Metal, CanCollide = false })
	end
end

local function estanqueGranja(m, x, z)
	cyl(m, "OrillaEstanque", 0.4, 11, CFrame.new(x, 0.2, z), rgb(150, 150, 155), Enum.Material.Slate, { CanCollide = false })
	cyl(m, "AguaEstanque", 0.2, 9.6, CFrame.new(x, 0.42, z), rgb(70, 160, 230), Enum.Material.Glass, { Transparency = 0.2, CanCollide = false })
	-- puente pequeño de tablas en arco, de un lado a otro del estanque
	for k = -3, 3 do
		local px = x + k * 0.9
		local y = 0.75 + (1 - (k / 3) ^ 2) * 1.1
		local ang = math.atan(-2.2 * k / 8.1) -- inclinación de la tabla = pendiente del arco en ese punto
		part(m, { Name = "TablaPuente", Size = Vector3.new(0.95, 0.25, 2.6), CFrame = CFrame.new(px, y, z) * CFrame.Angles(0, 0, ang), Color = MADERA_G,
			Material = Enum.Material.WoodPlanks, CanCollide = false })
		if k % 2 ~= 0 then
			for _, s in ipairs({ -1, 1 }) do
				part(m, { Name = "PostePuente", Size = Vector3.new(0.2, 1.1, 0.2), CFrame = CFrame.new(px, y + 0.6, z + s * 1.2), Color = rgb(110, 75, 45),
					Material = Enum.Material.Wood, CanCollide = false })
			end
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		part(m, { Name = "BarandaPuente", Size = Vector3.new(5.6, 0.15, 0.15), CFrame = CFrame.new(x, 2.55, z + s * 1.2), Color = rgb(110, 75, 45), Material = Enum.Material.Wood,
			CanCollide = false })
	end
	-- nenúfares y dos patos
	for i, a in ipairs({ 0.6, 2.4, 4.1 }) do
		cyl(m, "Nenufar", 0.08, 1.2 + i * 0.15, CFrame.new(x + math.cos(a) * 3.4, 0.56, z + math.sin(a) * 3.2), rgb(80, 170, 80), Enum.Material.SmoothPlastic,
			{ CanCollide = false })
	end
	for _, d in ipairs({ { x - 2.6, z + 2.6, 30, rgb(250, 250, 245) }, { x + 2.5, z - 2.7, 210, rgb(255, 220, 70) } }) do
		local cf = CFrame.new(d[1], 0.85, d[2]) * CFrame.Angles(0, math.rad(d[3]), 0)
		part(m, { Name = "CuerpoPato", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 0.8, 1.5), CFrame = cf, Color = d[4], CanCollide = false })
		part(m, { Name = "CabezaPato", Shape = Enum.PartType.Ball, Size = Vector3.new(0.65, 0.65, 0.65), CFrame = cf * CFrame.new(0, 0.55, -0.55), Color = d[4],
			CanCollide = false })
		part(m, { Name = "PicoPato", Size = Vector3.new(0.35, 0.15, 0.4), CFrame = cf * CFrame.new(0, 0.5, -0.95), Color = rgb(255, 150, 40), CanCollide = false })
		for _, s in ipairs({ -1, 1 }) do
			part(m, { Name = "OjoPato", Shape = Enum.PartType.Ball, Size = Vector3.new(0.12, 0.12, 0.12), CFrame = cf * CFrame.new(s * 0.22, 0.65, -0.78),
				Color = rgb(20, 20, 25), CanCollide = false })
		end
	end
	-- árbol junto a la orilla
	local tx, tz = x - 5.6, z + 6
	cyl(m, "TroncoArbolGranja", 6, 1.2, CFrame.new(tx, 3, tz), rgb(110, 75, 45), Enum.Material.Wood)
	part(m, { Name = "CopaArbolGranja", Shape = Enum.PartType.Ball, Size = Vector3.new(6.5, 6.5, 6.5), CFrame = CFrame.new(tx, 7.5, tz), Color = rgb(80, 170, 75),
		Material = Enum.Material.Grass, CanCollide = false })
	part(m, { Name = "CopaArbolGranja", Shape = Enum.PartType.Ball, Size = Vector3.new(4.5, 4.5, 4.5), CFrame = CFrame.new(tx + 1.3, 9.6, tz - 0.6),
		Color = rgb(100, 190, 85), Material = Enum.Material.Grass, CanCollide = false })
end

-- colores de casa y tejado por parcela: misma base, cada granja un poco distinta
local PALETAS_GRANJA = {
	{ pared = rgb(250, 235, 200), tejado = rgb(150, 95, 55) },
	{ pared = rgb(205, 225, 250), tejado = rgb(120, 75, 45) },
	{ pared = rgb(250, 212, 218), tejado = rgb(170, 110, 60) },
	{ pared = rgb(212, 240, 210), tejado = rgb(105, 70, 50) },
}

local function granjas(f, map)
	local g = map:FindFirstChild("Granjas")
	if not g then
		return
	end
	local deco = Instance.new("Folder")
	deco.Name = "GranjasDeco"
	deco.Parent = f
	for _, parcela in ipairs(g:GetChildren()) do
		local zona = parcela:IsA("Model") and parcela:FindFirstChild("ZonaMascotas")
		if zona then
			local m = Instance.new("Model")
			m.Name = "Deco_" .. parcela.Name
			m.Parent = deco
			local c = zona.Position.X
			local back = zona.Position.Z + zona.Size.Z / 2 -- fin de la zona de paseo
			local n = tonumber(string.match(parcela.Name, "%d+")) or 1
			local pal = PALETAS_GRANJA[(n - 1) % #PALETAS_GRANJA + 1]
			granero(m, c - 15, back + 6.5)
			molino(m, c, back + 9, "AspasMolino")
			casita(m, c + 11, back + 9, pal)
			local front = zona.Position.Z - zona.Size.Z / 2
			pcall(huerto, m, c + 3.5, back - 14)
			pcall(tractor, m, c - 13, front + 6)
			-- Apartado 14: establo y cobertizo en los huecos del fondo (se intercambian en parcelas pares)
			local huecoA, huecoB = c - 5.65, c + 19.3
			local pares = n % 2 == 0
			pcall(caseta, m, pares and huecoB or huecoA, back + 9, "Establo", pal.tejado)
			pcall(caseta, m, pares and huecoA or huecoB, back + 9, "Cobertizo", pal.tejado)
			-- camino de tierra a lo largo del fondo, delante de los edificios
			part(m, { Name = "CaminoTierra", Size = Vector3.new(42, 0.2, 2.4), CFrame = CFrame.new(c, 0.1, back + 1.25), Color = rgb(150, 110, 70),
				Material = Enum.Material.Ground, CanCollide = false, CastShadow = false })
			-- estanque con puente y patos (dentro de la zona: PetFarms lo tiene como obstáculo)
			pcall(estanqueGranja, m, c - 11, front + 24)
		end
	end
end

-- =====================================================================
-- 👑 MONUMENTO DE LA PLAZA (fase H): glorieta de 8 columnas con arcos sobre el punto de aparición,
-- fuente de tres niveles encima y una corona dorada en lo alto. Los huecos entre columnas (unos 7 studs)
-- dejan pasar por los cuatro caminos; nada toca el suelo del centro, donde aparece el jugador.
-- =====================================================================
local MONU_C = Vector3.new(2, 0, -50)
local MARMOL, ORO = rgb(246, 243, 235), rgb(255, 196, 50)
local AGUA = rgb(90, 190, 255)

local function monumento(f)
	local m = Instance.new("Model")
	m.Name = "MonumentoPlaza"
	m.Parent = f
	local cx, cz = MONU_C.X, MONU_C.Z
	local R, N = 12.5, 8 -- radio amplio: la cámara al aparecer no queda pegada a una columna
	local ARRANQUE, TECHO = 8.6, 13.4 -- altura donde nace el arco y donde empieza el techo
	local function polar(a, r, y)
		return Vector3.new(cx + math.cos(a) * r, y, cz + math.sin(a) * r)
	end
	-- columnas (desplazadas media división: los huecos quedan en los 4 caminos y en las diagonales)
	local cols = {}
	for i = 0, N - 1 do
		local a = (i + 0.5) * 2 * math.pi / N
		local p = polar(a, R, 0)
		table.insert(cols, a)
		part(m, { Name = "BaseColumna", Size = Vector3.new(2.6, 0.8, 2.6), CFrame = CFrame.new(p.X, 0.4, p.Z) * CFrame.Angles(0, -a, 0),
			Color = rgb(225, 220, 210), Material = Enum.Material.Marble })
		cyl(m, "Columna", ARRANQUE - 0.8, 1.6, CFrame.new(p.X, 0.8 + (ARRANQUE - 0.8) / 2, p.Z), MARMOL, Enum.Material.Marble)
		local cap = part(m, { Name = "Capitel", Size = Vector3.new(2.4, 0.7, 2.4), CFrame = CFrame.new(p.X, ARRANQUE + 0.35, p.Z) * CFrame.Angles(0, -a, 0),
			Color = ORO, Material = Enum.Material.Metal })
		-- 20.3 pide iluminación morada y azul en el monumento: las columnas alternan los dos colores (la corona
		-- sigue dorada)
		local l = light(cap, (i % 2 == 0) and rgb(170, 100, 255) or rgb(80, 150, 255), 14, 1.4)
		l.Name = "LuzNoche" -- el script Ambiente enciende estas luces al anochecer
		part(m, { Name = "AroLuzColumna", Size = Vector3.new(2.5, 0.18, 2.5), CFrame = CFrame.new(p.X, ARRANQUE - 0.05, p.Z) * CFrame.Angles(0, -a, 0),
			Color = (i % 2 == 0) and rgb(170, 100, 255) or rgb(80, 150, 255), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	end
	-- arcos de medio punto entre columnas (7 dovelas cada uno)
	for i = 1, N do
		local a1, a2 = cols[i], cols[i % N + 1]
		if a2 < a1 then
			a2 += 2 * math.pi
		end
		local p1, p2 = polar(a1, R, ARRANQUE + 0.7), polar(a2, R, ARRANQUE + 0.7)
		local mid = (p1 + p2) / 2
		local half = (p2 - p1).Magnitude / 2
		local dir = (p2 - p1).Unit
		local rise = math.min(half, TECHO - ARRANQUE - 1)
		local prev
		for k = 0, 7 do
			local t = math.pi * k / 7
			local pt = mid - dir * math.cos(t) * half + Vector3.new(0, math.sin(t) * rise, 0)
			if prev then
				local seg = pt - prev
				part(m, { Name = "Dovela", Size = Vector3.new(1.1, 0.9, seg.Magnitude + 0.35),
					CFrame = CFrame.lookAt((pt + prev) / 2, pt), Color = MARMOL, Material = Enum.Material.Marble })
			end
			prev = pt
		end
		-- clave dorada del arco
		part(m, { Name = "ClaveArco", Size = Vector3.new(1.3, 1.1, 0.8), CFrame = CFrame.lookAt(mid + Vector3.new(0, rise + 0.1, 0), mid + Vector3.new(0, rise + 0.1, 0) + dir),
			Color = ORO, Material = Enum.Material.Metal })
		-- friso fino bajo la cornisa (deja abiertos los arcos)
		local fy = Vector3.new(mid.X, TECHO - 0.15, mid.Z)
		part(m, { Name = "Friso", Size = Vector3.new(1, 0.6, half * 2 + 1.2), CFrame = CFrame.lookAt(fy, fy + dir),
			Color = rgb(235, 230, 220), Material = Enum.Material.Marble })
	end
	-- techo: primer vaso de la fuente
	cyl(m, "Cornisa", 0.6, 2 * R + 3.4, CFrame.new(cx, TECHO + 0.3, cz), ORO, Enum.Material.Metal)
	cyl(m, "Vaso1", 1.6, 2 * R + 2.6, CFrame.new(cx, TECHO + 1.4, cz), MARMOL, Enum.Material.Marble)
	cyl(m, "Agua1", 0.2, 2 * R + 1, CFrame.new(cx, TECHO + 2.15, cz), AGUA, Enum.Material.Glass, { Transparency = 0.25, CanCollide = false })
	-- segundo y tercer nivel con su pie
	local y2 = TECHO + 2.2
	cyl(m, "Pie2", 2.4, 5, CFrame.new(cx, y2 + 1.2, cz), MARMOL, Enum.Material.Marble)
	cyl(m, "Vaso2", 1.4, 14, CFrame.new(cx, y2 + 3.1, cz), MARMOL, Enum.Material.Marble)
	cyl(m, "BordeVaso2", 0.35, 14.4, CFrame.new(cx, y2 + 3.85, cz), ORO, Enum.Material.Metal)
	cyl(m, "Agua2", 0.2, 13, CFrame.new(cx, y2 + 3.75, cz), AGUA, Enum.Material.Glass, { Transparency = 0.25, CanCollide = false })
	cyl(m, "Cascada2", 1.9, 14.2, CFrame.new(cx, y2 + 1.95, cz), AGUA, Enum.Material.Glass, { Transparency = 0.62, CanCollide = false })
	local y3 = y2 + 3.8
	cyl(m, "Pie3", 2.2, 3, CFrame.new(cx, y3 + 1.1, cz), MARMOL, Enum.Material.Marble)
	cyl(m, "Vaso3", 1.2, 8, CFrame.new(cx, y3 + 2.8, cz), MARMOL, Enum.Material.Marble)
	cyl(m, "BordeVaso3", 0.3, 8.3, CFrame.new(cx, y3 + 3.45, cz), ORO, Enum.Material.Metal)
	cyl(m, "Agua3", 0.2, 7.2, CFrame.new(cx, y3 + 3.35, cz), AGUA, Enum.Material.Glass, { Transparency = 0.25, CanCollide = false })
	cyl(m, "Cascada3", 1.8, 8.1, CFrame.new(cx, y3 + 1.7, cz), AGUA, Enum.Material.Glass, { Transparency = 0.62, CanCollide = false })
	-- caño central con surtidor
	local y4 = y3 + 3.4
	local cano = cyl(m, "Cano", 1.6, 1.4, CFrame.new(cx, y4 + 0.8, cz), ORO, Enum.Material.Metal)
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(0.8, 0, 0) -- el cilindro está tumbado: su eje X es el vertical del mundo
	at.Parent = cano
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Surtidor"
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(rgb(200, 240, 255), AGUA)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.2) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(1, 1.4)
	pe.Rate = 40
	pe.Speed = NumberRange.new(9, 11)
	pe.SpreadAngle = Vector2.new(14, 14)
	pe.Acceleration = Vector3.new(0, -22, 0)
	pe.EmissionDirection = Enum.NormalId.Right -- eje X local = arriba
	pe.LightEmission = 0.4
	pe.Parent = at
	-- 👑 corona dorada encima del surtidor
	local yc = y4 + 3.2
	cyl(m, "PeanaCorona", 0.6, 3.2, CFrame.new(cx, y4 + 1.9, cz), ORO, Enum.Material.Metal)
	cyl(m, "PieCorona", 1.2, 0.8, CFrame.new(cx, y4 + 2.6, cz), ORO, Enum.Material.Metal)
	cyl(m, "AroCorona", 1.6, 4.4, CFrame.new(cx, yc, cz), ORO, Enum.Material.Metal)
	cyl(m, "InteriorCorona", 1.7, 3.6, CFrame.new(cx, yc + 0.05, cz), rgb(170, 20, 45), Enum.Material.Fabric)
	local gemas = { rgb(255, 50, 80), rgb(60, 140, 255), rgb(70, 230, 120), rgb(190, 80, 255), rgb(255, 230, 80) }
	for i = 0, 4 do
		local a = i * 2 * math.pi / 5
		local p = polar(a, 1.95, yc + 1.5)
		part(m, { Name = "PuntaCorona", Size = Vector3.new(0.7, 1.8, 0.7), CFrame = CFrame.new(p) * CFrame.Angles(0, -a, 0), Color = ORO,
			Material = Enum.Material.Metal })
		part(m, { Name = "GemaCorona", Shape = Enum.PartType.Ball, Size = Vector3.new(0.75, 0.75, 0.75), CFrame = CFrame.new(p + Vector3.new(0, 1.15, 0)),
			Color = gemas[i + 1], Material = Enum.Material.Neon, CanCollide = false })
		local gp = polar(a + math.pi / 5, 2.22, yc)
		part(m, { Name = "GemaAro", Shape = Enum.PartType.Ball, Size = Vector3.new(0.55, 0.55, 0.55), CFrame = CFrame.new(gp),
			Color = gemas[(i + 2) % 5 + 1], Material = Enum.Material.Neon, CanCollide = false })
	end
	local cima = part(m, { Name = "CimaCorona", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3), CFrame = CFrame.new(cx, yc + 2.2, cz),
		Color = rgb(255, 235, 120), Material = Enum.Material.Neon, CanCollide = false })
	light(cima, rgb(255, 215, 120), 22, 2)
	local brillo = Instance.new("ParticleEmitter")
	brillo.Name = "BrilloCorona"
	brillo.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	brillo.Color = ColorSequence.new(rgb(255, 240, 160))
	brillo.Size = NumberSequence.new(0.35)
	brillo.Lifetime = NumberRange.new(0.8, 1.4)
	brillo.Rate = 6
	brillo.Speed = NumberRange.new(1, 2)
	brillo.SpreadAngle = Vector2.new(180, 180)
	brillo.LightEmission = 1
	brillo.Parent = cima
	-- techo visto desde abajo: plafón con un rosetón dorado
	cyl(m, "Plafon", 0.2, 2 * R + 1.2, CFrame.new(cx, TECHO + 0.55 - 0.45, cz), rgb(120, 85, 210), Enum.Material.SmoothPlastic, { CanCollide = false })
	cyl(m, "Roseton", 0.25, 6, CFrame.new(cx, TECHO - 0.05, cz), ORO, Enum.Material.Metal, { CanCollide = false })
	return m
end

-- =====================================================================
-- 🧱 CONTORNO (fase H): el muro de 60 de alto que rodea el lobby era un tablero liso. Por dentro se le añaden
-- pilastras cada ~24 studs, zócalo, una moldura a media altura y cornisa, para que se lea como un muro de estadio
-- con paneles. Solo se tocan las caras interiores de los muros del lobby (Map.Pasillo.Muros, alto 60, fuera del
-- pasillo largo); no se mueve ni se borra nada.
-- =====================================================================
local CREMA, PIEDRA, LADRILLO = rgb(232, 200, 150), rgb(140, 108, 88), rgb(178, 104, 70)
local function contorno(f, map)
	local pas = map:FindFirstChild("Pasillo")
	local muros = pas and pas:FindFirstChild("Muros")
	if not muros then
		return
	end
	local m = Instance.new("Model")
	m.Name = "ContornoLobby"
	m.Parent = f
	local lobbyWalls = {}
	for _, w in ipairs(muros:GetChildren()) do
		-- muros del lobby: 60 de alto y dentro de la caja |x|,|z| <= 160 (el pasillo largo va de z -120 a -5200)
		if w:IsA("BasePart") and w.Size.Y >= 59 and w.Position.Z >= -130 and w.Position.Z <= (Config.Map.SurZ or 240) + 20 and -- (límites del mapa en Config.Map)
			 math.abs(w.Position.X) <= Config.Map.HalfX + 10 then
			local cf, size = w.CFrame, w.Size
			local inward -- normal hacia el centro del lobby (en espacio del muro: ±Z)
			local toCenter = (Vector3.new(0, cf.Position.Y, 0) - cf.Position)
			inward = (cf.LookVector:Dot(toCenter) > 0) and 1 or -1
			local face = size.Z / 2 + 0.03
			local function onFace(x, y, depth)
				-- x a lo largo del muro (eje X local), y en altura (centro del muro = 0), depth sobresale hacia dentro
				return cf * CFrame.new(x, y, -inward * (face + depth / 2))
			end
			local L, H = size.X, size.Y
			-- Apartado 20.2: el muro alto a cuadros encerraba el lobby en una caja y no dejaba ver el paisaje. Ahora
			-- es invisible (sigue chocando: es el límite del mapa) y en su sitio queda un murete de piedra con seto y
			-- pilares bajos. Desde el lobby se ven las colinas y los bosques de fuera.
			w.Transparency = 1
			w.CastShadow = false
			table.insert(lobbyWalls, w)
			local base = -H / 2
			part(m, { Name = "Murete", Size = Vector3.new(L, 4, size.Z + 2.4), CFrame = cf * CFrame.new(0, base + 2, -inward * 1.2),
				Color = PIEDRA, Material = Enum.Material.Slate })
			part(m, { Name = "AlbardillaMurete", Size = Vector3.new(L, 0.5, size.Z + 3.2), CFrame = cf * CFrame.new(0, base + 4.25, -inward * 1.2),
				Color = CREMA, Material = Enum.Material.Limestone })
			part(m, { Name = "SetoMurete", Size = Vector3.new(L, 2.6, 3.2), CFrame = cf * CFrame.new(0, base + 5.8, -inward * 1.2),
				Color = rgb(70, 140, 60), Material = Enum.Material.Grass, CanCollide = false })
			-- pilares bajos repartidos a lo largo del murete, con un farolillo de neón (sin luz real: son muchos)
			local n = math.max(1, math.floor(L / 24 + 0.5))
			local step = L / n
			for i = 0, n do
				local x = -L / 2 + i * step
				x = math.clamp(x, -L / 2 + 2, L / 2 - 2)
				local pc = cf * CFrame.new(x, base, -inward * 1.2)
				part(m, { Name = "PilarMurete", Size = Vector3.new(3.6, 7.6, size.Z + 3.6), CFrame = pc * CFrame.new(0, 3.8, 0), Color = LADRILLO,
					Material = Enum.Material.Brick })
				part(m, { Name = "RematePilar", Size = Vector3.new(4.4, 0.8, size.Z + 4.4), CFrame = pc * CFrame.new(0, 8, 0), Color = CREMA,
					Material = Enum.Material.Limestone })
				part(m, { Name = "FarolPilar", Size = Vector3.new(1.4, 1.6, 1.4), CFrame = pc * CFrame.new(0, 9.2, 0), Color = rgb(255, 214, 110),
					Material = Enum.Material.Neon, CanCollide = false })
				part(m, { Name = "TapaFarolPilar", Size = Vector3.new(2, 0.4, 2), CFrame = pc * CFrame.new(0, 10.2, 0), Color = ORO,
					Material = Enum.Material.Metal, CanCollide = false })
			end
		end
	end
	-- los cuadros y remates que el pasillo pega a esos muros se quitan (solo los del lobby, el pasillo largo no se toca)
	local quitados = 0
	for _, d in ipairs(muros:GetChildren()) do
		if d:IsA("BasePart") and d.Size.Y < 59 then
			for _, w in ipairs(lobbyWalls) do
				local lp = w.CFrame:PointToObjectSpace(d.Position)
				if math.abs(lp.X) <= w.Size.X / 2 + 0.5 and math.abs(lp.Z) <= 4 then
					d:Destroy()
					quitados += 1
					break
				end
			end
		end
	end
	m:SetAttribute("CuadrosQuitados", quitados)
	return m
end

-- Apartado 20.2: mirador elevado en el bosquecillo del noreste (libre: solo había árboles sueltos). Se sube por
-- una escalera desde el oeste y desde arriba se ven las granjas y las colinas.
local function mirador(f, map)
	local m = Instance.new("Model")
	m.Name = "Mirador"
	local cx, cz, W, D, H = 122, 133, 26, 20, 6
	despejar(map, cx, cz, W / 2 + 3, D / 2 + 2)
	local PIEDRA_M, MADERA_M = rgb(150, 140, 125), rgb(140, 95, 60)
	part(m, { Name = "BaseMirador", Size = Vector3.new(W, H, D), CFrame = CFrame.new(cx, H / 2, cz), Color = PIEDRA_M,
		Material = Enum.Material.Cobblestone })
	part(m, { Name = "SueloMirador", Size = Vector3.new(W + 0.6, 0.4, D + 0.6), CFrame = CFrame.new(cx, H + 0.2, cz), Color = MADERA_M,
		Material = Enum.Material.WoodPlanks })
	-- escalón a escalón hacia el oeste
	local x0 = cx - W / 2
	for k = 1, H do
		part(m, { Name = "EscalonMirador", Size = Vector3.new(1.6, k, 6), CFrame = CFrame.new(x0 - (H - k + 0.5) * 1.6, k / 2, cz),
			Color = PIEDRA_M, Material = Enum.Material.Cobblestone })
	end
	for _, s in ipairs({ -1, 1 }) do
		wedge(m, { Name = "ZancaMirador", Size = Vector3.new(0.8, H + 1, H * 1.6), Color = rgb(120, 112, 100), Material = Enum.Material.Slate,
			CFrame = CFrame.new(x0 - H * 0.8, (H + 1) / 2, cz + s * 3.4) * CFrame.Angles(0, math.rad(90), 0) })
	end
	-- barandilla en los cuatro lados (con hueco para la escalera)
	local y = H + 0.4
	local function tramo(a, b)
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local cfm = CFrame.lookAt(mid, b)
		for _, h in ipairs({ 1.4, 2.8 }) do
			part(m, { Name = "BarandaMirador", Size = Vector3.new(0.35, 0.35, len), CFrame = cfm + Vector3.new(0, h, 0), Color = MADERA_M,
				Material = Enum.Material.WoodPlanks })
		end
		local n = math.max(1, math.floor(len / 3.2 + 0.5))
		for i = 0, n do
			local p = a:Lerp(b, i / n)
			part(m, { Name = "PosteBaranda", Size = Vector3.new(0.5, 3.2, 0.5), CFrame = CFrame.new(p + Vector3.new(0, 1.6, 0)), Color = MADERA_M,
				Material = Enum.Material.WoodPlanks })
		end
	end
	local xa, xb, za, zb = cx - W / 2 + 0.3, cx + W / 2 - 0.3, cz - D / 2 + 0.3, cz + D / 2 - 0.3
	tramo(Vector3.new(xa, y, za), Vector3.new(xb, y, za))
	tramo(Vector3.new(xa, y, zb), Vector3.new(xb, y, zb))
	tramo(Vector3.new(xb, y, za), Vector3.new(xb, y, zb))
	tramo(Vector3.new(xa, y, za), Vector3.new(xa, y, cz - 3.2))
	tramo(Vector3.new(xa, y, cz + 3.2), Vector3.new(xa, y, zb))
	-- banco mirando al este (al paisaje) y catalejo
	part(m, { Name = "AsientoBancoMirador", Size = Vector3.new(2, 0.4, 7), CFrame = CFrame.new(cx + 6, y + 1.6, cz), Color = MADERA_M,
		Material = Enum.Material.WoodPlanks })
	part(m, { Name = "RespaldoBancoMirador", Size = Vector3.new(0.4, 1.8, 7), CFrame = CFrame.new(cx + 5, y + 2.6, cz), Color = MADERA_M,
		Material = Enum.Material.WoodPlanks })
	for _, s in ipairs({ -3, 3 }) do
		part(m, { Name = "PataBancoMirador", Size = Vector3.new(1.6, 1.4, 0.4), CFrame = CFrame.new(cx + 6, y + 0.7, cz + s), Color = rgb(60, 60, 70),
			Material = Enum.Material.Metal })
	end
	local tc = CFrame.new(cx + 10, y, cz - 6)
	for i = 0, 2 do
		local a = math.rad(i * 120)
		part(m, { Name = "PataCatalejo", Size = Vector3.new(0.25, 3, 0.25), Color = rgb(70, 50, 35), Material = Enum.Material.Wood,
			CFrame = tc * CFrame.new(math.cos(a) * 0.6, 1.4, math.sin(a) * 0.6) * CFrame.Angles(math.sin(a) * 0.35, 0, -math.cos(a) * 0.35) })
	end
	local tubo = tc * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, 0, math.rad(15))
	local catalejo = part(m, { Name = "Catalejo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 0.7, 0.7), CFrame = tubo, Color = rgb(200, 160, 60),
		Material = Enum.Material.Metal })
	-- apartado 23 (interactividad): el catalejo se puede usar. Solo mueve la cámara de quien lo usa
	-- (StarterPlayerScripts/CatalejoMirador); no da nada, así que no pasa por el servidor.
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Mirar el paisaje"
	pp.ObjectText = "Catalejo"
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 8
	pp:SetAttribute("Catalejo", true)
	pp:SetAttribute("Mirar", Vector3.new(1, 0.06, 0.35))
	pp.Parent = catalejo
	-- hojas que caen de los árboles del bosquecillo (efecto suave)
	local hojas = part(m, { Name = "EmisorHojas", Size = Vector3.new(40, 1, 40), CFrame = CFrame.new(cx - 8, 22, cz + 25), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "HojasCayendo"
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.Rate = 3
	pe.Lifetime = NumberRange.new(7, 9)
	pe.Speed = NumberRange.new(2, 3)
	pe.Acceleration = Vector3.new(0.6, -0.4, 0.3)
	pe.RotSpeed = NumberRange.new(-90, 90)
	pe.Rotation = NumberRange.new(0, 360)
	pe.Size = NumberSequence.new(0.45)
	pe.Color = ColorSequence.new(rgb(140, 190, 70), rgb(230, 170, 60))
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.LightInfluence = 1
	pe.Parent = hojas
	part(m, { Name = "LenteCatalejo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 0.95, 0.95), CFrame = tubo * CFrame.new(1.5, 0, 0),
		Color = rgb(60, 50, 40), Material = Enum.Material.Metal })
	-- farol en la esquina y cartel al pie de la escalera
	part(m, { Name = "PosteFarolMirador", Size = Vector3.new(0.5, 6, 0.5), CFrame = CFrame.new(xb - 1, y + 3, zb - 1), Color = rgb(45, 45, 55),
		Material = Enum.Material.Metal })
	light(part(m, { Name = "FarolMirador", Size = Vector3.new(1.2, 1.4, 1.2), CFrame = CFrame.new(xb - 1, y + 6.6, zb - 1),
		Color = rgb(255, 214, 110), Material = Enum.Material.Neon, CanCollide = false }), rgb(255, 210, 140), 22, 1.2)
	part(m, { Name = "PosteCartelMirador", Size = Vector3.new(0.5, 4.5, 0.5), CFrame = CFrame.new(x0 - H * 1.6 - 1.5, 2.25, cz - 5),
		Color = MADERA_M, Material = Enum.Material.Wood })
	local cartel = part(m, { Name = "CartelMirador", Size = Vector3.new(0.3, 2, 6), CFrame = CFrame.new(x0 - H * 1.6 - 1.5, 4.4, cz - 5),
		Color = rgb(235, 200, 140), Material = Enum.Material.WoodPlanks })
	textOn(cartel, Enum.NormalId.Left, "⛰ MIRADOR", rgb(255, 240, 200), 30)
	textOn(cartel, Enum.NormalId.Right, "⛰ MIRADOR", rgb(255, 240, 200), 30)
	-- jardineras en las esquinas de la base
	for _, c in ipairs({ { xb + 1.2, za - 1.2 }, { xb + 1.2, zb + 1.2 }, { xa - 1.2, za - 1.2 }, { xa - 1.2, zb + 1.2 } }) do
		part(m, { Name = "JardineraMirador", Size = Vector3.new(2.4, 1.2, 2.4), CFrame = CFrame.new(c[1], 0.6, c[2]), Color = PIEDRA_M,
			Material = Enum.Material.Slate })
		part(m, { Name = "FloresMirador", Size = Vector3.new(2, 0.8, 2), CFrame = CFrame.new(c[1], 1.5, c[2]), Color = rgb(240, 120, 170),
			Material = Enum.Material.Grass, CanCollide = false })
	end
	m.Parent = f
	return m
end

-- Apartado 20.2: arroyo de verdad, excavado en el terreno (el suelo del lobby es Terrain), que entra por el muro
-- norte, serpentea por el bosquecillo y acaba en una charca. Con un puente de madera en arco y piedras en la orilla.
local ARROYO = { Vector3.new(92, 0, Config.Map.SurZ or 240), Vector3.new(88, 0, 215), Vector3.new(94, 0, 195), Vector3.new(90, 0, 175),
	Vector3.new(92, 0, 160) }
local function arroyo(f, map)
	local terrain = workspace.Terrain
	local m = Instance.new("Model")
	m.Name = "Arroyo"
	-- el terreno va por celdas de 4 studs: con menos de 8 de ancho y de hondo el agua queda a ras y no se ve el cauce
	local ANCHO, HONDO = 8, 8
	local rnd = Random.new(2024)
	for i = 1, #ARROYO - 1 do
		local a, b = ARROYO[i], ARROYO[i + 1]
		despejar(map, (a.X + b.X) / 2, (a.Z + b.Z) / 2, ANCHO, (a - b).Magnitude / 2)
		local len = (b - a).Magnitude + ANCHO * 0.6
		local cfm = CFrame.lookAt((a + b) / 2, b)
		terrain:FillBlock(cfm * CFrame.new(0, -HONDO / 2, 0), Vector3.new(ANCHO, HONDO, len), Enum.Material.Air)
		terrain:FillBlock(cfm * CFrame.new(0, -6.5, 0), Vector3.new(ANCHO, 3, len), Enum.Material.Water)
		-- piedras en las dos orillas
		local n = math.floor(len / 5)
		for k = 1, n do
			local s = (k % 2 == 0) and 1 or -1
			local p = cfm * CFrame.new(s * (ANCHO / 2 + 1.4), 0.1, -len / 2 + k * len / (n + 1))
			local sz = rnd:NextNumber(1, 2)
			part(m, { Name = "PiedraOrilla", Size = Vector3.new(sz * 1.3, sz * 0.7, sz), CFrame = p * CFrame.Angles(0, rnd:NextNumber(0, 3), 0),
				Color = rgb(125, 125, 130), Material = Enum.Material.Slate, CastShadow = false })
		end
	end
	-- charca al final
	local fin = ARROYO[#ARROYO]
	local cc = CFrame.new(fin.X, 0, fin.Z - 3)
	despejar(map, cc.X, cc.Z, 9, 9)
	terrain:FillCylinder(cc * CFrame.new(0, -HONDO / 2, 0), HONDO, 8, Enum.Material.Air)
	terrain:FillCylinder(cc * CFrame.new(0, -6.5, 0), 3, 8, Enum.Material.Water)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		part(m, { Name = "PiedraOrilla", Size = Vector3.new(1.8, 0.9, 1.4), CFrame = cc * CFrame.new(math.cos(a) * 9.6, 0.15, math.sin(a) * 9.6)
			* CFrame.Angles(0, -a, 0), Color = rgb(125, 125, 130), Material = Enum.Material.Slate, CastShadow = false })
	end
	for k = 1, 3 do
		local a = k * 2.1
		cyl(m, "NenufarArroyo", 0.1, 1.8, cc * CFrame.new(math.cos(a) * 4, -4.95, math.sin(a) * 4), rgb(90, 170, 80), nil,
			{ CanCollide = false, CastShadow = false })
	end
	for k = 1, 6 do
		local a = k * 1.05 + 0.3
		part(m, { Name = "JuncoArroyo", Size = Vector3.new(0.25, 2.4, 0.25), CFrame = cc * CFrame.new(math.cos(a) * 9, 0.9, math.sin(a) * 9)
			* CFrame.Angles(0.12, a, 0), Color = rgb(110, 150, 70), Material = Enum.Material.Grass, CanCollide = false, CastShadow = false })
	end
	-- puente de madera en arco donde el arroyo cruza z = 203
	local pz = 203
	local t = (pz - ARROYO[2].Z) / (ARROYO[3].Z - ARROYO[2].Z)
	local px = ARROYO[2].X + (ARROYO[3].X - ARROYO[2].X) * t
	local LARGO, N = 13, 9
	for k = 0, N - 1 do
		local u = (k + 0.5) / N * 2 - 1 -- de -1 a 1
		local yk = 0.35 + 1.3 * (1 - u * u)
		local ang = math.atan(-2.6 * u / (LARGO / 2)) -- pendiente del arco en ese tablón
		part(m, { Name = "TablonPuente", Size = Vector3.new(LARGO / N + 0.15, 0.35, 4.2), Color = rgb(150, 100, 60), Material = Enum.Material.WoodPlanks,
			CFrame = CFrame.new(px + u * LARGO / 2, yk, pz) * CFrame.Angles(0, 0, ang) })
	end
	for _, s in ipairs({ -1, 1 }) do
		for k = 0, 4 do
			local u = k / 4 * 2 - 1
			local yk = 0.35 + 1.3 * (1 - u * u)
			part(m, { Name = "PostePuente", Size = Vector3.new(0.4, 2.2, 0.4), CFrame = CFrame.new(px + u * (LARGO / 2 - 0.3), yk + 1.2, pz + s * 1.9),
				Color = rgb(110, 75, 45), Material = Enum.Material.Wood })
		end
		for k = 0, 3 do
			local u0, u1 = k / 4 * 2 - 1, (k + 1) / 4 * 2 - 1
			local a = Vector3.new(px + u0 * (LARGO / 2 - 0.3), 0.35 + 1.3 * (1 - u0 * u0) + 2.2, pz + s * 1.9)
			local b = Vector3.new(px + u1 * (LARGO / 2 - 0.3), 0.35 + 1.3 * (1 - u1 * u1) + 2.2, pz + s * 1.9)
			part(m, { Name = "BarandaPuente", Size = Vector3.new(0.3, 0.3, (b - a).Magnitude + 0.3), CFrame = CFrame.lookAt((a + b) / 2, b),
				Color = rgb(110, 75, 45), Material = Enum.Material.Wood })
		end
	end
	m.Parent = f
	return m
end

local function colocar(m, pos, yaw)
	m.WorldPivot = CFrame.new()
	m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, 0))
end

function ZonasLobby.Build(map)
	local old = map:FindFirstChild("ZonasLobby")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "ZonasLobby"
	despejar(map, SALON_C.X, SALON_C.Z, 17, 14)
	despejar(map, INCU_C.X, INCU_C.Z, 19, 10)
	-- se construyen mirando a +Z y se giran media vuelta: así el frente da a la plaza y a los caminos (norte, -Z)
	for _, m in ipairs({ salon(f), incubadoras(f) }) do
		m:PivotTo(m:GetPivot() * CFrame.Angles(0, math.pi, 0))
	end
	-- Fase D: tiendas en el Mercado. La de monedas sustituye al puesto pequeño "Puesto_Tienda" (misma función,
	-- mismo sitio); la premium va en el lado oeste mirando a la fuente.
	local mercado = map:FindFirstChild("Mercado")
	local puesto = mercado and mercado:FindFirstChild("Puesto_Tienda")
	if puesto then
		puesto:Destroy()
	end
	-- (18 dic, reparto A) las dos pasan a la plaza del spawn mirando al centro: lanzables al noreste (antes en
	-- (-82, -96), giro 0) y premium al noroeste (antes en (-117, -80)). Remodelacion pone encima sus edificios.
	colocar(tiendaMonedas(f), Vector3.new(40.1, 0, -76), math.rad(-90))
	colocar(tiendaPremium(f), Vector3.new(-42, 0, -76.5), math.rad(90))
	-- Fase E: granero, molino y casita en cada parcela
	granjas(f, map)
	-- Fase H: monumento con fuente y corona en el centro de la plaza
	monumento(f)
	contorno(f, map)
	-- Apartado 20.2: desniveles (mirador elevado y arroyo excavado). Si fallan, el lobby sigue sin ellos.
	local okM, errM = pcall(mirador, f, map)
	if not okM then
		warn("[ZonasLobby] mirador: " .. tostring(errM))
	end
	local okA, errA = pcall(arroyo, f, map)
	if not okA then
		warn("[ZonasLobby] arroyo: " .. tostring(errA))
	end
	-- 20.5 pide "diferentes circuitos reconocibles" en el parque: se añade un circuito de ruedas en el hueco libre
	-- del centro (entre la escalera de agilidad y la valla del fondo). Solo decorado: no choca ni da puntos.
	pcall(function()
		local m = Instance.new("Model")
		m.Name = "CircuitoRuedas"
		for k = 0, 5 do
			for fila = 0, 1 do
				local x = 100 + k * 3.6 + fila * 1.8
				local z = 85.5 + fila * 2.8
				local col = ((k + fila) % 2 == 0) and rgb(255, 205, 40) or rgb(50, 130, 230)
				cyl(m, "Rueda", 0.7, 2.6, CFrame.new(x, 0.35, z), col, Enum.Material.Rubber, { CanCollide = false })
				cyl(m, "HuecoRueda", 0.74, 1.2, CFrame.new(x, 0.37, z), rgb(30, 30, 35), Enum.Material.Rubber, { CanCollide = false })
			end
		end
		part(m, { Name = "PosteCartelRuedas", Size = Vector3.new(0.4, 3.6, 0.4), CFrame = CFrame.new(96.5, 1.8, 87), Color = rgb(60, 60, 70),
			Material = Enum.Material.Metal })
		local cartel = part(m, { Name = "CartelRuedas", Size = Vector3.new(0.25, 1.6, 5), CFrame = CFrame.new(96.5, 3.6, 87), Color = rgb(40, 160, 80),
			Material = Enum.Material.SmoothPlastic })
		textOn(cartel, Enum.NormalId.Left, "🛞 CIRCUITO DE RUEDAS", WHITE, 30)
		textOn(cartel, Enum.NormalId.Right, "🛞 CIRCUITO DE RUEDAS", WHITE, 30)
		m.Parent = f
	end)
	-- Apartado 23 (nivel 6, acabado): la zona de agilidad no tenía ningún efecto. Líneas de viento sobre las
	-- dos cintas de correr, para que se lea que ahí se gana velocidad.
	pcall(function()
		for _, eq in ipairs(map.Equipment:GetChildren()) do
			local cinta = string.sub(eq.Name, 1, 14) == "Agilidad_Cinta" and eq:FindFirstChild("Cinta")
			if cinta and not cinta:FindFirstChild("VientoCinta") then
				local at = Instance.new("Attachment")
				at.Name = "VientoCinta"
				at.Position = Vector3.new(0, 1.6, 0)
				at.Parent = cinta
				local pe = Instance.new("ParticleEmitter")
				pe.Name = "LineasViento"
				pe.EmissionDirection = Enum.NormalId.Back
				pe.Shape = Enum.ParticleEmitterShape.Box
				pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
				pe.Rate = 5
				pe.Lifetime = NumberRange.new(0.35, 0.5)
				pe.Speed = NumberRange.new(14, 18)
				pe.SpreadAngle = Vector2.new(4, 4)
				pe.Size = NumberSequence.new(0.12)
				pe.Squash = NumberSequence.new(-2.5) -- estiradas: parecen rayas de viento
				pe.Color = ColorSequence.new(rgb(200, 240, 255))
				pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.35),
					NumberSequenceKeypoint.new(1, 1) })
				pe.LightEmission = 0.6
				pe.Parent = at
			end
		end
	end)
	f.Parent = map
	return f
end

return ZonasLobby
