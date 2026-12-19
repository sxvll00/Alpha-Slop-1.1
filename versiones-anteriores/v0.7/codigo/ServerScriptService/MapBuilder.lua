-- ModuleScript: ServerScriptService/MapBuilder
-- Construye por código la granja: el suelo, la distribución por zonas (MapaZonas: lobby, mercado, entrenamiento
-- y granjas de mascotas) y las 3 zonas de entrenamiento con sus aparatos, colocadas en la Zona de Entrenamiento.
-- Todo son Parts básicas para poder probar ya; cuando tengas modelos bonitos, sustitúyelos
-- manteniendo los nombres y atributos de workspace.Map.Equipment (ver la nota 47 de la bóveda).
--
-- Cada aparato es un Model dentro de workspace.Map.Equipment con:
--   Atributos: Stat ("Fuerza"/"Agilidad"/"Dureza"), Label (texto), Anim ("run"/"climb"/"sit"/"idle"),
--              Rep (efecto de cada repetición: "bob", "barbell", "tire", "step", "breathe", "splash", "stick", "wobble")
--   Una Part "Spot" invisible: dónde se coloca tu personaje (posición y orientación) y donde está el ProximityPrompt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local MapBuilder = {}
local MapaZonas = require(script.Parent:WaitForChild("MapaZonas"))
local placedTerrain -- se define más abajo

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local VERTICAL = CFrame.Angles(0, 0, math.rad(90)) -- los cilindros van en el eje X; esto los pone de pie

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

-- Caja apoyada en el suelo: pos = centro de la base
local function block(parent, name, size, pos, color, material, extra)
	local props = { Name = name, Size = size, CFrame = CFrame.new(pos + Vector3.new(0, size.Y / 2, 0)), Color = color,
		Material = material or Enum.Material.SmoothPlastic }
	for k, v in pairs(extra or {}) do
		props[k] = v
	end
	return part(parent, props)
end

local function cylinderUp(parent, name, height, diameter, basePos, color, material)
	return part(parent, { Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(basePos + Vector3.new(0, height / 2, 0)) * VERTICAL, Color = color,
		Material = material or Enum.Material.SmoothPlastic })
end

-- Materiales nuevos de Roblox (2024). Si alguno no existe en tu versión, se usa el de respaldo.
local function mat(name, fallback)
	local ok, m = pcall(function()
		return Enum.Material[name]
	end)
	return ok and m or fallback
end
local RUBBER = mat("Rubber", Enum.Material.Fabric)
local LEATHER = mat("Leather", Enum.Material.Fabric)
local SHINGLES = mat("RoofShingles", Enum.Material.Slate)
local PLASTER = mat("Plaster", Enum.Material.Concrete)

-- Cartel rediseñado: tabla de madera oscura con marco claro, franja de color arriba y texto grande con contorno.
--   cf: centro y orientación del cartel (el texto se lee por delante y por detrás)
--   El texto lleva márgenes para no tocar los bordes, y se ve también de noche (LightInfluence bajo).
local function sign(parent, text, cf, size, accent, textColor)
	local model = Instance.new("Model")
	model.Name = "Cartel"
	local w, h, d = size.X, size.Y, size.Z
	local board = part(model, { Name = "Tabla", Size = size, CFrame = cf, Color = rgb(92, 62, 38),
		Material = Enum.Material.WoodPlanks })
	local trim = rgb(150, 110, 70)
	-- marco (4 listones)
	part(model, { Name = "Marco", Size = Vector3.new(w + 0.4, 0.3, d + 0.2), CFrame = cf * CFrame.new(0, h / 2, 0), Color = trim, Material = Enum.Material.Wood })
	part(model, { Name = "Marco", Size = Vector3.new(w + 0.4, 0.3, d + 0.2), CFrame = cf * CFrame.new(0, -h / 2, 0), Color = trim, Material = Enum.Material.Wood })
	part(model, { Name = "Marco", Size = Vector3.new(0.3, h, d + 0.2), CFrame = cf * CFrame.new(-w / 2, 0, 0), Color = trim, Material = Enum.Material.Wood })
	part(model, { Name = "Marco", Size = Vector3.new(0.3, h, d + 0.2), CFrame = cf * CFrame.new(w / 2, 0, 0), Color = trim, Material = Enum.Material.Wood })
	-- franja de color (identifica la zona)
	if accent then
		part(model, { Name = "Franja", Size = Vector3.new(w - 0.2, math.min(0.45, h * 0.15), d + 0.06),
			CFrame = cf * CFrame.new(0, h / 2 - 0.45, 0), Color = accent, Material = Enum.Material.SmoothPlastic })
	end
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 50
		sg.LightInfluence = 0.35
		sg.Brightness = 1.4
		sg.Parent = board
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.05, 0)
		pad.PaddingRight = UDim.new(0.05, 0)
		pad.PaddingTop = UDim.new(accent and 0.24 or 0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = sg
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Text = text
		l.TextScaled = true
		l.TextWrapped = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = textColor or rgb(255, 245, 225)
		l.TextStrokeColor3 = rgb(30, 18, 10)
		l.TextStrokeTransparency = 0
		l.Parent = sg
	end
	model.Parent = parent
	return board
end

-- Poste de madera con zapata de piedra (para carteles y arcos)
local function post(parent, pos, height, thick)
	thick = thick or 1.4
	block(parent, "Zapata", Vector3.new(thick + 1, 1, thick + 1), pos, rgb(120, 118, 115), Enum.Material.Cobblestone)
	return block(parent, "Poste", Vector3.new(thick, height, thick), pos, rgb(105, 72, 42), Enum.Material.Wood)
end

-- Arco de entrada: 2 postes con zapata, viga arriba y el cartel COLGADO de la viga con dos cadenas.
-- pos = centro del suelo del arco; facingYaw = hacia dónde mira el cartel (se cruza el arco en esa dirección).
local function arch(parent, text, pos, facingYaw, color)
	local cf = CFrame.new(pos) * CFrame.Angles(0, facingYaw, 0)
	local m = Instance.new("Model")
	m.Name = "Arco"
	for _, x in ipairs({ -9, 9 }) do
		post(m, (cf * CFrame.new(x, 0, 0)).Position, 14, 1.5)
	end
	part(m, { Name = "Viga", Size = Vector3.new(21, 1.2, 1.6), CFrame = cf * CFrame.new(0, 14.4, 0), Color = rgb(95, 64, 38),
		Material = Enum.Material.Wood })
	for _, x in ipairs({ -10.4, 10.4 }) do -- remates de la viga
		part(m, { Name = "Remate", Size = Vector3.new(0.6, 1.6, 2), CFrame = cf * CFrame.new(x, 14.4, 0), Color = color,
			Material = Enum.Material.SmoothPlastic })
	end
	for _, x in ipairs({ -5.5, 5.5 }) do -- cadenas
		part(m, { Name = "Cadena", Size = Vector3.new(0.18, 1.2, 0.18), CFrame = cf * CFrame.new(x, 13.2, 0),
			Color = rgb(60, 60, 65), Material = Enum.Material.Metal })
	end
	sign(m, text, cf * CFrame.new(0, 11.2, 0), Vector3.new(14, 2.8, 0.5), color)
	-- farolillos en los postes (los enciende el script Ambiente de noche)
	for _, x in ipairs({ -9, 9 }) do
		local bulb = part(m, { Name = "Bombilla", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), CastShadow = false,
			CFrame = cf * CFrame.new(x, 12.3, 1.2), Color = rgb(200, 200, 190), Material = Enum.Material.Glass })
		part(m, { Name = "Soporte", Size = Vector3.new(0.2, 0.2, 0.9), CFrame = cf * CFrame.new(x, 12.9, 0.85),
			Color = rgb(40, 40, 45), Material = Enum.Material.Metal })
		local light = Instance.new("PointLight")
		light.Name = "LuzNoche"
		light.Range = 18
		light.Brightness = 1.1
		light.Color = rgb(255, 205, 140)
		light.Shadows = true
		light.Enabled = false
		light.Parent = bulb
	end
	m.Parent = parent
end

-- Crea un aparato: devuelve el Model. spotCF = dónde y cómo se coloca el jugador.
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
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = label .. "  (x" .. tostring(Config.Training.EquipmentMult) .. ")"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	model.Parent = equipmentFolder
	return model
end

-- =====================================================================
-- COLOCAR UNA ZONA: cada zona se dibuja en su sitio "de diseño" (DESIGN) y luego se gira y se lleva
-- a su sitio real (Config.Zones), girada para que su entrada mire a la plaza de entrenamiento.
-- =====================================================================
local DESIGN = {
	Fuerza   = { center = Vector3.new(-62, 0, -5), size = Vector3.new(52, 0, 46) },
	Agilidad = { center = Vector3.new(62, 0, -5),  size = Vector3.new(52, 0, 46) },
	Dureza   = { center = Vector3.new(0, 0, -80),  size = Vector3.new(66, 0, 48) },
}
-- Giro de cada zona: -90º lleva la entrada del gimnasio (+X) al sur, la de la pista (-X) al norte
-- y la de la cascada (+Z) al oeste, hacia la plaza.
local PLACE_YAW = { Fuerza = -90, Agilidad = -90, Dureza = -90 }

local zoneXF = CFrame.new()
placedTerrain = function()
	local T = workspace.Terrain
	local xf = zoneXF
	return {
		FillBlock = function(_, cf, size, material)
			T:FillBlock(xf * cf, size, material)
		end,
		FillBall = function(_, pos, radius, material)
			T:FillBall(xf * pos, radius, material)
		end,
		FillCylinder = function(_, cf, height, radius, material)
			T:FillCylinder(xf * cf, height, radius, material)
		end,
		SetMaterialColor = function(_, m, c) T:SetMaterialColor(m, c) end,
		FillWedge = function(_, cf, size, material)
			T:FillWedge(xf * cf, size, material)
		end,
	}
end

-- Mueve todas las piezas ancladas (las sueltas, como el esqueleto del Maestro, siguen a su raíz por sus uniones).
-- Primero se calculan todos los destinos y luego se aplican, por si alguna soldadura arrastra a otra pieza.
local function moveAll(root, xf)
	local list, targets = {}, {}
	local function add(d)
		if d:IsA("BasePart") and d.Anchored then
			table.insert(list, d)
			table.insert(targets, xf * d.CFrame)
		end
	end
	add(root)
	for _, d in ipairs(root:GetDescendants()) do
		add(d)
	end
	for i, d in ipairs(list) do
		d.CFrame = targets[i]
	end
end

local function buildPlaced(map, stat, builder)
	local zone, design = Config.Zones[stat], DESIGN[stat]
	local realCenter, realSize = zone.center, zone.size
	local xf = CFrame.new(realCenter) * CFrame.Angles(0, math.rad(PLACE_YAW[stat]), 0) * CFrame.new(-design.center)
	local beforeMap, beforeEq = {}, {}
	for _, c in ipairs(map:GetChildren()) do
		beforeMap[c] = true
	end
	for _, c in ipairs(equipmentFolder:GetChildren()) do
		beforeEq[c] = true
	end
	zone.center, zone.size = design.center, design.size
	zoneXF = xf
	local ok, err = pcall(builder, map)
	zone.center, zone.size = realCenter, realSize
	zoneXF = CFrame.new()
	if not ok then
		warn("[MapBuilder] error construyendo la zona " .. stat .. ": " .. tostring(err))
	end
	for _, c in ipairs(map:GetChildren()) do
		if not beforeMap[c] then
			moveAll(c, xf)
		end
	end
	for _, c in ipairs(equipmentFolder:GetChildren()) do
		if not beforeEq[c] then
			moveAll(c, xf)
		end
	end
end

-- Bordillo de piedra alrededor de una zona, con hueco en la entrada (side = "+X", "-X" o "+Z")
local function curbs(parent, c, size, entranceSide, accent)
	local hx, hz = size.X / 2, size.Z / 2
	local function seg(name, sz, pos)
		block(parent, name, sz, pos, rgb(165, 162, 155), Enum.Material.Concrete)
	end
	local gap = 10
	local sides = {
		["+X"] = { len = size.Z, along = "Z", fixed = hx },
		["-X"] = { len = size.Z, along = "Z", fixed = -hx },
		["+Z"] = { len = size.X, along = "X", fixed = hz },
		["-Z"] = { len = size.X, along = "X", fixed = -hz },
	}
	for key, sd in pairs(sides) do
		local function piece(from, to)
			local mid, len = (from + to) / 2, to - from
			if len <= 0 then
				return
			end
			if sd.along == "Z" then
				seg("Bordillo", Vector3.new(1, 0.7, len), c + Vector3.new(sd.fixed, 0, mid))
			else
				seg("Bordillo", Vector3.new(len, 0.7, 1), c + Vector3.new(mid, 0, sd.fixed))
			end
		end
		if key == entranceSide then
			-- hueco centrado en el camino de entrada (los caminos laterales van a z = 12 del mundo)
			local center = (sd.along == "Z") and (12 - c.Z) or 0
			piece(-sd.len / 2, center - gap / 2)
			piece(center + gap / 2, sd.len / 2)
		else
			piece(-sd.len / 2, sd.len / 2)
		end
	end
end

-- Foco de luz para las zonas (se enciende de noche con el script Ambiente: piezas "Bombilla" y luces "LuzNoche")
local function floodlight(parent, pos, lookAt)
	local m = Instance.new("Model")
	m.Name = "Foco"
	block(m, "Poste", Vector3.new(0.6, 14, 0.6), pos, rgb(45, 45, 50), Enum.Material.Metal)
	local head = CFrame.lookAt(pos + Vector3.new(0, 14.2, 0), lookAt)
	part(m, { Name = "Carcasa", Size = Vector3.new(2.6, 1.6, 1), CFrame = head, Color = rgb(40, 40, 45), Material = Enum.Material.Metal })
	local bulb = part(m, { Name = "Bombilla", Size = Vector3.new(2.2, 1.2, 0.2), CFrame = head * CFrame.new(0, 0, -0.55),
		Color = rgb(200, 200, 190), Material = Enum.Material.Glass, CastShadow = false })
	local light = Instance.new("SpotLight")
	light.Name = "LuzNoche"
	light.Face = Enum.NormalId.Front
	light.Angle = 75
	light.Range = 45
	light.Brightness = 2.2
	light.Color = rgb(255, 235, 200)
	light.Shadows = true
	light.Enabled = false
	light.Parent = bulb
	m.Parent = parent
end

-- Mancuerna hexagonal: barra + 2 cabezas
local function dumbbell(parent, pos, along)
	along = along or Vector3.new(1, 0, 0)
	local cf = CFrame.lookAt(pos, pos + along) * CFrame.Angles(0, math.rad(90), 0)
	part(parent, { Name = "Mancuerna", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 0.25, 0.25), CFrame = cf,
		Color = rgb(170, 170, 175), Material = Enum.Material.Metal })
	for _, s in ipairs({ -0.75, 0.75 }) do
		part(parent, { Name = "Mancuerna", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 0.75, 0.75),
			CFrame = cf * CFrame.new(s, 0, 0), Color = rgb(35, 35, 38), Material = RUBBER })
	end
end

-- Disco de pesas de pie
local function plate(parent, pos, diameter, color, yaw)
	part(parent, { Name = "Disco", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, diameter, diameter),
		CFrame = CFrame.new(pos + Vector3.new(0, diameter / 2, 0)) * CFrame.Angles(0, yaw or 0, 0), Color = color, Material = RUBBER })
end

-- =====================================================================
-- ZONA FUERZA: gimnasio de calistenia al aire libre
-- =====================================================================
local function buildFuerza(map)
	local z = Config.Zones.Fuerza
	local c = z.center
	local f = Instance.new("Folder")
	f.Name = "ZonaFuerza"
	f.Parent = map
	block(f, "Suelo", Vector3.new(z.size.X, 0.4, z.size.Z), c, rgb(52, 52, 58), RUBBER)
	-- tatami de caucho rojo bajo los aparatos principales
	block(f, "Tatami", Vector3.new(30, 0.08, 12), c + Vector3.new(-6, 0.4, -12), rgb(150, 40, 35), RUBBER)
	curbs(f, c, z.size, "+X")
	arch(f, "GIMNASIO DE LA GRANJA", Vector3.new(c.X + z.size.X / 2 + 1, 0, 12), math.rad(90), rgb(225, 70, 55))

	local black = rgb(35, 35, 40)
	local steel = rgb(185, 188, 195)

	-- Estructura de calistenia: 3 postes negros, travesaños arriba y 2 barras de dominadas
	do
		local by = c + Vector3.new(0, 0, -12)
		for _, dx in ipairs({ -21, -11, -1 }) do
			block(f, "Placa", Vector3.new(2, 0.2, 2), by + Vector3.new(dx, 0.4, 0), rgb(60, 60, 65), Enum.Material.DiamondPlate)
			block(f, "PosteCalistenia", Vector3.new(0.7, 10.6, 0.7), by + Vector3.new(dx, 0.4, 0), black, Enum.Material.Metal)
			part(f, { Name = "Remate", Size = Vector3.new(0.9, 0.3, 0.9), CFrame = CFrame.new(by + Vector3.new(dx, 11.1, 0)),
				Color = rgb(225, 70, 55), Material = Enum.Material.SmoothPlastic })
		end
		-- barra superior de refuerzo (más alta que las de agarre)
		part(f, { Name = "Travesano", Size = Vector3.new(20.7, 0.4, 0.4), CFrame = CFrame.new(by + Vector3.new(-11, 10.9, 0)),
			Color = black, Material = Enum.Material.Metal })
	end
	for i, dx in ipairs({ -16, -6 }) do
		local base = c + Vector3.new(dx, 0, -12)
		local m = equipment("Fuerza_Dominadas" .. i, "Fuerza", "Barra de dominadas", "climb", "bob",
			CFrame.new(base + Vector3.new(0, 6.6, 0)), "Hacer dominadas") -- manos justo en la barra al colgar
		m:SetAttribute("Ejercicio", "dominadas")
		part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(10, 0.32, 0.32),
			CFrame = CFrame.new(base + Vector3.new(0, 9.7, 0)), Color = steel, Material = Enum.Material.Metal })
		-- empuñaduras con cinta
		for _, s in ipairs({ -1.1, 1.1 }) do
			part(m, { Name = "Grip", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 0.36, 0.36),
				CFrame = CFrame.new(base + Vector3.new(s, 9.7, 0)), Color = rgb(30, 30, 30), Material = RUBBER })
		end
	end

	cylinderUp(f, "CuboMagnesio", 1.2, 1.4, c + Vector3.new(-11, 0.4, -9), rgb(240, 240, 245), PLASTER)
	cylinderUp(f, "Magnesio", 0.05, 1.2, c + Vector3.new(-11, 1.6, -9), rgb(255, 255, 255), Enum.Material.Sand)

	-- Press de banca: banco acolchado, soportes con ganchos y barra olímpica con discos
	do
		local base = c + Vector3.new(6, 0, -12)
		local m = equipment("Fuerza_PressBanca", "Fuerza", "Press de banca", "idle", "barbell",
			CFrame.new(base + Vector3.new(0, 2.4, 0)) * CFrame.Angles(math.rad(90), 0, 0), "Hacer press de banca")
		m:SetAttribute("Ejercicio", "press")
		-- patas y bastidor
		for _, dz in ipairs({ -2.8, 2.8 }) do
			block(m, "PataBanco", Vector3.new(1.8, 1.4, 0.4), base + Vector3.new(0, 0.4, dz), black, Enum.Material.Metal)
		end
		block(m, "Bastidor", Vector3.new(0.5, 0.3, 6.2), base + Vector3.new(0, 1.4, 0), black, Enum.Material.Metal)
		block(m, "Banco", Vector3.new(2.2, 0.5, 6.4), base + Vector3.new(0, 1.65, 0), rgb(150, 35, 30), LEATHER)
		-- soportes con ganchos (la barra descansa aquí)
		for _, x in ipairs({ -2.9, 2.9 }) do
			block(m, "Soporte", Vector3.new(0.45, 5, 0.45), base + Vector3.new(x, 0.4, 2.2), black, Enum.Material.Metal)
			block(m, "PieSoporte", Vector3.new(0.5, 0.3, 2.6), base + Vector3.new(x, 0.4, 2.2), black, Enum.Material.Metal)
			block(m, "Gancho", Vector3.new(0.5, 0.25, 0.8), base + Vector3.new(x, 4, 1.8), rgb(225, 70, 55), Enum.Material.SmoothPlastic)
		end
		-- barra + discos + cierres (todo se llama "Barra": se mueve junto en la animación)
		local barPos = base + Vector3.new(0, 4.4, 1.4)
		part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(9, 0.28, 0.28), CFrame = CFrame.new(barPos),
			Color = steel, Material = Enum.Material.Metal })
		for _, sx in ipairs({ -1, 1 }) do
			part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 2.6, 2.6),
				CFrame = CFrame.new(barPos + Vector3.new(sx * 3.4, 0, 0)), Color = rgb(200, 45, 40), Material = RUBBER })
			part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, 2, 2),
				CFrame = CFrame.new(barPos + Vector3.new(sx * 3.8, 0, 0)), Color = rgb(40, 90, 200), Material = RUBBER })
			part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 0.55, 0.55),
				CFrame = CFrame.new(barPos + Vector3.new(sx * 4.1, 0, 0)), Color = steel, Material = Enum.Material.Metal })
		end
	end

	-- Neumático gigante de tractor (con llanta interior)
	do
		local base = c + Vector3.new(14, 0, 6)
		local m = equipment("Fuerza_Neumatico", "Fuerza", "Neumático de tractor", "climb", "tire",
			CFrame.lookAt(base + Vector3.new(0, 3.4, 5.4), base + Vector3.new(0, 3.4, 0)), "Voltear neumático")
		m:SetAttribute("Ejercicio", "neumatico")
		part(m, { Name = "Neumatico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 9, 9),
			CFrame = CFrame.new(base + Vector3.new(0, 1.7, 0)) * VERTICAL, Color = rgb(28, 28, 30), Material = RUBBER })
		part(m, { Name = "Neumatico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.7, 4.6, 4.6),
			CFrame = CFrame.new(base + Vector3.new(0, 1.7, 0)) * VERTICAL, Color = rgb(60, 60, 64), Material = Enum.Material.Metal })
		part(m, { Name = "Neumatico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.8, 2.4, 2.4),
			CFrame = CFrame.new(base + Vector3.new(0, 1.7, 0)) * VERTICAL, Color = rgb(225, 190, 40), Material = Enum.Material.Metal })
		-- tacos de la banda de rodadura (se mueven con el neumático: misma pieza "Neumatico")
		for i = 0, 23 do
			local a = i / 24 * math.pi * 2
			part(m, { Name = "Neumatico", Size = Vector3.new(0.9, 2.2, 0.5), Color = rgb(22, 22, 24), Material = RUBBER,
				CFrame = CFrame.new(base + Vector3.new(math.cos(a) * 4.5, 1.7, math.sin(a) * 4.5)) * CFrame.Angles(0, -a, 0)
					* CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 20 or -20)) })
		end
		-- mazo apoyado al lado
		part(f, { Name = "Mazo", Size = Vector3.new(0.3, 4.2, 0.3), CFrame = CFrame.new(base + Vector3.new(6, 1.9, 2)) * CFrame.Angles(0, 0, math.rad(20)),
			Color = rgb(120, 85, 50), Material = Enum.Material.Wood })
		block(f, "Mazo", Vector3.new(1.2, 0.8, 0.8), base + Vector3.new(5.3, 0, 2), rgb(60, 60, 65), Enum.Material.Metal)
	end

	-- Rack de mancuernas de 2 pisos
	do
		local r = c + Vector3.new(-14, 0, 10)
		for _, dx in ipairs({ -4, 4 }) do
			block(f, "Rack", Vector3.new(0.5, 3.4, 2), r + Vector3.new(dx, 0.4, 0), black, Enum.Material.Metal)
		end
		block(f, "Rack", Vector3.new(8.5, 0.25, 1.4), r + Vector3.new(0, 1.6, -0.2), rgb(60, 62, 68), Enum.Material.DiamondPlate)
		block(f, "Rack", Vector3.new(8.5, 0.25, 1.4), r + Vector3.new(0, 3, 0.2), rgb(60, 62, 68), Enum.Material.DiamondPlate)
		for i = -3, 3, 2 do
			dumbbell(f, r + Vector3.new(i, 2.2, -0.2))
			dumbbell(f, r + Vector3.new(i, 3.6, 0.2))
		end
	end
	-- Árbol de discos y kettlebells
	do
		local t = c + Vector3.new(-4, 0, 12)
		block(f, "ArbolDiscos", Vector3.new(0.4, 3.5, 0.4), t + Vector3.new(0, 0.4, 0), black, Enum.Material.Metal)
		block(f, "BaseArbol", Vector3.new(2.4, 0.3, 2.4), t + Vector3.new(0, 0.4, 0), black, Enum.Material.Metal)
		plate(f, t + Vector3.new(0.4, 0.7, 0), 2.6, rgb(200, 45, 40), 0)
		plate(f, t + Vector3.new(-0.4, 0.7, 0), 2.2, rgb(40, 90, 200), 0)
		plate(f, t + Vector3.new(0, 0.7, 0.4), 1.6, rgb(230, 190, 40), math.rad(90))
		for i, kp in ipairs({ Vector3.new(3, 0, 0), Vector3.new(4.5, 0, 0.5), Vector3.new(6, 0, 0) }) do
			local size = 1.3 + i * 0.15
			part(f, { Name = "Kettlebell", Shape = Enum.PartType.Ball, Size = Vector3.one * size,
				CFrame = CFrame.new(t + kp + Vector3.new(0, 0.4 + size / 2, 0)), Color = black, Material = Enum.Material.Metal })
			part(f, { Name = "Asa", Size = Vector3.new(0.8, 0.2, 0.2), CFrame = CFrame.new(t + kp + Vector3.new(0, 0.5 + size, 0)),
				Color = black, Material = Enum.Material.Metal })
		end
	end
	-- Fuente de agua y banco de descanso
	do
		local w = c + Vector3.new(20, 0, -21)
		block(f, "Fuente", Vector3.new(1.6, 3, 1.6), w + Vector3.new(0, 0.4, 0), rgb(230, 230, 235), PLASTER)
		part(f, { Name = "Garrafa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 1.3, 1.3),
			CFrame = CFrame.new(w + Vector3.new(0, 4.2, 0)) * VERTICAL, Color = rgb(120, 190, 255), Material = Enum.Material.Glass, Transparency = 0.3 })
		block(f, "BancoDescanso", Vector3.new(7, 0.4, 1.6), w + Vector3.new(-6, 1.6, 0), rgb(120, 85, 50), Enum.Material.WoodPlanks)
		for _, dx in ipairs({ -9, -3 }) do
			block(f, "PataDescanso", Vector3.new(0.4, 1.6, 1.4), w + Vector3.new(dx, 0, 0), black, Enum.Material.Metal)
		end
	end
	-- Muro del fondo con mural
	do
		local wallCF = CFrame.new(c + Vector3.new(0, 5, -z.size.Z / 2 - 1))
		part(f, { Name = "Muro", Size = Vector3.new(z.size.X, 10, 1), CFrame = wallCF, Color = rgb(150, 140, 130), Material = Enum.Material.Brick })
		sign(f, "¡ENTRENA DURO, LANZA MÁS ALTO!", wallCF * CFrame.new(0, 1.5, 0.8), Vector3.new(26, 4, 0.4), rgb(225, 70, 55))
	end
	floodlight(f, c + Vector3.new(-25, 0, -22), c + Vector3.new(-5, 0, -8))
	floodlight(f, c + Vector3.new(-25, 0, 16), c + Vector3.new(-5, 0, -2)) -- lejos de la entrada (lado +X)
end

-- =====================================================================
-- ZONA AGILIDAD: pista de atletismo con cintas, yoga, escalera y vallas
-- =====================================================================
local function buildAgilidad(map)
	local z = Config.Zones.Agilidad
	local c = z.center
	local f = Instance.new("Folder")
	f.Name = "ZonaAgilidad"
	f.Parent = map
	block(f, "Suelo", Vector3.new(z.size.X, 0.4, z.size.Z), c, rgb(175, 70, 55), RUBBER) -- pista de atletismo
	for _, dz in ipairs({ -18, -6, 6, 18 }) do
		block(f, "Calle", Vector3.new(z.size.X - 4, 0.05, 0.35), c + Vector3.new(0, 0.4, dz), rgb(240, 240, 240), Enum.Material.SmoothPlastic)
	end
	-- zona de yoga: césped artificial
	block(f, "ZonaYoga", Vector3.new(18, 0.06, 12), c + Vector3.new(8, 0.4, -12), rgb(80, 150, 90), Enum.Material.Fabric)
	curbs(f, c, z.size, "-X")
	arch(f, "PISTA DE AGILIDAD", Vector3.new(c.X - z.size.X / 2 - 1, 0, 12), math.rad(90), rgb(30, 185, 140))

	-- Cintas de correr (x2), mirando hacia -Z: base, cinta, capó del motor, barandillas y consola con pantalla
	for i, dx in ipairs({ -16, -8 }) do
		local base = c + Vector3.new(dx, 0, -12)
		local m = equipment("Agilidad_Cinta" .. i, "Agilidad", "Cinta de correr", "run", "step",
			CFrame.lookAt(base + Vector3.new(0, 4.25, 0.5), base + Vector3.new(0, 4.25, -5)), "Correr en la cinta")
		m:SetAttribute("Ejercicio", "correr")
		local dark, grey = rgb(40, 42, 48), rgb(170, 175, 185)
		block(m, "Base", Vector3.new(4, 0.8, 8.4), base + Vector3.new(0, 0.4, 0.2), dark, Enum.Material.Metal)
		block(m, "Cinta", Vector3.new(3, 0.12, 7.6), base + Vector3.new(0, 1.2, 0.3), rgb(18, 18, 22), RUBBER)
		-- franjas de la cinta (el script Ejercicios las hace correr hacia atrás mientras corres)
		for k = 0, 4 do
			block(m, "Franja", Vector3.new(2.8, 0.03, 0.18), base + Vector3.new(0, 1.32, -2.9 + k * 1.5), rgb(70, 70, 78),
				Enum.Material.SmoothPlastic, { CanCollide = false, CastShadow = false })
		end
		-- rodillos en los extremos
		for _, dz in ipairs({ -3.5, 4.1 }) do
			part(m, { Name = "Rodillo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.1, 0.5, 0.5),
				CFrame = CFrame.new(base + Vector3.new(0, 1.15, dz)), Color = rgb(120, 120, 128), Material = Enum.Material.Metal })
		end
		block(m, "Capo", Vector3.new(4, 1.1, 1.6), base + Vector3.new(0, 0.4, -3.9), rgb(30, 185, 140), Enum.Material.SmoothPlastic)
		for _, sx in ipairs({ -1, 1 }) do
			block(m, "Lateral", Vector3.new(0.45, 0.25, 7.6), base + Vector3.new(sx * 1.75, 1.2, 0.3), grey, Enum.Material.Metal)
			part(m, { Name = "Columna", Size = Vector3.new(0.4, 5, 0.4), Color = grey, Material = Enum.Material.Metal,
				CFrame = CFrame.new(base + Vector3.new(sx * 1.8, 3.7, -3.5)) * CFrame.Angles(math.rad(-12), 0, 0) })
			part(m, { Name = "Barandilla", Size = Vector3.new(0.3, 0.3, 3), Color = rgb(30, 30, 32), Material = RUBBER,
				CFrame = CFrame.new(base + Vector3.new(sx * 1.85, 4.6, -2.2)) })
		end
		local console = CFrame.new(base + Vector3.new(0, 6, -4)) * CFrame.Angles(math.rad(-25), 0, 0)
		part(m, { Name = "Consola", Size = Vector3.new(4.2, 1.6, 0.6), CFrame = console, Color = dark, Material = Enum.Material.SmoothPlastic })
		local screen = part(m, { Name = "Pantalla", Size = Vector3.new(2.8, 0.9, 0.1), CFrame = console * CFrame.new(0, 0.1, 0.33),
			Color = rgb(10, 25, 20), Material = Enum.Material.Glass })
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back -- mira hacia quien corre (+Z)
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 60
		sg.LightInfluence = 0
		sg.Brightness = 2
		sg.Parent = screen
		local label = Instance.new("TextLabel")
		label.Name = "Velocidad"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.Code
		label.TextScaled = true
		label.TextColor3 = rgb(60, 255, 180)
		label.Text = "0.0 km/h"
		label.Parent = sg
	end

	-- Esterillas de yoga (x2), sentado mirando a +Z: esterilla, cojín, bloque y planta
	for i, dx in ipairs({ 4, 12 }) do
		local base = c + Vector3.new(dx, 0, -12)
		local color = i == 1 and rgb(230, 110, 170) or rgb(150, 110, 230)
		local m = equipment("Agilidad_Yoga" .. i, "Agilidad", "Esterilla de yoga", "sit", "breathe",
			CFrame.lookAt(base + Vector3.new(0, 1.75, 0), base + Vector3.new(0, 1.75, 5)), "Hacer yoga")
		m:SetAttribute("Ejercicio", "yoga")
		block(m, "Esterilla", Vector3.new(3.2, 0.18, 7), base + Vector3.new(0, 0.46, 0), color, RUBBER)
		part(m, { Name = "Rollo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.2, 0.7, 0.7),
			CFrame = CFrame.new(base + Vector3.new(0, 0.8, -3.6)), Color = color:Lerp(rgb(0, 0, 0), 0.2), Material = RUBBER })
		block(m, "Bloque", Vector3.new(1.2, 0.6, 0.8), base + Vector3.new(2.3, 0.46, 2), rgb(160, 120, 210), Enum.Material.Foil)
	end
	for _, pp in ipairs({ Vector3.new(16.5, 0, -6.5), Vector3.new(0, 0, -17) }) do
		cylinderUp(f, "Maceta", 1.4, 1.6, c + pp + Vector3.new(0, 0.4, 0), rgb(190, 110, 70), Enum.Material.Concrete)
		part(f, { Name = "Planta", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 2.6, 2.2),
			CFrame = CFrame.new(c + pp + Vector3.new(0, 2.9, 0)), Color = rgb(70, 150, 70), Material = Enum.Material.Grass })
	end

	-- Escalera de agilidad con conos al principio y al final
	do
		local base = c + Vector3.new(0, 0, 8)
		local m = equipment("Agilidad_Escalera", "Agilidad", "Escalera de agilidad", "run", "step",
			CFrame.lookAt(base + Vector3.new(-8, 3.4, 0), base + Vector3.new(8, 3.4, 0)), "Hacer escalera")
		m:SetAttribute("Ejercicio", "escalera")
		for x = -8, 8, 2 do
			block(m, "Peldaño", Vector3.new(0.3, 0.12, 3.4), base + Vector3.new(x, 0.4, 0), rgb(255, 210, 40), Enum.Material.SmoothPlastic)
		end
		block(m, "Lateral", Vector3.new(17, 0.1, 0.25), base + Vector3.new(0, 0.4, -1.7), rgb(255, 210, 40), Enum.Material.Fabric)
		block(m, "Lateral", Vector3.new(17, 0.1, 0.25), base + Vector3.new(0, 0.4, 1.7), rgb(255, 210, 40), Enum.Material.Fabric)
		for _, x in ipairs({ -10, 10 }) do
			for _, zz in ipairs({ -2.4, 2.4 }) do
				block(f, "Cono", Vector3.new(0.9, 1.5, 0.9), base + Vector3.new(x, 0.4, zz), rgb(255, 130, 30), Enum.Material.SmoothPlastic)
			end
		end
	end
	-- Vallas de atletismo (decoración)
	for i = 0, 3 do
		local h = c + Vector3.new(-6 + i * 5, 0, 16)
		for _, sx in ipairs({ -1.6, 1.6 }) do
			block(f, "PataValla", Vector3.new(0.2, 2.2, 0.2), h + Vector3.new(sx, 0.4, 0), rgb(220, 220, 225), Enum.Material.Metal)
		end
		block(f, "Valla", Vector3.new(3.6, 0.5, 0.15), h + Vector3.new(0, 2.3, 0), rgb(240, 240, 240), Enum.Material.SmoothPlastic)
		block(f, "FranjaValla", Vector3.new(1.2, 0.5, 0.17), h + Vector3.new(0, 2.3, 0), rgb(30, 30, 30), Enum.Material.SmoothPlastic)
	end
	-- Grada pequeña al fondo
	do
		local g = c + Vector3.new(0, 0, -z.size.Z / 2 + 2)
		for row = 0, 2 do
			block(f, "Grada", Vector3.new(20, 1, 1.6), g + Vector3.new(0, 0.4 + row * 1, -row * 1.6), rgb(30, 185, 140):Lerp(rgb(255, 255, 255), row * 0.15),
				Enum.Material.SmoothPlastic)
		end
	end
	floodlight(f, c + Vector3.new(25, 0, -22), c + Vector3.new(0, 0, -8))
	floodlight(f, c + Vector3.new(25, 0, 16), c + Vector3.new(5, 0, 0)) -- lejos de la entrada (lado -X)
end

-- =====================================================================
-- ZONA DUREZA: manantial con cascada, meditación, maestro del bastón, tronco de golpes
-- =====================================================================
local function buildDureza(map)
	local z = Config.Zones.Dureza
	local c = z.center
	local f = Instance.new("Folder")
	f.Name = "ZonaDureza"
	f.Parent = map
	arch(f, "MANANTIAL DEL MAESTRO", c + Vector3.new(0, 0, z.size.Z / 2), 0, rgb(130, 90, 225))
	-- Camino de piedras
	for i = 0, 5 do
		cylinderUp(f, "Piedra", 0.35, 3, c + Vector3.new((i % 2 == 0) and -1 or 1, 0, 20 - i * 3.5), rgb(150, 150, 160), Enum.Material.Slate)
	end

	-- Acantilado de roca al fondo + cascada + estanque
	local rock = rgb(110, 110, 120)
	-- Acantilado de roca natural con Terrain (antes era una caja gris lisa)
	local T = placedTerrain() -- Terrain que sigue el giro/traslado de la zona
	T:FillBlock(CFrame.new(c + Vector3.new(0, 13, -22)), Vector3.new(44, 26, 10), Enum.Material.Rock)
	T:FillBlock(CFrame.new(c + Vector3.new(-23, 8, -19)) * CFrame.Angles(0, math.rad(12), 0), Vector3.new(12, 16, 10), Enum.Material.Rock)
	T:FillBlock(CFrame.new(c + Vector3.new(23, 6, -19)) * CFrame.Angles(0, math.rad(-10), 0), Vector3.new(10, 12, 9), Enum.Material.Rock)
	for _, b in ipairs({ { -14, 24, -22, 9 }, { 10, 25, -23, 8 }, { -26, 15, -17, 7 }, { 26, 12, -16, 6 }, { -16, 2, -12, 3.5 },
		{ 15, 2, -12, 3 }, { 0, 27, -24, 7 } }) do
		T:FillBall(c + Vector3.new(b[1], b[2], b[3]), b[4], Enum.Material.Rock) -- rocas sueltas = silueta irregular
	end
	T:FillBall(c + Vector3.new(-20, 26, -23), 5, Enum.Material.Grass) -- algo de verde arriba
	T:FillBall(c + Vector3.new(18, 26, -24), 5, Enum.Material.Grass)
	T:SetMaterialColor(Enum.Material.Rock, rgb(118, 112, 108))
	T:FillBlock(CFrame.new(c + Vector3.new(0, 0.2, -9)), Vector3.new(32, 2.4, 14), Enum.Material.Water)
	local fall = part(f, { Name = "Cascada", Size = Vector3.new(8, 25, 1.2), CFrame = CFrame.new(c + Vector3.new(-4, 13, -15.4)),
		Color = rgb(150, 210, 255), Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = false })
	-- segunda capa de agua (más ancha y más transparente) y espuma abajo: la cascada ya no es un panel plano
	part(f, { Name = "Cascada2", Size = Vector3.new(10, 25, 0.6), CFrame = CFrame.new(c + Vector3.new(-4, 13, -15)),
		Color = rgb(200, 235, 255), Material = Enum.Material.Glass, Transparency = 0.6, CanCollide = false, CastShadow = false })
	part(f, { Name = "Labio", Size = Vector3.new(10.5, 1, 2), CFrame = CFrame.new(c + Vector3.new(-4, 25.6, -16)),
		Color = rgb(110, 108, 112), Material = Enum.Material.Slate })
	part(f, { Name = "Espuma", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 9, 9),
		CFrame = CFrame.new(c + Vector3.new(-4, 1.35, -14)) * VERTICAL, Color = rgb(240, 250, 255), Material = Enum.Material.SmoothPlastic,
		Transparency = 0.35, CanCollide = false, CastShadow = false })
	local mistAtt = Instance.new("Attachment")
	mistAtt.Position = Vector3.new(0, -12, 0.8)
	mistAtt.Parent = fall
	local mist = Instance.new("ParticleEmitter")
	mist.Rate = 45
	mist.Lifetime = NumberRange.new(1, 2)
	mist.Speed = NumberRange.new(3, 7)
	mist.SpreadAngle = Vector2.new(60, 60)
	mist.Color = ColorSequence.new(Color3.new(1, 1, 1))
	mist.Transparency = NumberSequence.new(0.4, 1)
	mist.Size = NumberSequence.new(1.5, 3)
	mist.Parent = mistAtt
	-- Cortina de gotas cayendo sobre la cascada
	local dropsAtt = Instance.new("Attachment")
	dropsAtt.Position = Vector3.new(0, 12, 0.8)
	dropsAtt.Parent = fall
	local drops = Instance.new("ParticleEmitter")
	drops.Rate = 110
	drops.Lifetime = NumberRange.new(1, 1.3)
	drops.Speed = NumberRange.new(18, 22)
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.SpreadAngle = Vector2.new(8, 8)
	drops.Color = ColorSequence.new(rgb(200, 235, 255))
	drops.Transparency = NumberSequence.new(0.2, 0.8)
	drops.Size = NumberSequence.new(0.5, 0.3)
	drops.Parent = dropsAtt

	-- Meditar bajo la cascada (roca plana en el estanque)
	do
		local base = c + Vector3.new(-4, 0, -12.5)
		local m = equipment("Dureza_Cascada", "Dureza", "Meditar bajo la cascada", "sit", "splash",
			CFrame.lookAt(base + Vector3.new(0, 3.3, 0), base + Vector3.new(0, 3.3, 5)), "Meditar bajo la cascada")
		m:SetAttribute("Ejercicio", "cascada")
		cylinderUp(m, "RocaPlana", 1.6, 5, base, rgb(110, 108, 112), Enum.Material.Slate)
		cylinderUp(m, "RocaPlana", 1.0, 6.2, base, rgb(90, 95, 90), Enum.Material.Rock)
	end
	-- Roca de meditación junto al estanque, con cojín zafu
	do
		local base = c + Vector3.new(12, 0, -6)
		local m = equipment("Dureza_Roca", "Dureza", "Roca de meditación", "sit", "breathe",
			CFrame.lookAt(base + Vector3.new(0, 3.3, 0), base + Vector3.new(0, 3.3, 5)), "Meditar en la roca")
		m:SetAttribute("Ejercicio", "roca")
		cylinderUp(m, "RocaPlana", 1.3, 5.4, base, rgb(110, 108, 112), Enum.Material.Slate)
		cylinderUp(m, "Cojin", 0.35, 2.6, base + Vector3.new(0, 1.3, 0), rgb(130, 90, 225), Enum.Material.Fabric)
		for _, r in ipairs({ Vector3.new(3, 0, 1.5), Vector3.new(-2.8, 0, 2), Vector3.new(2, 0, -2.6) }) do
			part(f, { Name = "Piedra", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1, 1.4), CFrame = CFrame.new(base + r + Vector3.new(0, 0.3, 0)),
				Color = rgb(125, 120, 118), Material = Enum.Material.Slate })
		end
	end

	-- DOJO: tarima de madera con tejado oriental donde entrena el Maestro
	do
		local d = c + Vector3.new(-18, 0, 6)
		block(f, "Tarima", Vector3.new(13, 0.3, 14), d, rgb(150, 110, 70), Enum.Material.WoodPlanks)
		block(f, "Tatami", Vector3.new(9, 0.06, 10), d + Vector3.new(0, 0.3, 0), rgb(200, 190, 130), Enum.Material.Fabric)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				block(f, "PilarDojo", Vector3.new(0.9, 11, 0.9), d + Vector3.new(sx * 6, 0, sz * 6.5), rgb(140, 40, 35), Enum.Material.Wood)
			end
		end
		-- tejado de dos niveles con aleros
		block(f, "Viga", Vector3.new(13.5, 0.8, 14.5), d + Vector3.new(0, 11, 0), rgb(110, 35, 30), Enum.Material.Wood)
		for i, s in ipairs({ { 17, 17.5, 11.8 }, { 12, 12.5, 13.2 }, { 6.5, 7, 14.4 } }) do
			block(f, "TejadoDojo", Vector3.new(s[1], 0.9, s[2]), d + Vector3.new(0, s[3], 0), rgb(50, 55, 60), SHINGLES)
		end
		part(f, { Name = "Remate", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), CFrame = CFrame.new(d + Vector3.new(0, 15.6, 0)),
			Color = rgb(220, 180, 60), Material = Enum.Material.Metal })
		-- farolillos de papel colgando (de noche se encienden)
		for _, sx in ipairs({ -1, 1 }) do
			local lp = d + Vector3.new(sx * 6, 9.2, -6.5)
			part(f, { Name = "Cordel", Size = Vector3.new(0.1, 1.6, 0.1), CFrame = CFrame.new(lp + Vector3.new(0, 1.2, 0)), Color = rgb(40, 40, 40) })
			local bulb = part(f, { Name = "Bombilla", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.6, 1.3), CFrame = CFrame.new(lp),
				Color = rgb(200, 200, 190), Material = Enum.Material.Glass, CastShadow = false })
			local light = Instance.new("PointLight")
			light.Name = "LuzNoche"
			light.Range = 16
			light.Brightness = 1.2
			light.Color = rgb(255, 160, 90)
			light.Shadows = true
			light.Enabled = false
			light.Parent = bulb
		end
		-- soporte de armas con bastones de bambú
		block(f, "SoporteArmas", Vector3.new(3, 0.4, 0.8), d + Vector3.new(5.2, 1, 5), rgb(110, 70, 40), Enum.Material.Wood)
		for i = -1, 1 do
			part(f, { Name = "Bambu", Size = Vector3.new(0.25, 5, 0.25), CFrame = CFrame.new(d + Vector3.new(5.2 + i * 0.8, 2.8, 5.3)) * CFrame.Angles(math.rad(-12), 0, 0),
				Color = rgb(190, 170, 90), Material = Enum.Material.Wood })
		end
	end

	-- EL MAESTRO: anciano sabio con ESQUELETO (Motor6D) para que se mueva de verdad:
	-- cintura, cuello, hombros y codos. El script Ejercicios lo anima: respira, mira y golpea con el bastón.
	do
		local base = c + Vector3.new(-18, 0, 8)
		local m = equipment("Dureza_Maestro", "Dureza", "Entrenamiento con el Maestro", "idle", "stick",
			CFrame.lookAt(base + Vector3.new(0, 3.3, -5), base + Vector3.new(0, 3.3, 0)), "Entrenar con el Maestro")
		m:SetAttribute("Ejercicio", "maestro")
		local rig = Instance.new("Model")
		rig.Name = "MaestroRig"
		local robe, robeDark = rgb(70, 80, 125), rgb(50, 58, 95)
		local skin, white = rgb(232, 196, 160), rgb(242, 242, 242)
		local function limb(name, size, cf, color, mat2)
			local p = part(rig, { Name = name, Size = size, CFrame = cf, Color = color, Material = mat2 or Enum.Material.Fabric })
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
			return p
		end
		local function weld(a, b)
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = a, b
			w.Parent = a
		end
		local function motor(name, p0, p1, c0, c1)
			local mt = Instance.new("Motor6D")
			mt.Name = name
			mt.Part0, mt.Part1 = p0, p1
			mt.C0, mt.C1 = c0, c1
			mt.Parent = p0
			return mt
		end
		-- túnica (raíz anclada)
		local pelvis = part(rig, { Name = "Tunica", Size = Vector3.new(2.5, 2.8, 1.7), CFrame = CFrame.new(base + Vector3.new(0, 1.7, 0)),
			Color = robe, Material = Enum.Material.Fabric })
		local hem = part(rig, { Name = "Bajo", Size = Vector3.new(2.9, 0.5, 2), CFrame = CFrame.new(base + Vector3.new(0, 0.55, 0)),
			Color = robeDark, Material = Enum.Material.Fabric })
		for _, sx in ipairs({ -0.55, 0.55 }) do
			part(rig, { Name = "Pie", Size = Vector3.new(0.7, 0.3, 1.1), CFrame = CFrame.new(base + Vector3.new(sx, 0.15, -0.4)),
				Color = rgb(40, 30, 25), Material = Enum.Material.Fabric })
		end
		-- torso
		local torso = limb("Torso", Vector3.new(2.3, 2, 1.3), CFrame.new(base + Vector3.new(0, 4.1, 0)), robe)
		local sash = limb("Fajin", Vector3.new(2.4, 0.45, 1.4), CFrame.new(base + Vector3.new(0, 3.35, 0)), rgb(205, 170, 70))
		weld(torso, sash)
		local collar = limb("Cuello", Vector3.new(1.2, 1.6, 0.2), CFrame.new(base + Vector3.new(0, 4.3, -0.62)) * CFrame.Angles(0, 0, math.rad(45)),
			rgb(235, 230, 215))
		weld(torso, collar)
		motor("Cintura", pelvis, torso, CFrame.new(0, 1.4, 0), CFrame.new(0, -1, 0))
		-- cabeza con barba larga, pelo y cejas blancas
		local head = limb("Cabeza", Vector3.new(1.35, 1.4, 1.3), CFrame.new(base + Vector3.new(0, 5.8, 0)), skin, Enum.Material.SmoothPlastic)
		local beard = limb("Barba", Vector3.new(1.1, 1.8, 0.45), CFrame.new(base + Vector3.new(0, 4.95, -0.7)), white, Enum.Material.Fabric)
		local hair = limb("Pelo", Vector3.new(1.45, 0.5, 1.4), CFrame.new(base + Vector3.new(0, 6.5, 0.05)), white, Enum.Material.Fabric)
		local bun = limb("Mono", Vector3.new(0.6, 0.6, 0.6), CFrame.new(base + Vector3.new(0, 6.9, 0.3)), white, Enum.Material.Fabric)
		local brows = limb("Cejas", Vector3.new(1.2, 0.18, 0.1), CFrame.new(base + Vector3.new(0, 6.05, -0.67)), white, Enum.Material.Fabric)
		for _, sx in ipairs({ -0.3, 0.3 }) do
			local eye = limb("Ojo", Vector3.new(0.18, 0.12, 0.05), CFrame.new(base + Vector3.new(sx, 5.85, -0.66)), rgb(30, 30, 30), Enum.Material.SmoothPlastic)
			weld(head, eye)
		end
		for _, p in ipairs({ beard, hair, bun, brows }) do
			weld(head, p)
		end
		motor("Cuello", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.7, 0))
		-- brazos: hombro -> brazo, codo -> antebrazo, mano soldada
		local function arm(side, shoulderName, elbowName)
			local sx = side
			local upper = limb("Brazo", Vector3.new(0.75, 1.35, 0.75), CFrame.new(base + Vector3.new(sx * 1.55, 4.35, 0)), robe)
			local lower = limb("Antebrazo", Vector3.new(0.7, 1.3, 0.7), CFrame.new(base + Vector3.new(sx * 1.55, 3.05, 0)), robeDark)
			local hand = limb("Mano", Vector3.new(0.55, 0.55, 0.55), CFrame.new(base + Vector3.new(sx * 1.55, 2.2, 0)), skin, Enum.Material.SmoothPlastic)
			weld(lower, hand)
			motor(shoulderName, torso, upper, CFrame.new(sx * 1.55, 0.85, 0), CFrame.new(0, 0.6, 0))
			motor(elbowName, upper, lower, CFrame.new(0, -0.65, 0), CFrame.new(0, 0.65, 0))
			return lower
		end
		local rLower = arm(1, "HombroD", "CodoD")
		arm(-1, "HombroI", "CodoI")
		-- bastón a lo largo del antebrazo: 1,5 studs por encima de la mano y 3 por debajo
		local staff = limb("Baston", Vector3.new(0.3, 4.5, 0.3), CFrame.new(base + Vector3.new(1.55, 2.2 - 0.75, -0.15)),
			rgb(120, 80, 40), Enum.Material.Wood)
		local tip = limb("Punta", Vector3.new(0.38, 0.4, 0.38), CFrame.new(base + Vector3.new(1.55, 2.2 - 3.05, -0.15)),
			rgb(200, 170, 70), Enum.Material.Metal)
		weld(rLower, staff)
		weld(staff, tip)
		rig.Parent = m
		-- Cartel en su propio poste, al lado
		local sp = base + Vector3.new(-4.5, 0, 1)
		post(f, sp, 5.6, 0.8)
		sign(f, "EL MAESTRO", CFrame.new(sp + Vector3.new(0, 6.6, 0)) * CFrame.Angles(0, math.rad(180), 0),
			Vector3.new(5.5, 1.8, 0.35), rgb(130, 90, 225))
	end

	-- Tronco de golpes (makiwara): poste de madera con almohadilla de paja atada con cuerda, sobre piedras
	do
		local base = c + Vector3.new(18, 0, 8)
		local m = equipment("Dureza_Tronco", "Dureza", "Tronco de golpes", "idle", "wobble",
			CFrame.lookAt(base + Vector3.new(0, 3, -3.5), base + Vector3.new(0, 3, 0)), "Golpear el tronco")
		m:SetAttribute("Ejercicio", "tronco")
		block(f, "BaseTronco", Vector3.new(3, 0.6, 3), base, rgb(120, 118, 115), Enum.Material.Cobblestone)
		block(m, "Tronco", Vector3.new(1.3, 6.8, 1.3), base + Vector3.new(0, 0.4, 0), rgb(125, 88, 52), Enum.Material.Wood)
		block(m, "Tronco", Vector3.new(1.7, 2, 0.5), base + Vector3.new(0, 3.9, -0.85), rgb(215, 185, 110), Enum.Material.Fabric)
		for _, y in ipairs({ 4.2, 5.4 }) do
			block(m, "Tronco", Vector3.new(1.8, 0.18, 0.6), base + Vector3.new(0, y, -0.85), rgb(110, 80, 50), Enum.Material.Fabric)
		end
	end
	-- Linternas de piedra (decoración)
	for _, p in ipairs({ Vector3.new(-30, 0, 14), Vector3.new(30, 0, 14) }) do
		block(f, "Linterna", Vector3.new(1.6, 4, 1.6), c + p, rgb(140, 140, 150), Enum.Material.Slate)
		local lamp = block(f, "Luz", Vector3.new(1.2, 1.2, 1.2), c + p + Vector3.new(0, 4, 0), rgb(255, 200, 120), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Color = rgb(255, 200, 120)
		pl.Range = 14
		pl.Parent = lamp
	end
end

-- =====================================================================
-- =====================================================================
-- SUELO DE TERRAIN (hierba de verdad) + FAROLAS
-- =====================================================================
-- Hierba con textura y briznas en vez de la placa lisa. Bajo plaza, caminos, zonas y huerto va tierra
-- (sin briznas), para que la hierba no atraviese los suelos finos.
local function buildTerrain()
	local T = workspace.Terrain
	T:Clear()
	-- La hierba se rellena 2 studs más abajo: el Terrain "sube" al suavizar y si no taparía los suelos finos (0,3)
	T:FillBlock(CFrame.new(0, -6, 0), Vector3.new(512, 8, 512), Enum.Material.Grass)
	local ground = Enum.Material.Ground
	local s = Config.Map.Spawn
	T:FillCylinder(CFrame.new(s.X, -4, s.Z), 4, 23, ground) -- plaza del lobby
	for _, z in pairs(Config.Zones) do
		T:FillBlock(CFrame.new(z.center.X, -4, z.center.Z), Vector3.new(z.size.X + 4, 4, z.size.Z + 4), ground)
	end
	local area = Config.Map.Areas.Granjas -- tierra bajo las parcelas (la hierba no atraviesa el suelo fino)
	T:FillBlock(CFrame.new(area.center.X, -4, area.center.Z + 6), Vector3.new(area.size.X, 4, area.size.Z - 12), ground)
	T:FillBlock(CFrame.new(-100, -4, -60), Vector3.new(78, 4, 92), ground) -- plaza del mercado
	T:FillBlock(CFrame.new(81, -4, 0), Vector3.new(34, 4, 86), ground) -- plaza de entrenamiento
	T:FillBlock(CFrame.new(34, -4, -100), Vector3.new(36, 4, 24), Enum.Material.Mud) -- huerto
	T:SetMaterialColor(Enum.Material.Grass, rgb(104, 156, 70))
	T:SetMaterialColor(Enum.Material.Ground, rgb(128, 100, 70))
	T:SetMaterialColor(Enum.Material.Mud, rgb(95, 70, 50))
	T.WaterColor = rgb(40, 115, 130)
	T.WaterTransparency = 0.45
	T.WaterReflectance = 0.6
	T.WaterWaveSize = 0.08
	T.WaterWaveSpeed = 8
	pcall(function()
		T.Decoration = true -- briznas de hierba animadas (si falla, actívalo en Terrain > Decoration)
	end)
	local base = workspace:FindFirstChild("Baseplate")
	if base then
		base:Destroy()
	end
	-- La plataforma de aparición queda invisible en el centro de la plaza del lobby (MapaZonas la coloca)
	local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		spawnLoc.Transparency = 1
		spawnLoc.CFrame = CFrame.new(s + Vector3.new(0, 0.5, 0))
		for _, d in ipairs(spawnLoc:GetChildren()) do
			if d:IsA("Decal") then
				d:Destroy()
			end
		end
	end
end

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

	buildTerrain()
	MapaZonas.Build(map) -- lobby, mercado (con el ranking), plaza de entrenamiento y granjas
	-- Las 3 zonas de entrenamiento, dentro de la Zona de Entrenamiento (derecha del mapa):
	-- 💪 gimnasio a la izquierda (norte), 🛡️ cascada al fondo en el centro, ⚡ agilidad a la derecha (sur)
	buildPlaced(map, "Fuerza", buildFuerza)
	buildPlaced(map, "Agilidad", buildAgilidad)
	buildPlaced(map, "Dureza", buildDureza)

	map.Parent = workspace
	return equipmentFolder, map
end

return MapBuilder
