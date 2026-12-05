---
tags: [juego-lanzamiento, código]
tipo: ModuleScript
ubicacion: ServerScriptService
---
# 28 MapBuilder (código)
↑ [[00 Índice]] · [[20 Arquitectura del código]] · Mapa: [[50 La granja (mapa)]]

| | |
|---|---|
| **Tipo** | `ModuleScript` |
| **Dónde va** | `ServerScriptService` |
| **Nombre exacto** | `MapBuilder` |

Construye por código todo el mapa dentro de `workspace.Map`, dividido en 4 zonas ([[50 La granja (mapa)]]): 🏠 Lobby, 🏪 Mercado, 🏋️ Zona de Entrenamiento (con 💪 gimnasio, 🛡️ cascada y ⚡ pista) y 🐾 Granjas de mascotas. `GameServer` llama a `MapBuilder.Build()` al arrancar y recibe la carpeta `Map.Equipment` y el `Model` del mapa.

Cada zona se construye en su propio **marco** (`tools(CFrame)`): para mover o girar una zona entera basta con cambiar su centro en `Config.Zones` / `Config.Map` o el giro de su marco.

| Qué | Dónde | Cómo funciona |
|---|---|---|
| Aparatos | `Map.Equipment` | `Model` con atributos `Stat`, `Label`, `Anim`, `Rep` y una pieza invisible `Spot` con un `ProximityPrompt` (tecla **E**) |
| Puestos del Mercado | `Map.Mercado` | `ProximityPrompt` con el atributo `OpenWindow` (`Tienda`, `Rebirth`, `Auto`, `Biomas`); el cliente abre esa ventana |
| Piedras de viaje | `Map.Teleports` | `Model` con el atributo `Teleport` (`Mercado`, `Entrenamiento`, `Lobby` o `Granja`); el servidor te lleva |
| Parcelas | `Map.Granjas.ParcelaN` | atributo `Plot`; piezas `Entrada`, `ZonaMascotas`, `CartelDueño`, `CartelAforo` y la carpeta `Mascotas` ([[29 PetFarms (código)]]) |

Si quieres sustituir algo por un modelo tuyo, mantén esos nombres y atributos.

```lua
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

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local MapBuilder = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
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

local function tree(parent, pos, rng, i)
	local h = rng:NextNumber(7, 11)
	W.block(parent, "Tronco" .. i, Vector3.new(1.8, h, 1.8), pos, rgb(105, 70, 40), Enum.Material.Wood)
	local leaf = rgb(60, 150, 60):Lerp(rgb(100, 180, 70), rng:NextNumber())
	part(parent, { Name = "Copa" .. i, Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(9, 12),
		CFrame = CFrame.new(pos + Vector3.new(0, h + 2.5, 0)), Color = leaf, Material = Enum.Material.Grass })
end

-- Farola con luz
local function lamp(parent, pos, color)
	color = color or rgb(255, 220, 150)
	W.block(parent, "Farola", Vector3.new(0.6, 8, 0.6), pos, rgb(60, 60, 70), Enum.Material.Metal)
	local bulb = W.block(parent, "Bombilla", Vector3.new(1.4, 1.4, 1.4), pos + Vector3.new(0, 8, 0), color, Enum.Material.Neon)
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = 18
	pl.Brightness = 1.2
	pl.Parent = bulb
end

-- Camino de tierra de a hasta b + puntos de luz del color de su destino ("sigue las luces")
local function trail(parent, name, a, b, width, lightColor)
	local d = b - a
	local len = d.Magnitude
	local mid = (a + b) / 2
	part(parent, { Name = name, Size = Vector3.new(width, 0.25, len), CFrame = CFrame.lookAt(mid + Vector3.new(0, 0.125, 0),
		b + Vector3.new(0, 0.125, 0)), Color = DIRT, Material = Enum.Material.Ground })
	if lightColor then
		local n = math.floor(len / 6)
		for i = 1, n - 1 do
			local p = a + d * (i / n)
			part(parent, { Name = "Luz" .. name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1.2, 1.2),
				CFrame = CFrame.new(p + Vector3.new(0, 0.3, 0)) * VERTICAL, Color = lightColor, Material = Enum.Material.Neon,
				CanCollide = false })
		end
	end
end

-- Persona hecha de bloques (el Maestro, los tenderos). Mira hacia -Z de su marco.
local function person(t, parent, base, robe, skin, hair, withBeard)
	t.block(parent, "Pierna", Vector3.new(0.9, 2.4, 0.9), base + Vector3.new(-0.5, 0, 0), robe, Enum.Material.Fabric)
	t.block(parent, "Pierna", Vector3.new(0.9, 2.4, 0.9), base + Vector3.new(0.5, 0, 0), robe, Enum.Material.Fabric)
	t.block(parent, "Tunica", Vector3.new(2.4, 2.8, 1.4), base + Vector3.new(0, 2.4, 0), robe, Enum.Material.Fabric)
	t.block(parent, "Cinturon", Vector3.new(2.5, 0.4, 1.5), base + Vector3.new(0, 2.6, 0), rgb(200, 170, 80))
	t.block(parent, "Cabeza", Vector3.new(1.4, 1.4, 1.4), base + Vector3.new(0, 5.2, 0), skin)
	if withBeard then
		t.block(parent, "Barba", Vector3.new(1.2, 1.3, 0.4), base + Vector3.new(0, 4.4, -0.75), rgb(240, 240, 240))
	end
	t.block(parent, "Pelo", Vector3.new(1.5, 0.35, 1.5), base + Vector3.new(0, 6.6, 0), hair)
	t.block(parent, "Brazo", Vector3.new(0.7, 2.4, 0.7), base + Vector3.new(-1.55, 2.6, 0), robe, Enum.Material.Fabric)
	t.block(parent, "Brazo", Vector3.new(0.7, 2.4, 0.7), base + Vector3.new(1.55, 2.6, 0), robe, Enum.Material.Fabric)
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
	W.cyl(model, "Anillo", 0.55, 5.6, pos, color, Enum.Material.Neon)
	local crystal = part(model, { Name = "Cristal", Size = Vector3.new(1.6, 3, 1.6), Color = color, Material = Enum.Material.Neon,
		CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, math.rad(45), math.rad(45)), CanCollide = false })
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = 12
	pl.Parent = crystal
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
	local i = 0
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
	for _, p in ipairs({
		Vector3.new(-50, 0, -114), Vector3.new(-48, 0, -9), Vector3.new(52, 0, -9), Vector3.new(50, 0, -60), -- lobby
		Vector3.new(-144, 0, -114), Vector3.new(-62, 0, -114), Vector3.new(-144, 0, -8), Vector3.new(-62, 0, -8), -- mercado
	}) do
		i += 1
		tree(f, p, rng, i)
	end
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
	W.cyl(f, "Plaza", 0.3, 42, s, DIRT, Enum.Material.Ground)

	-- Lleva el SpawnLocation del sitio al centro de la plaza
	local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		spawnLoc.CFrame = CFrame.new(s + Vector3.new(0, 0.8, 0))
	end

	-- Caminos con luces de colores hacia cada zona
	trail(f, "CaminoMercado", Vector3.new(s.X - 21, 0, -50), Vector3.new(-78, 0, -50), 10, COLOR.Mercado)
	trail(f, "CaminoEntrenamiento", Vector3.new(s.X, 0, -28), Vector3.new(82, 0, -28), 10, COLOR.Entrenamiento)
	trail(f, "CaminoGranjas", Vector3.new(s.X, 0, -29), Vector3.new(s.X, 0, 0), 10, COLOR.Granjas)
	trail(f, "CaminoParcelas", Vector3.new(-148, 0, 5), Vector3.new(58, 0, 5), 10, nil) -- delante de las parcelas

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

	-- Cartel de bienvenida, al fondo del lobby
	local wel = Vector3.new(s.X, 0, -84)
	W.block(f, "PosteBienvenida", Vector3.new(1.2, 10, 1.2), wel + Vector3.new(-13, 0, 0), DARK_WOOD, Enum.Material.Wood)
	W.block(f, "PosteBienvenida", Vector3.new(1.2, 10, 1.2), wel + Vector3.new(13, 0, 0), DARK_WOOD, Enum.Material.Wood)
	sign(f, "🌾 GRANJA DE LANZAMIENTO 🌾", CFrame.new(wel + Vector3.new(0, 9, 0)), Vector3.new(27, 4, 0.5), rgb(150, 100, 55))
	trail(f, "CaminoBienvenida", Vector3.new(s.X, 0, -71), Vector3.new(s.X, 0, -86), 6, nil)

	-- Piedras de viaje alrededor del spawn (para ir directo, además de los caminos)
	teleportStone("Mercado", "🏪 Mercado", Vector3.new(s.X - 14, 0.3, s.Z - 4), COLOR.Mercado)
	teleportStone("Entrenamiento", "🏋️ Entrenamiento", Vector3.new(s.X + 14, 0.3, s.Z - 4), COLOR.Entrenamiento)
	teleportStone("Granja", "🐾 Mi granja", Vector3.new(s.X - 14, 0.3, s.Z + 10), COLOR.Granjas)

	-- Farolas alrededor de la plaza (sin tapar los caminos)
	for a = 0, 330, 30 do
		local r = math.rad(a)
		local p = s + Vector3.new(math.cos(r) * 23.5, 0, math.sin(r) * 23.5)
		local onPath = (math.abs(p.Z + 50) < 7 and p.X < s.X) or (math.abs(p.Z + 28) < 7) or (math.abs(p.X - s.X) < 7)
		if not onPath then
			lamp(f, p)
		end
	end
	-- Bancos
	W.block(f, "Banco", Vector3.new(5, 1.4, 1.6), Vector3.new(s.X + 12, 0, s.Z + 12), WOOD, Enum.Material.WoodPlanks)
	W.block(f, "Banco", Vector3.new(1.6, 1.4, 5), Vector3.new(s.X + 17, 0, s.Z + 4), WOOD, Enum.Material.WoodPlanks)

	-- Decorado de granja: granero, silo, heno, huerto y pozo
	local barnPos = Vector3.new(-30, 0, -103)
	W.block(f, "Granero", Vector3.new(26, 14, 20), barnPos, rgb(170, 45, 40), Enum.Material.WoodPlanks)
	for _, side in ipairs({ -1, 1 }) do
		part(f, { Name = "Tejado", Size = Vector3.new(20, 1, 15.5), Color = rgb(70, 60, 60), Material = Enum.Material.Slate,
			CFrame = CFrame.new(barnPos + Vector3.new(0, 19, side * 5)) * CFrame.Angles(side * math.rad(-40), 0, 0)
				* CFrame.Angles(0, math.rad(90), 0) })
	end
	part(f, { Name = "Fachada", Size = Vector3.new(0.6, 9, 20), Color = rgb(170, 45, 40), Material = Enum.Material.WoodPlanks,
		CFrame = CFrame.new(barnPos + Vector3.new(0, 16, 0)) * CFrame.Angles(0, math.rad(90), 0) })
	W.block(f, "PuertaGranero", Vector3.new(9, 10, 0.4), barnPos + Vector3.new(0, 0, 10.1), rgb(240, 235, 220), Enum.Material.WoodPlanks)
	W.cyl(f, "Silo", 24, 10, Vector3.new(-8, 0, -108), rgb(190, 195, 200), Enum.Material.Metal)
	part(f, { Name = "CupulaSilo", Shape = Enum.PartType.Ball, Size = Vector3.new(10, 10, 10), CFrame = CFrame.new(-8, 24, -108),
		Color = rgb(150, 155, 165), Material = Enum.Material.Metal })
	for i, p in ipairs({ Vector3.new(-46, 0, -86), Vector3.new(-42, 0, -86), Vector3.new(-44, 3, -86), Vector3.new(-16, 0, -90) }) do
		W.block(f, "Heno" .. i, Vector3.new(4, 3, 3), p, HAY, Enum.Material.Grass)
	end
	local field = Vector3.new(34, 0, -100)
	W.block(f, "Huerto", Vector3.new(34, 0.3, 22), field, rgb(110, 75, 45), Enum.Material.Ground)
	for row = -8, 8, 4 do
		for col = -15, 15, 3 do
			W.block(f, "Brote", Vector3.new(1, 1.4, 1), field + Vector3.new(col, 0.3, row), rgb(90, 180, 70), Enum.Material.Grass)
		end
	end
	W.cyl(f, "Pozo", 3, 6, Vector3.new(38, 0, -68), rgb(150, 150, 150), Enum.Material.Cobblestone)
	W.cyl(f, "AguaPozo", 3.05, 4.6, Vector3.new(38, 0, -68), rgb(60, 120, 200), Enum.Material.Glass)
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
	person(tools(cf), m, Vector3.new(0, 0, 2.6), colorB, rgb(235, 200, 170), rgb(70, 50, 35), false)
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

	W.block(f, "Plaza", Vector3.new(76, 0.3, 90), c, rgb(175, 165, 150), Enum.Material.Cobblestone)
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
	water.Parent = att

	local function facingSquare(pos)
		return CFrame.lookAt(pos, Vector3.new(pos.X, 0, c.Z))
	end

	-- 🛒 Tienda de objetos lanzables (norte, derecha)
	stall(f, "Puesto_Tienda", "🛒 TIENDA", facingSquare(Vector3.new(-82, 0, -98)), rgb(255, 200, 60), rgb(230, 120, 30),
		"Tienda", "Comprar objetos", function(m, t)
			for i, th in ipairs(Config.Throwables) do
				t.part(m, { Name = "Producto", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Color = th.color,
					CFrame = CFrame.new(-4 + (i - 1) * 2, 6.1, -4.4) })
				t.part(m, { Name = "Producto", Size = Vector3.new(1.2, 1.2, 1.2), Color = th.color,
					CFrame = CFrame.new(-4.4 + (i - 1) * 2.2, 4.5, 0.3) })
			end
		end)
	-- 🔄 Altar de Rebirth (norte, izquierda)
	stall(f, "Puesto_Rebirth", "🔄 REBIRTH", facingSquare(Vector3.new(-118, 0, -98)), rgb(190, 120, 255), rgb(110, 60, 220),
		"Rebirth", "Hacer rebirth", function(m, t)
			local crystal = t.part(m, { Name = "CristalRebirth", Size = Vector3.new(1.8, 3.2, 1.8), Color = rgb(190, 120, 255),
				Material = Enum.Material.Neon, CFrame = CFrame.new(0, 7, -4.4) * CFrame.Angles(0, math.rad(45), 0) })
			local pl = Instance.new("PointLight")
			pl.Color = rgb(190, 120, 255)
			pl.Range = 14
			pl.Parent = crystal
		end)
	-- 💎 Gamepasses: auto-entrenar y auto-lanzar (sur, derecha)
	stall(f, "Puesto_Auto", "💎 GAMEPASSES", facingSquare(Vector3.new(-82, 0, -22)), rgb(80, 220, 255), rgb(40, 120, 230),
		"Auto", "Ver gamepasses", function(m, t)
			for i = -1, 1 do
				t.part(m, { Name = "Gema", Size = Vector3.new(1.2, 1.2, 1.2), Color = rgb(80, 220, 255), Material = Enum.Material.Neon,
					CFrame = CFrame.new(i * 3, 6.2, -4.4) * CFrame.Angles(math.rad(45), 0, math.rad(45)) })
			end
		end)
	-- 🌍 Mapa de biomas (sur, izquierda)
	stall(f, "Puesto_Biomas", "🌍 BIOMAS", facingSquare(Vector3.new(-118, 0, -22)), rgb(120, 220, 120), rgb(40, 150, 90),
		"Biomas", "Elegir bioma", function(m, t)
			t.cyl(m, "Soporte", 1.2, 0.5, Vector3.new(0, 5.4, -4.4), rgb(200, 170, 80))
			t.part(m, { Name = "Globo", Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Color = rgb(70, 150, 230),
				CFrame = CFrame.new(0, 8.1, -4.4) })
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
	part(f, { Name = "CopaTrofeo", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 3.4, 3.4), CFrame = CFrame.new(81, 7, 0),
		Color = rgb(255, 200, 40), Material = Enum.Material.Metal })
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
local function buildFuerza(map)
	local z = Config.Zones.Fuerza
	local f = Instance.new("Folder")
	f.Name = "ZonaFuerza"
	f.Parent = map
	local t = tools(CFrame.new(z.center))
	local sx, sz = z.size.X, z.size.Z
	t.block(f, "Suelo", Vector3.new(sx, 0.4, sz), Vector3.zero, rgb(60, 60, 70), Enum.Material.Fabric)
	t.block(f, "Borde", Vector3.new(sx + 1, 0.5, 1), Vector3.new(0, 0, sz / 2), rgb(230, 80, 60), Enum.Material.Neon)
	arch(f, "💪 GIMNASIO DE LA GRANJA", t.at(-20, 0, sz / 2), rgb(220, 70, 60), 18)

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
	-- Press de banca (tumbado boca arriba, cabeza hacia +Z)
	do
		local base = Vector3.new(2, 0, -18)
		local m = equipment("Fuerza_PressBanca", "Fuerza", "Press de banca", "idle", "barbell",
			t.cf(CFrame.new(base + Vector3.new(0, 2.4, 0)) * CFrame.Angles(math.rad(90), 0, 0)), "Hacer press de banca")
		t.block(m, "Banco", Vector3.new(2.4, 1.6, 6.5), base, rgb(40, 40, 50))
		t.block(m, "Soporte", Vector3.new(0.5, 5, 0.5), base + Vector3.new(-3, 0, 2.6), steel, Enum.Material.Metal)
		t.block(m, "Soporte", Vector3.new(0.5, 5, 0.5), base + Vector3.new(3, 0, 2.6), steel, Enum.Material.Metal)
		t.part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 0.35, 0.35),
			CFrame = CFrame.new(base + Vector3.new(0, 4.4, 1.2)), Color = steel, Material = Enum.Material.Metal })
		for _, x in ipairs({ -3.3, 3.3 }) do
			t.part(m, { Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2.4, 2.4),
				CFrame = CFrame.new(base + Vector3.new(x, 4.4, 1.2)), Color = rgb(30, 30, 35) })
		end
	end
	-- Neumático gigante de tractor (muy de granja)
	do
		local base = Vector3.new(20, 0, -6)
		local m = equipment("Fuerza_Neumatico", "Fuerza", "Neumático de tractor", "climb", "tire",
			t.lookAt(base + Vector3.new(0, 3, 7), base + Vector3.new(0, 3, 0)), "Voltear neumático")
		t.part(m, { Name = "Neumatico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 9, 9),
			CFrame = CFrame.new(base + Vector3.new(0, 1.3, 0)) * VERTICAL, Color = rgb(25, 25, 28), Material = Enum.Material.Fabric })
	end
	-- Decoración: rack de mancuernas, discos y balas de heno
	t.block(f, "Rack", Vector3.new(8, 2.5, 2), Vector3.new(-22, 0, 10), rgb(40, 40, 50))
	for i = -3, 3, 2 do
		t.part(f, { Name = "Mancuerna", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.9, 0.9),
			CFrame = CFrame.new(-22 + i, 2.9, 10), Color = rgb(30, 30, 35) })
	end
	t.cyl(f, "Disco", 0.5, 3, Vector3.new(-8, 0.4, 14), rgb(30, 30, 35))
	t.cyl(f, "Disco", 0.5, 3, Vector3.new(-8, 0.9, 14), rgb(200, 50, 50))
	for i, p in ipairs({ Vector3.new(32, 0, -28), Vector3.new(28, 0, -28), Vector3.new(30, 3, -28) }) do
		t.block(f, "Heno" .. i, Vector3.new(4, 3, 3), p, HAY, Enum.Material.Grass)
	end
end

-- ⚡ Pista de agilidad (a la derecha al entrar). Girada 180º: su entrada mira al norte (a la plaza).
local function buildAgilidad(map)
	local z = Config.Zones.Agilidad
	local f = Instance.new("Folder")
	f.Name = "ZonaAgilidad"
	f.Parent = map
	local t = tools(CFrame.new(z.center) * CFrame.Angles(0, math.pi, 0))
	local sx, sz = z.size.X, z.size.Z
	t.block(f, "Suelo", Vector3.new(sx, 0.4, sz), Vector3.zero, rgb(70, 170, 160), Enum.Material.Fabric)
	t.block(f, "Borde", Vector3.new(sx + 1, 0.5, 1), Vector3.new(0, 0, sz / 2), rgb(40, 220, 160), Enum.Material.Neon)
	arch(f, "⚡ PISTA DE AGILIDAD", t.at(20, 0, sz / 2), rgb(30, 180, 140), 18)

	-- Cintas de correr (x2), mirando al fondo
	for i, dx in ipairs({ -24, -14 }) do
		local base = Vector3.new(dx, 0, -18)
		local m = equipment("Agilidad_Cinta" .. i, "Agilidad", "Cinta de correr", "run", "step",
			t.lookAt(base + Vector3.new(0, 4.4, 0.5), base + Vector3.new(0, 4.4, -5)), "Correr en la cinta")
		t.block(m, "Base", Vector3.new(4, 1, 8), base, rgb(50, 50, 60))
		t.block(m, "Cinta", Vector3.new(3, 0.2, 7), base + Vector3.new(0, 1, 0), rgb(20, 20, 25), Enum.Material.Fabric)
		t.block(m, "Columna", Vector3.new(0.5, 4.5, 0.5), base + Vector3.new(-1.7, 1, -3.6), rgb(170, 175, 185), Enum.Material.Metal)
		t.block(m, "Columna", Vector3.new(0.5, 4.5, 0.5), base + Vector3.new(1.7, 1, -3.6), rgb(170, 175, 185), Enum.Material.Metal)
		t.block(m, "Consola", Vector3.new(4, 1.4, 0.8), base + Vector3.new(0, 5.2, -3.6), rgb(40, 40, 50))
		t.block(m, "Pantalla", Vector3.new(2.6, 0.8, 0.1), base + Vector3.new(0, 5.5, -3.15), rgb(40, 230, 160), Enum.Material.Neon)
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
	t.block(f, "Acantilado", Vector3.new(62, 40, 8), Vector3.new(0, 0, -21), rock, Enum.Material.Slate)
	t.block(f, "Roca", Vector3.new(14, 24, 12), Vector3.new(-34, 0, -17), darkRock, Enum.Material.Slate)
	t.block(f, "Roca", Vector3.new(12, 18, 11), Vector3.new(34, 0, -17), darkRock, Enum.Material.Slate)
	t.block(f, "RocaAlta", Vector3.new(16, 8, 7), Vector3.new(-18, 40, -21), darkRock, Enum.Material.Slate)
	t.block(f, "RocaAlta", Vector3.new(12, 6, 7), Vector3.new(18, 40, -21), darkRock, Enum.Material.Slate)
	local rng = Random.new(5)
	for i, x in ipairs({ -26, 26 }) do
		tree(f, t.p(Vector3.new(x, 40, -22)), rng, 900 + i)
	end
	workspace.Terrain:FillBlock(t.at(0, 0.2, -9), Vector3.new(44, 2.4, 16), Enum.Material.Water)
	local fall = t.part(f, { Name = "Cascada", Size = Vector3.new(16, 39, 1.2), CFrame = CFrame.new(0, 20, -16.4),
		Color = rgb(150, 210, 255), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
	t.part(f, { Name = "Espuma", Size = Vector3.new(17, 1, 2), CFrame = CFrame.new(0, 39.6, -16.8), Color = rgb(235, 245, 255),
		CanCollide = false })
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
	end
	-- Roca de meditación junto al estanque
	do
		local base = Vector3.new(17, 0, -5)
		local m = equipment("Dureza_Roca", "Dureza", "Roca de meditación", "sit", "breathe",
			t.lookAt(base + Vector3.new(0, 3.3, 0), base + Vector3.new(0, 3.3, 5)), "Meditar en la roca")
		t.cyl(m, "RocaPlana", 1.6, 5, base, rgb(120, 120, 130), Enum.Material.Slate)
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
	-- Linternas de piedra (decoración)
	for _, p in ipairs({ Vector3.new(-30, 0, 18), Vector3.new(30, 0, 18), Vector3.new(-30, 0, 2), Vector3.new(30, 0, 2) }) do
		t.block(f, "Linterna", Vector3.new(1.6, 4, 1.6), p, rgb(140, 140, 150), Enum.Material.Slate)
		local light = t.block(f, "Luz", Vector3.new(1.2, 1.2, 1.2), p + Vector3.new(0, 4, 0), rgb(255, 200, 120), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Color = rgb(255, 200, 120)
		pl.Range = 14
		pl.Parent = light
	end
end

-- =====================================================================
-- 🐾 GRANJAS DE MASCOTAS: Config.PetFarm.Plots parcelas en fila, con la puerta hacia el camino
-- =====================================================================
local PLOT_COLORS = { rgb(220, 70, 60), rgb(60, 130, 230), rgb(240, 190, 40), rgb(160, 90, 220), rgb(240, 120, 40), rgb(60, 190, 160) }

local function buildGranjas(map)
	local f = Instance.new("Folder")
	f.Name = "Granjas"
	f.Parent = map
	local area = Config.Map.Areas.Granjas
	local n = Config.PetFarm.Plots
	local x0 = area.center.X - area.size.X / 2
	local plotW = area.size.X / n
	local zTop, zBottom = 12, area.center.Z + area.size.Z / 2 - 3 -- del camino a la valla sur
	local sz = zBottom - zTop
	local cz = (zTop + zBottom) / 2
	local sx = plotW - 6

	for i = 1, n do
		local cx = x0 + plotW * (i - 0.5)
		local color = PLOT_COLORS[(i - 1) % #PLOT_COLORS + 1]
		local m = Instance.new("Model")
		m.Name = "Parcela" .. i
		m:SetAttribute("Plot", i)
		m.Parent = f
		local center = Vector3.new(cx, 0, cz)
		local north = cz - sz / 2

		W.block(m, "Suelo", Vector3.new(sx, 0.3, sz), center, rgb(110, 185, 85), Enum.Material.Grass)
		fenceRect(m, center, sx, sz, 10)
		-- Puerta con el nombre del dueño (lo pone PetFarms)
		local owner = arch(m, "🐾 Parcela libre", CFrame.new(cx, 0, north), darker(color, 0.2), 12)
		owner.Name = "CartelDueño"
		-- Número de parcela y aforo, junto al camino
		W.block(m, "PosteNumero", Vector3.new(0.8, 3.6, 0.8), Vector3.new(cx - 10, 0, north - 1.5), DARK_WOOD, Enum.Material.Wood)
		sign(m, "🐾 " .. i, CFrame.new(cx - 10, 4.6, north - 1.5), Vector3.new(3, 2, 0.3), color)
		local capPost = W.block(m, "PosteAforo", Vector3.new(0.8, 3.6, 0.8), Vector3.new(cx + 10, 0, north - 1.5), DARK_WOOD,
			Enum.Material.Wood)
		-- Abre la ventana de Mascotas (en modo Granja metes y sacas mascotas de tu parcela)
		prompt(capPost, "Gestionar mascotas", "🏡 Granja", 10):SetAttribute("OpenWindow", "Mascotas")
		local cap = sign(m, "🐾 0/" .. Config.PetFarm.BaseCapacity, CFrame.new(cx + 10, 4.6, north - 1.5), Vector3.new(5, 2, 0.3),
			rgb(40, 40, 55))
		cap.Name = "CartelAforo"

		-- Caseta del color de la parcela
		local barn = Vector3.new(cx - sx / 2 + 9, 0, cz + sz / 2 - 10)
		W.block(m, "Caseta", Vector3.new(12, 8, 10), barn, rgb(235, 225, 205), Enum.Material.WoodPlanks)
		for _, side in ipairs({ -1, 1 }) do
			part(m, { Name = "TejadoCaseta", Size = Vector3.new(13, 0.6, 7.5), Color = color,
				CFrame = CFrame.new(barn + Vector3.new(0, 10, side * 2.8)) * CFrame.Angles(side * math.rad(-35), 0, 0) })
		end
		W.block(m, "PuertaCaseta", Vector3.new(4, 5, 0.3), barn + Vector3.new(0, 0, -5.1), rgb(60, 45, 35), Enum.Material.Wood)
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
			local p = Vector3.new(cx + rng:NextNumber(-sx / 2 + 2, sx / 2 - 2), 0.3, cz + rng:NextNumber(-sz / 2 + 12, sz / 2 - 2))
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

	buildOutline(map)
	buildLobby(map)
	buildMercado(map)
	buildEntrenamientoPlaza(map)
	buildFuerza(map)
	buildAgilidad(map)
	buildDureza(map)
	buildGranjas(map)

	map.Parent = workspace
	return equipmentFolder, map
end

return MapBuilder
```
