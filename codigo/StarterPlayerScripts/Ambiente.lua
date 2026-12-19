-- LocalScript: StarterPlayer/StarterPlayerScripts/Ambiente
-- Cielo, ciclo de día y noche, tiempo (despejado, nublado, lluvia, tormenta, niebla) y postprocesado.
--   · Todo se calcula en el cliente con la hora del servidor (workspace:GetServerTimeNow), así todos los
--     jugadores ven la misma hora y el mismo tiempo sin enviar nada por la red.
--   · Durante la cinemática de lanzamiento (Lighting atributo "Cinematica") se pausa y pone un cielo nocturno.
--   · Ajustes (ventana ⚙️): Lighting atributo "EfectosBajos" = true reduce lluvia y efectos para móviles flojos.
--   · Publica para la interfaz: Lighting atributos "Tiempo" (nombre) y "TiempoIcono".
--   · Para probar o grabar: pon en Workspace el atributo "HoraFija" (número 0-24) y/o "TiempoFijo"
--     ("Despejado", "Nublado", "Lluvia", "Tormenta" o "Niebla"). Bórralos para volver al ciclo normal.
-- Nota: la tecnología de luz "Future" (sombras de todas las luces) se activa en Lighting > Technology, en Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local A = Config.Ambiente
local Biomas = require(ReplicatedStorage:WaitForChild("BiomasVisuales")) -- ALPHA 1.3: cielo, luz y clima del bioma que has elegido (solo en tu pantalla)
local jugador = Players.LocalPlayer

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function lerp(a, b, t)
	return a + (b - a) * t
end
local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function getOrMake(className, name, parent)
	local inst = parent:FindFirstChild(name)
	if not inst or not inst:IsA(className) then
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = parent
	end
	return inst
end

-- =====================================================================
-- OBJETOS DEL CIELO Y POSTPROCESADO
-- =====================================================================
local sky = Lighting:FindFirstChildOfClass("Sky") or getOrMake("Sky", "Cielo", Lighting)
sky.CelestialBodiesShown = true
sky.SunAngularSize = 13
sky.MoonAngularSize = 9
sky.StarCount = 3000

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or getOrMake("Atmosphere", "Atmosfera", Lighting)
local bloom = getOrMake("BloomEffect", "Brillo", Lighting)
local cc = getOrMake("ColorCorrectionEffect", "Color", Lighting)
local sunRays = getOrMake("SunRaysEffect", "RayosSol", Lighting)

local terrain = workspace:WaitForChild("Terrain")
local clouds = terrain:FindFirstChildOfClass("Clouds") or getOrMake("Clouds", "Nubes", terrain)

-- Ajustes fijos de la luz (los que se pueden cambiar por script)
Lighting.GlobalShadows = true
-- Cada ajuste por separado: si uno no se puede cambiar por script, los demás sí se aplican
for prop, value in pairs({
	ShadowSoftness = 0.15,
	EnvironmentDiffuseScale = 1,
	EnvironmentSpecularScale = 1,
	GeographicLatitude = 38, -- el sol hace un arco inclinado, sombras más bonitas
}) do
	pcall(function()
		Lighting[prop] = value
	end)
end

-- =====================================================================
-- HORA DEL DÍA
-- =====================================================================
-- Fase 0..1 del ciclo -> hora del reloj. El día (6:00-18:30) ocupa DayShare del ciclo.
local function clockAt(serverTime)
	local p = (serverTime / A.DayLength) % 1
	if p < A.DayShare then
		return 6 + p / A.DayShare * 12.5
	end
	return (18.5 + (p - A.DayShare) / (1 - A.DayShare) * 11.5) % 24
end

-- 1 = pleno día, 0 = noche cerrada. golden = cerca del amanecer/atardecer.
local function dayFactors(clock)
	local day
	if clock >= 7.5 and clock <= 17.5 then
		day = 1
	elseif clock > 5.5 and clock < 7.5 then
		day = smooth((clock - 5.5) / 2)
	elseif clock > 17.5 and clock < 19.5 then
		day = 1 - smooth((clock - 17.5) / 2)
	else
		day = 0
	end
	local golden = math.max(0, 1 - math.abs(clock - 6.6) / 1.4) + math.max(0, 1 - math.abs(clock - 18.3) / 1.4)
	return day, math.clamp(golden, 0, 1)
end

-- =====================================================================
-- TIEMPO
-- =====================================================================
-- 🎄 ALPHA 1.4: invierno. 'rain' ahora es la cantidad de NIEVE (siempre nieva un poco). Lluvia = nevada,
-- Tormenta = ventisca (sin relámpagos). Los nombres no cambian porque Config.Ambiente.Weights los usa.
local WEATHER = {
	Despejado = { icon = "❄️", cover = 0.35, cloudDensity = 0.25, cloudColor = rgb(255, 255, 255), atmDensity = 0.27,
		haze = 1.2, light = 1, rain = 0.25, sat = 0.05, wind = 3 },
	Nublado   = { icon = "☁️", cover = 0.78, cloudDensity = 0.55, cloudColor = rgb(225, 228, 235), atmDensity = 0.33,
		haze = 2, light = 0.78, rain = 0.45, sat = 0.02, wind = 6 },
	Lluvia    = { icon = "🌨️", cover = 0.92, cloudDensity = 0.8, cloudColor = rgb(160, 165, 178), atmDensity = 0.4,
		haze = 3, light = 0.58, rain = 0.7, sat = -0.08, wind = 10 },
	Tormenta  = { icon = "🌬️", cover = 0.97, cloudDensity = 0.95, cloudColor = rgb(105, 108, 122), atmDensity = 0.45,
		haze = 3.5, light = 0.45, rain = 1, sat = -0.15, wind = 18 },
	Niebla    = { icon = "🌫️", cover = 0.6, cloudDensity = 0.4, cloudColor = rgb(235, 235, 240), atmDensity = 0.58,
		haze = 7, light = 0.8, rain = 0.3, sat = -0.05, wind = 2 },
}
local ORDER = { "Despejado", "Nublado", "Lluvia", "Tormenta", "Niebla" }

local function weatherForSlot(slot)
	local total = 0
	for _, name in ipairs(ORDER) do
		total += A.Weights[name] or 0
	end
	local roll = Random.new(slot * 7919 + 13):NextNumber() * total
	for _, name in ipairs(ORDER) do
		roll -= A.Weights[name] or 0
		if roll <= 0 then
			return name
		end
	end
	return "Despejado"
end

-- Mezcla de dos tiempos (t = 0 -> a, 1 -> b)
local function blendWeather(a, b, t)
	local wa, wb = WEATHER[a], WEATHER[b]
	return {
		cover = lerp(wa.cover, wb.cover, t),
		cloudDensity = lerp(wa.cloudDensity, wb.cloudDensity, t),
		cloudColor = wa.cloudColor:Lerp(wb.cloudColor, t),
		atmDensity = lerp(wa.atmDensity, wb.atmDensity, t),
		haze = lerp(wa.haze, wb.haze, t),
		light = lerp(wa.light, wb.light, t),
		rain = lerp(wa.rain, wb.rain, t),
		sat = lerp(wa.sat, wb.sat, t),
		wind = lerp(wa.wind, wb.wind, t),
		storm = (a == "Tormenta" and 1 - t or 0) + (b == "Tormenta" and t or 0),
	}
end

-- =====================================================================
-- LLUVIA (sigue a la cámara)
-- =====================================================================
-- =====================================================================
-- 🌍 BIOMA DEL JUGADOR (ALPHA 1.3). El atributo BiomaVisual del jugador se pone en este cliente y no se replica.
-- =====================================================================
local ICONO_SIN_NIEVE = { Despejado = "☀️", Nublado = "☁️", Lluvia = "🌧️", Tormenta = "⛈️", Niebla = "🌫️" }
local bioma, biomaPuesto = Biomas.ORIGINAL, nil
local PROPS_COPOS = { "Texture", "Color", "LightEmission", "LightInfluence", "Transparency", "Size", "Squash", "Speed", "Lifetime", "Acceleration", "Drag",
	"EmissionDirection", "Orientation", "Rotation", "RotSpeed" }
local coposBase = nil -- cómo eran los copos de nieve, para volver a la Tundra

local function pasoBioma(emisor)
	local id = jugador:GetAttribute("BiomaVisual") or "Tundra"
	if id == biomaPuesto then
		return
	end
	biomaPuesto = id
	bioma = Biomas.Get(id)
	if not coposBase then
		coposBase = {}
		for _, p in ipairs(PROPS_COPOS) do
			coposBase[p] = emisor[p]
		end
	end
	for p, v in pairs(coposBase) do
		emisor[p] = v
	end
	emisor:Clear()
	local c = bioma.clima
	if not c then
		return
	end
	if typeof(c.color) == "table" then
		local ks = {}
		for i, col in ipairs(c.color) do
			ks[i] = ColorSequenceKeypoint.new((i - 1) / (#c.color - 1), col)
		end
		emisor.Color = ColorSequence.new(ks)
	else
		emisor.Color = ColorSequence.new(c.color)
	end
	emisor.Texture = c.tex
	emisor.LightEmission = c.emision
	emisor.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, c.transp),
		NumberSequenceKeypoint.new(0.8, c.transp), NumberSequenceKeypoint.new(1, 1) })
	emisor.Size = NumberSequence.new(c.tam[1], c.tam[2])
	emisor.Squash = NumberSequence.new(c.estira or 0)
	emisor.Speed = NumberRange.new(c.vel[1], c.vel[2])
	emisor.Lifetime = NumberRange.new(c.vida[1], c.vida[2])
	emisor.Acceleration = c.acel
	emisor.EmissionDirection = c.arriba and Enum.NormalId.Top or Enum.NormalId.Bottom
	if c.lluvia then
		emisor.Orientation = Enum.ParticleOrientation.VelocityParallel
		emisor.Rotation, emisor.RotSpeed, emisor.Drag = NumberRange.new(0), NumberRange.new(0), 0
	end
end

-- Encima del cielo normal (hora y tiempo del servidor): color del aire, bruma, nubes y luz del bioma
local function aplicarBioma(day, night)
	if bioma.nieve then
		return
	end
	local b = bioma
	atmosphere.Color = atmosphere.Color:Lerp(b.aire, 0.4 + 0.35 * day)
	atmosphere.Decay = atmosphere.Decay:Lerp(b.aire:Lerp(rgb(0, 0, 0), 0.45), 0.5)
	atmosphere.Haze += b.bruma
	clouds.Color = clouds.Color:Lerp(b.nube, 0.3 + 0.5 * day)
	Lighting.Brightness *= b.luz
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(b.aire, 0.22)
	cc.Saturation += b.sat
	cc.TintColor = cc.TintColor:Lerp(b.tinte, 0.75)
end

local rainPart = Instance.new("Part")
rainPart.Name = "Lluvia"
rainPart.Anchored = true
rainPart.CanCollide = false
rainPart.CanQuery = false
rainPart.CanTouch = false
rainPart.CastShadow = false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(150, 1, 150) -- ❄️ nieve: zona amplia alrededor de la cámara
rainPart.Parent = workspace

local rain = Instance.new("ParticleEmitter")
rain.Name = "Gotas"
rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
-- ❄️ copos de nieve: lentos, que bailan con el viento
rain.Color = ColorSequence.new(rgb(250, 252, 255))
rain.LightEmission = 0.5
rain.LightInfluence = 0.3 -- que se vea también de noche
rain.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
rain.Size = NumberSequence.new(0.32, 0.22)
rain.Orientation = Enum.ParticleOrientation.FacingCamera
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Speed = NumberRange.new(5, 8)
rain.Lifetime = NumberRange.new(7, 9)
rain.Rotation = NumberRange.new(0, 360)
rain.RotSpeed = NumberRange.new(-60, 60)
rain.Acceleration = Vector3.new(1.2, -0.5, 0.5)
rain.Drag = 0.3
rain.Shape = Enum.ParticleEmitterShape.Box
rain.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
rain.Rate = 0
rain.Parent = rainPart

local function makeSound(id, looped)
	if not id or id == 0 then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. tostring(id)
	s.Looped = looped
	s.Volume = 0
	s.Parent = SoundService
	return s
end
local rainSound = makeSound(A.RainSoundId, true)
local thunderSound = makeSound(A.ThunderSoundId, false)
local birdsSound = makeSound(A.BirdsSoundId, true) -- P4: ambiente de pájaros (de día y sin lluvia)
if rainSound then
	rainSound:Play()
end
if birdsSound then
	birdsSound:Play()
end

-- =====================================================================
-- FAROLAS: se encienden al anochecer o con mal tiempo (luces del mapa llamadas "LuzNoche")
-- =====================================================================
local nightLights = {}
local function scanLights()
	nightLights = {}
	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("Light") and d.Name == "LuzNoche" then
			table.insert(nightLights, d)
		elseif d:IsA("BasePart") and d.Name == "Bombilla" then
			table.insert(nightLights, d)
		end
	end
end
task.spawn(function()
	local map = workspace:WaitForChild("Map", 30)
	task.wait(1)
	scanLights()
	-- Academia F12: las luces que se añaden después (focos de la Academia, replicación tardía) también cuentan
	if map then
		map.DescendantAdded:Connect(function(d)
			if (d:IsA("Light") and d.Name == "LuzNoche") or (d:IsA("BasePart") and d.Name == "Bombilla") then
				table.insert(nightLights, d)
				lightsOn = nil -- que el siguiente repaso las ponga como toca
			end
		end)
	end
end)
workspace.ChildAdded:Connect(function(c)
	if c.Name == "Map" then
		task.wait(1)
		scanLights()
	end
end)

local lightsOn = nil
local function setLights(on)
	-- 17.15: las luces se repasan siempre (10 veces/s) porque VFXController puede apagar las lejanas (atributo VFXOff)
	local cambia = on ~= lightsOn
	lightsOn = on
	for _, l in ipairs(nightLights) do
		if l:IsA("Light") then
			l.Enabled = on and not l:GetAttribute("VFXOff")
		elseif not cambia then
			continue
		elseif l:IsA("BasePart") then
			l.Material = on and Enum.Material.Neon or Enum.Material.Glass
			l.Color = on and rgb(255, 210, 140) or rgb(200, 200, 190)
		end
	end
end

-- =====================================================================
-- RELÁMPAGOS
-- =====================================================================
local flash = 0
local nextLightning = os.clock() + 8
local function lightning(stormAmount)
	if stormAmount < 0.6 or os.clock() < nextLightning then
		return
	end
	nextLightning = os.clock() + Random.new():NextNumber(6, 16)
	task.spawn(function()
		for _ = 1, Random.new():NextInteger(1, 2) do
			flash = 1
			task.wait(0.07)
			flash = 0
			task.wait(0.09)
		end
		if thunderSound then
			task.wait(Random.new():NextNumber(0.4, 1.6))
			thunderSound.Volume = 0.6
			thunderSound:Play()
		end
	end)
end

-- =====================================================================
-- CINEMÁTICA: cielo nocturno fijo mientras dura
-- =====================================================================
local function applyCinematicLook()
	atmosphere.Density = 0.35
	atmosphere.Offset = 0
	atmosphere.Color = bioma.nieve and rgb(60, 45, 110) or rgb(60, 45, 110):Lerp(bioma.aire, 0.45)
	atmosphere.Decay = rgb(25, 15, 55)
	atmosphere.Glare = 0
	atmosphere.Haze = 1
	clouds.Enabled = false
	rain.Rate = 0
	sunRays.Intensity = 0
	cc.Brightness = 0
	cc.TintColor = bioma.nieve and rgb(225, 215, 255) or rgb(225, 215, 255):Lerp(bioma.tinte, 0.6)
end

-- =====================================================================
-- BUCLE PRINCIPAL
-- =====================================================================
local camera = workspace.CurrentCamera
local acc = 0
RunService.RenderStepped:Connect(function(dt)
	if Lighting:GetAttribute("Cinematica") then
		applyCinematicLook()
		return
	end
	clouds.Enabled = true
	camera = workspace.CurrentCamera

	-- La lluvia sigue a la cámara cada frame (para que no se note el borde)
	-- 17.15: la calidad de efectos (VFXController) decide bloom, rayos y lluvia; el modo rendimiento la pone en LOW
	local calidad = Lighting:GetAttribute("CalidadVFX")
	local low = Lighting:GetAttribute("EfectosBajos") == true or calidad == "LOW"
	if camera then
		local cp = camera.CFrame.Position
		rainPart.CFrame = CFrame.new(cp.X, cp.Y + (bioma.clima and bioma.clima.alto or 38), cp.Z) + camera.CFrame.LookVector * Vector3.new(30, 0, 30)
	end

	-- El resto se recalcula unas 10 veces por segundo (suave de sobra y barato)
	acc += dt
	if acc < 0.1 and flash == 0 then
		return
	end
	acc = 0

	local now = workspace:GetServerTimeNow()
	local clock = clockAt(now)
	local fixedHour = workspace:GetAttribute("HoraFija")
	if typeof(fixedHour) == "number" then
		clock = fixedHour % 24
	end
	pasoBioma(rain)
	if bioma.hora then
		clock = bioma.hora -- biomas de noche eterna (Galaxia, Fantasmas, Vacío)
	end
	local day, golden = dayFactors(clock)

	local slot = math.floor(now / A.WeatherSlot)
	local current, previous = weatherForSlot(slot), weatherForSlot(slot - 1)
	local t = smooth((now - slot * A.WeatherSlot) / A.Transition)
	local fixedWeather = workspace:GetAttribute("TiempoFijo")
	if typeof(fixedWeather) == "string" and WEATHER[fixedWeather] then
		current, previous, t = fixedWeather, fixedWeather, 1
	end
	local w = blendWeather(previous, current, t)
	Lighting:SetAttribute("Tiempo", t >= 0.5 and current or previous)
	local nombreTiempo = t >= 0.5 and current or previous
	Lighting:SetAttribute("TiempoIcono", bioma.nieve and WEATHER[nombreTiempo].icon or ICONO_SIN_NIEVE[nombreTiempo])

	-- Hora y luz
	Lighting.ClockTime = clock
	local night = 1 - day
	Lighting.Brightness = lerp(1.9, 2.6, day) * lerp(1, w.light, day) -- Remodelación F6: 3.2 quemaba la nieve y los blancos -- F1 v2: noche menos oscura (antes 1.2)
	-- De noche se ve bien: luz ambiente azulada suficiente para farmear
	-- Fase H: noche algo más clara (antes 125,132,168 y exposición 0.35) porque la auditoría la vio oscura
	golden *= 0.45 -- ❄️ invierno: atardecer menos naranja
	-- Academia F12 (18 dic): noche de anime sobrenatural, azul con un punto morado. La luz ambiente baja poco
	-- (antes 148,160,200) para que caminos y personajes se sigan leyendo; el contraste lo ponen faroles y neones.
	Lighting.OutdoorAmbient = rgb(132, 136, 196):Lerp(rgb(140, 148, 168), day):Lerp(rgb(185, 150, 140), golden * 0.85)
	Lighting.Ambient = rgb(66, 62, 98):Lerp(rgb(70, 70, 78), day)
	Lighting.ExposureCompensation = lerp(0.5, -0.08, day) + (1 - w.light) * 0.25 + golden * 0.25
	Lighting.ColorShift_Top = rgb(255, 245, 230):Lerp(rgb(255, 190, 130), golden):Lerp(rgb(150, 140, 255), night)
	Lighting.ColorShift_Bottom = rgb(0, 0, 0)

	-- Atmósfera: azul de día, naranja al atardecer, azul marino de noche, gris con mal tiempo
	local dayColor = rgb(204, 224, 248):Lerp(rgb(180, 190, 205), 1 - w.light)
	local dayDecay = rgb(112, 136, 178):Lerp(rgb(120, 126, 140), 1 - w.light)
	atmosphere.Density = w.atmDensity + night * 0.05
	atmosphere.Offset = 0.2
	atmosphere.Color = rgb(50, 44, 102):Lerp(dayColor, day):Lerp(rgb(255, 196, 150), golden * w.light * 0.8)
	atmosphere.Decay = rgb(28, 18, 62):Lerp(dayDecay, day):Lerp(rgb(190, 110, 90), golden * w.light * 0.8)
	atmosphere.Glare = (0.15 + golden * 0.9) * w.light * day
	atmosphere.Haze = w.haze + golden * 0.8

	-- Nubes
	clouds.Cover = w.cover
	clouds.Density = w.cloudDensity
	clouds.Color = rgb(70, 75, 100):Lerp(w.cloudColor, math.max(day, 0.15)):Lerp(rgb(255, 190, 160), golden * 0.45)
	workspace.GlobalWind = Vector3.new(w.wind, 0, w.wind * 0.4)

	-- Postprocesado ("shaders" de Roblox): brillo suave, color vivo y rayos de sol
	bloom.Enabled = not low
	bloom.Intensity = calidad == "ULTRA" and 0.5 or 0.42 -- F6: menos halo en neones y nieve
	bloom.Size = 24
	bloom.Threshold = 2.1
	sunRays.Enabled = not low and calidad ~= "MEDIUM"
	sunRays.Intensity = 0.045 * w.light * day + golden * 0.04
	sunRays.Spread = 0.55
	cc.Saturation = w.sat + golden * 0.1
	cc.Contrast = 0.1 + 0.06 * night -- sombras más hondas de noche
	cc.TintColor = rgb(244, 248, 255):Lerp(rgb(214, 210, 255), night * 0.7)
	aplicarBioma(day, night)
	cc.Brightness = flash * 0.45
	if flash > 0 then
		Lighting.Brightness += 4
	end

	-- Lluvia y sonido
	-- ❄️ nieve: copos lentos (unos 8 s de vida), así que bastan pocas por segundo
	local cantidad = low and 70 or (calidad == "MEDIUM" and 130 or calidad == "ULTRA" and 260 or 200)
	if bioma.nieve then
		rain.Rate = w.rain * cantidad
	else
		rain.Rate = bioma.clima.cantidad * (0.7 + 0.5 * w.rain) * cantidad
	end
	if rainSound then
		rainSound.Volume = bioma.clima and bioma.clima.lluvia and 0.12 or 0 -- solo suena donde llueve (selva, pantano)
	end
	if birdsSound then
		birdsSound.Volume = 0.05 * day * math.clamp(1 - w.rain, 0, 1)
	end

	-- Farolas: de noche o con tormenta/lluvia fuerte
	setLights(day < 0.75 or w.light < 0.65)
end)
