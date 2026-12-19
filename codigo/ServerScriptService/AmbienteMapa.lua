-- ModuleScript: ServerScriptService/AmbienteMapa
-- Luz base, cielo, agua y TERRENO del mapa. MapBuilder lo llama al construir.
-- El ciclo de día y noche y el tiempo los lleva StarterPlayerScripts/Ambiente (cliente) y las animaciones
-- StarterPlayerScripts/AmbientFX. Aquí solo se pone el punto de partida, con los MISMOS nombres de efectos
-- que usa Ambiente (Cielo, Atmosfera, Brillo, Color, RayosSol, Nubes) para que nunca haya duplicados.
--
-- Reglas de iluminación que sigue (las mismas que usamos en Blender):
--   · Una sola clave: el sol, con azimut fijo (Latitud) para que las sombras caigan siempre igual.
--   · Relleno frío (OutdoorAmbient azulado) y clave cálida: contraste de color, no solo de brillo.
--   · Cada luz artificial tiene una fuente que se ve (farola, farolillo, hoguera, cristal) y un color de su mundo:
--     tungsteno ~2700 K para lo de granja, color de zona para la magia (piedras, rebirth).
--   · Postprocesado ligero: bloom solo para el neón, un poco de contraste y saturación, viñeta suave. Parar antes
--     de que parezca un filtro.
--   · Separación por valor: suelos y fondos apagados y desaturados; los focos (puestos, trofeo, aparatos)
--     saturados y más claros.
--
-- IMPORTANTE (no se puede por script): en Studio pon Lighting.Technology = Future y
-- Workspace.Terrain.Decoration = true (hierba animada). El .rbxlx que acompaña a esto ya viene así.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Ambiente = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function make(className, props, parent)
	local inst = parent:FindFirstChildOfClass(className) or Instance.new(className)
	-- Si ya existe uno de esa clase (lo creó Ambiente o tú a mano), se reutiliza y se le deja su nombre
	if inst.Parent == parent then
		props.Name = nil
	end
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- =====================================================================
-- LUZ, CIELO Y POSTPROCESADO
-- =====================================================================
function Ambiente.Luz()
	local A = Config.Ambiente
	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = A.Latitud
	Lighting.Brightness = 2.6
	Lighting.Ambient = rgb(70, 72, 90)            -- interiores (bajo toldos, granero)
	Lighting.OutdoorAmbient = rgb(128, 136, 160)  -- relleno frío del cielo
	Lighting.ColorShift_Top = rgb(255, 236, 205)  -- el sol tiñe de cálido lo que mira arriba
	Lighting.ColorShift_Bottom = rgb(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.22
	Lighting.ExposureCompensation = 0.1
	pcall(function()
		Lighting.Technology = Enum.Technology.Future -- solo funciona en Studio con plugin; si no, ponlo a mano
	end)

	make("Sky", {
		Name = "Cielo",
		StarCount = 3000,
		SunAngularSize = 14,
		MoonAngularSize = 9,
		CelestialBodiesShown = true,
	}, Lighting)

	make("Atmosphere", {
		Name = "Atmosfera",
		Density = 0.28,
		Offset = 0.22,
		Color = rgb(199, 214, 235),
		Decay = rgb(120, 130, 160),
		Glare = 0.35,
		Haze = 1.4,
	}, Lighting)

	make("BloomEffect", {
		Name = "Brillo",
		Intensity = 0.55,
		Size = 22,
		Threshold = 1.6, -- solo lo muy brillante (neón, sol) hace halo
	}, Lighting)

	make("ColorCorrectionEffect", {
		Name = "Color",
		Brightness = 0.02,
		Contrast = 0.07,
		Saturation = 0.08,
		TintColor = rgb(255, 250, 242),
	}, Lighting)

	make("SunRaysEffect", {
		Name = "RayosSol",
		Intensity = 0.05,
		Spread = 0.55,
	}, Lighting)

	if A.Profundidad then
		make("DepthOfFieldEffect", {
			Name = "Profundidad",
			FarIntensity = 0.12,
			FocusDistance = 70,
			InFocusRadius = 90,
			NearIntensity = 0,
		}, Lighting)
	end

	-- Nubes (van dentro de Terrain) y viento global (hierba, partículas con WindAffectsDrag)
	make("Clouds", {
		Name = "Nubes",
		Cover = 0.56,
		Density = 0.62,
		Color = rgb(255, 255, 255),
	}, workspace.Terrain)
	workspace.GlobalWind = A.Viento
end

-- =====================================================================
-- TERRENO: suelo de hierba animada, colinas en el horizonte y "pavimento" bajo plazas y caminos
-- =====================================================================
-- La hierba del terreno atraviesa las piezas finas que se le ponen encima (plazas de 0,3 studs).
-- Por eso, debajo de cada suelo construido se pinta el terreno con un material sin hierba.
-- F1 v2: el terreno lisa la superficie medio vóxel por encima del relleno (rellenar hasta 0 la dejaba en y = 2 y
-- enterraba todos los suelos finos: plazas, caminos, parcelas). Rellenando hasta -2 la superficie queda en y = 0.
local GROUND_TOP = -2

function Ambiente.Terreno(pavimentos, estanques)
	local T = workspace.Terrain
	T:Clear()

	-- Agua y colores de material (estilizado: verdes cálidos y saturados, tierra rojiza)
	T.WaterColor = rgb(40, 120, 140)
	T.WaterReflectance = 0.6
	T.WaterTransparency = 0.55
	T.WaterWaveSize = 0.08
	T.WaterWaveSpeed = 9
	T:SetMaterialColor(Enum.Material.Grass, rgb(104, 158, 70))
	T:SetMaterialColor(Enum.Material.LeafyGrass, rgb(92, 140, 62))
	T:SetMaterialColor(Enum.Material.Ground, rgb(150, 116, 80))
	T:SetMaterialColor(Enum.Material.Mud, rgb(110, 84, 60))
	T:SetMaterialColor(Enum.Material.Sand, rgb(214, 196, 148))
	T:SetMaterialColor(Enum.Material.Rock, rgb(120, 118, 125))
	T:SetMaterialColor(Enum.Material.Pavement, rgb(160, 156, 150))

	-- Suelo: dos capas de vóxel exactas (de -8 a 0) para que la superficie quede justo en y = 0
	T:FillBlock(CFrame.new(0, GROUND_TOP - 4, 0), Vector3.new(1000, 8, 1000), Enum.Material.Grass)
	T:FillBlock(CFrame.new(0, GROUND_TOP - 10, 0), Vector3.new(1000, 4, 1000), Enum.Material.Rock)

	-- Colinas suaves alrededor (silueta en el horizonte, tapan el borde del mundo)
	local rng = Random.new(2024)
	local hx, hz = Config.Map.HalfX, Config.Map.HalfZ
	for i = 1, 46 do
		local a = (i / 46) * math.pi * 2 + rng:NextNumber(-0.05, 0.05)
		local rx = hx + rng:NextNumber(95, 160)
		local rz = (math.sin(a) > 0 and (Config.Map.SurZ or hz) or hz) + rng:NextNumber(95, 160) -- fase K: el sur llega a SurZ
		local r = rng:NextNumber(42, 85)
		local c = Vector3.new(math.cos(a) * rx, -r * rng:NextNumber(0.45, 0.7), math.sin(a) * rz)
		T:FillBall(c, r, (i % 5 == 0) and Enum.Material.LeafyGrass or Enum.Material.Grass)
		if i % 4 == 0 then -- alguna roca asomando
			T:FillBall(c + Vector3.new(rng:NextNumber(-10, 10), r * 0.5, rng:NextNumber(-10, 10)), r * 0.18, Enum.Material.Rock)
		end
	end

	-- ALPHA 1.3: con el mapa más grande alguna colina asomaba por las esquinas de dentro. Se vacía el recinto y se
	-- repone el mismo suelo llano (superficie en y = 0); por fuera de la muralla las colinas se quedan igual.
	local zN, zS = -hz - 4, (Config.Map.SurZ or hz) + 4
	local dentro = Vector3.new(hx * 2 + 8, 0, zS - zN)
	T:FillBlock(CFrame.new(0, 44, (zN + zS) / 2), dentro + Vector3.new(0, 96, 0), Enum.Material.Air)
	T:FillBlock(CFrame.new(0, GROUND_TOP - 4, (zN + zS) / 2), dentro + Vector3.new(0, 8, 0), Enum.Material.Grass)

	-- Pavimentos: { cf = CFrame (centro en el suelo), size = Vector3 (X, Z), mat = Enum.Material, cyl = radio? }
	for _, p in ipairs(pavimentos) do
		local cf = CFrame.new(p.cf.Position.X, GROUND_TOP - 2, p.cf.Position.Z) * (p.cf - p.cf.Position)
		if p.radius then
			T:FillCylinder(cf - Vector3.new(0, 2, 0), 4, p.radius, p.mat) -- F1 v2: el cilindro sube medio vóxel más que el bloque
			-- ...y así no pinta la capa de arriba: se cambia la hierba por el material casilla a casilla (sin hierba bajo la plaza)
			local c, r = p.cf.Position, p.radius
			for gx = math.floor((c.X - r) / 4) * 4, c.X + r, 4 do
				for gz = math.floor((c.Z - r) / 4) * 4, c.Z + r, 4 do
					if Vector2.new(gx + 2 - c.X, gz + 2 - c.Z).Magnitude <= r - 1 then
						T:ReplaceMaterial(Region3.new(Vector3.new(gx, -8, gz), Vector3.new(gx + 4, 4, gz + 4)), 4, Enum.Material.Grass, p.mat)
					end
				end
			end
		else
			T:FillBlock(cf, Vector3.new(p.size.X, 4, p.size.Z), p.mat)
		end
	end

	-- Estanques hundidos: { cf, size (X, Z), depth }
	for _, e in ipairs(estanques or {}) do
		local rot = e.cf - e.cf.Position
		local pos = e.cf.Position
		local sz = Vector3.new(e.size.X, 0, e.size.Z)
		-- vaciar, fondo de arena/roca y agua hasta y = 0
		T:FillBlock(CFrame.new(pos.X, GROUND_TOP - 4, pos.Z) * rot, Vector3.new(sz.X + 4, 8, sz.Z + 4), Enum.Material.Mud)
		T:FillBlock(CFrame.new(pos.X, GROUND_TOP - 6, pos.Z) * rot, Vector3.new(sz.X, 4, sz.Z), Enum.Material.Sand)
		T:FillBlock(CFrame.new(pos.X, GROUND_TOP - 2, pos.Z) * rot, Vector3.new(sz.X, 4, sz.Z), Enum.Material.Water)
	end

	-- El Baseplate ya no hace falta: el suelo es terreno
	local base = workspace:FindFirstChild("Baseplate")
	if base then
		base:Destroy()
	end
end

return Ambiente
