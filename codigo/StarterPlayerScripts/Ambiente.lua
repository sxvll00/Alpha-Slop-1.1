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
local WEATHER = {
	Despejado = { icon = "☀️", cover = 0.35, cloudDensity = 0.25, cloudColor = rgb(255, 255, 255), atmDensity = 0.27,
		haze = 1.2, light = 1, rain = 0, sat = 0.12, wind = 3 },
	Nublado   = { icon = "☁️", cover = 0.78, cloudDensity = 0.55, cloudColor = rgb(225, 228, 235), atmDensity = 0.33,
		haze = 2, light = 0.78, rain = 0, sat = 0.02, wind = 6 },
	Lluvia    = { icon = "🌧️", cover = 0.92, cloudDensity = 0.8, cloudColor = rgb(160, 165, 178), atmDensity = 0.4,
		haze = 3, light = 0.58, rain = 0.7, sat = -0.08, wind = 10 },
	Tormenta  = { icon = "⛈️", cover = 0.97, cloudDensity = 0.95, cloudColor = rgb(105, 108, 122), atmDensity = 0.45,
		haze = 3.5, light = 0.45, rain = 1, sat = -0.15, wind = 18 },
	Niebla    = { icon = "🌫️", cover = 0.6, cloudDensity = 0.4, cloudColor = rgb(235, 235, 240), atmDensity = 0.58,
		haze = 7, light = 0.8, rain = 0, sat = -0.05, wind = 2 },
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
local rainPart = Instance.new("Part")
rainPart.Name = "Lluvia"
rainPart.Anchored = true
rainPart.CanCollide = false
rainPart.CanQuery = false
rainPart.CanTouch = false
rainPart.CastShadow = false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(70, 1, 70) -- zona pequeña alrededor de la cámara = lluvia densa
rainPart.Parent = workspace

local rain = Instance.new("ParticleEmitter")
rain.Name = "Gotas"
rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
rain.Color = ColorSequence.new(rgb(200, 215, 235))
rain.LightEmission = 0.35
rain.LightInfluence = 0.4 -- que se vea también al atardecer y de noche
rain.Transparency = NumberSequence.new(0.25)
rain.Size = NumberSequence.new(0.3)
rain.Squash = NumberSequence.new(-2.5) -- negativo = gotas alargadas en la dirección de caída (probado en Studio)
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Speed = NumberRange.new(85, 100)
rain.Lifetime = NumberRange.new(0.55, 0.75)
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
if rainSound then
	rainSound:Play()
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
	workspace:WaitForChild("Map", 30)
	task.wait(1)
	scanLights()
end)
workspace.ChildAdded:Connect(function(c)
	if c.Name == "Map" then
		task.wait(1)
		scanLights()
	end
end)

local lightsOn = nil
local function setLights(on)
	if on == lightsOn then
		return
	end
	lightsOn = on
	for _, l in ipairs(nightLights) do
		if l:IsA("Light") then
			l.Enabled = on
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
	atmosphere.Color = rgb(60, 45, 110)
	atmosphere.Decay = rgb(25, 15, 55)
	atmosphere.Glare = 0
	atmosphere.Haze = 1
	clouds.Enabled = false
	rain.Rate = 0
	sunRays.Intensity = 0
	cc.Brightness = 0
	cc.TintColor = rgb(225, 215, 255)
end

-- =====================================================================
-- BUCLE PRINCIPAL
-- =====================================================================
local camera = workspace.CurrentCamera
local acc = 0
local lastGravity = workspace.Gravity
local noClouds = false
RunService.RenderStepped:Connect(function(dt)
	if Lighting:GetAttribute("Cinematica") then
		applyCinematicLook()
		return
	end
	clouds.Enabled = not noClouds
	camera = workspace.CurrentCamera

	-- La lluvia sigue a la cámara cada frame (para que no se note el borde)
	local low = Lighting:GetAttribute("EfectosBajos") == true
	if camera then
		local cp = camera.CFrame.Position
		rainPart.CFrame = CFrame.new(cp.X, cp.Y + 45, cp.Z) + camera.CFrame.LookVector * Vector3.new(18, 0, 18)
	end

	-- El resto se recalcula unas 10 veces por segundo (suave de sobra y barato)
	acc += dt
	if acc < 0.1 and flash == 0 then
		return
	end
	acc = 0

	-- ¿Estamos en una isla de bioma? Su perfil (Config.Mundos[id].amb) manda sobre la hora, el tiempo y la niebla
	local prof, pw = nil, 0
	if camera then
		local cp = camera.CFrame.Position
		for _, m in pairs(Config.Mundos or {}) do
			local rel = cp - m.origin
			local d = Vector2.new(rel.X, rel.Z).Magnitude
			if d < m.radius + 250 then
				prof, pw = m.amb, 1 - math.clamp((d - m.radius - 60) / 190, 0, 1)
			end
		end
	end
	local gravity = (prof and pw > 0.5 and prof.gravity) or 196.2
	if gravity ~= lastGravity then
		lastGravity = gravity
		workspace.Gravity = gravity -- el personaje lo mueve el cliente: la gravedad local basta
	end

	local now = workspace:GetServerTimeNow()
	local clock = clockAt(now)
	if prof and prof.clock and pw > 0.5 then
		clock = prof.clock
	end
	local fixedHour = workspace:GetAttribute("HoraFija")
	if typeof(fixedHour) == "number" then
		clock = fixedHour % 24
	end
	local day, golden = dayFactors(clock)

	local slot = math.floor(now / A.WeatherSlot)
	local current, previous = weatherForSlot(slot), weatherForSlot(slot - 1)
	local t = smooth((now - slot * A.WeatherSlot) / A.Transition)
	local fixedWeather = workspace:GetAttribute("TiempoFijo")
	if typeof(fixedWeather) == "string" and WEATHER[fixedWeather] then
		current, previous, t = fixedWeather, fixedWeather, 1
	end
	if prof and pw > 0.5 then
		current, previous, t = "Despejado", "Despejado", 1 -- en las islas no llueve: manda su propio clima
	end
	local w = blendWeather(previous, current, t)
	Lighting:SetAttribute("Tiempo", t >= 0.5 and current or previous)
	Lighting:SetAttribute("TiempoIcono", WEATHER[t >= 0.5 and current or previous].icon)

	-- Hora y luz
	Lighting.ClockTime = clock
	local night = 1 - day
	Lighting.Brightness = lerp(1.2, 3.2, day) * lerp(1, w.light, day)
	-- De noche se ve bien: luz ambiente azulada suficiente para farmear
	Lighting.OutdoorAmbient = rgb(95, 105, 140):Lerp(rgb(135, 135, 145), day):Lerp(rgb(185, 140, 115), golden * 0.85)
	Lighting.Ambient = rgb(45, 50, 70):Lerp(rgb(70, 70, 78), day)
	Lighting.ExposureCompensation = lerp(0.35, 0, day) + (1 - w.light) * 0.25 + golden * 0.25
	Lighting.ColorShift_Top = rgb(255, 245, 230):Lerp(rgb(255, 190, 130), golden):Lerp(rgb(140, 160, 255), night)
	Lighting.ColorShift_Bottom = rgb(0, 0, 0)

	-- Atmósfera: azul de día, naranja al atardecer, azul marino de noche, gris con mal tiempo
	local dayColor = rgb(199, 214, 232):Lerp(rgb(170, 175, 185), 1 - w.light)
	local dayDecay = rgb(106, 118, 140):Lerp(rgb(110, 110, 118), 1 - w.light)
	atmosphere.Density = w.atmDensity + night * 0.05
	atmosphere.Offset = 0.2
	atmosphere.Color = rgb(45, 55, 95):Lerp(dayColor, day):Lerp(rgb(255, 196, 150), golden * w.light * 0.8)
	atmosphere.Decay = rgb(20, 25, 55):Lerp(dayDecay, day):Lerp(rgb(190, 110, 90), golden * w.light * 0.8)
	atmosphere.Glare = (0.15 + golden * 0.9) * w.light * day
	atmosphere.Haze = w.haze + golden * 0.8

	if prof and pw > 0 then
		atmosphere.Color = atmosphere.Color:Lerp(prof.atmColor, pw)
		atmosphere.Decay = atmosphere.Decay:Lerp(prof.atmDecay, pw)
		atmosphere.Density = lerp(atmosphere.Density, prof.density, pw)
		atmosphere.Haze = lerp(atmosphere.Haze, prof.haze, pw)
	end

	-- Nubes
	noClouds = prof ~= nil and pw > 0.5 and prof.clouds == false
	clouds.Enabled = not noClouds
	clouds.Cover = w.cover
	clouds.Density = w.cloudDensity
	clouds.Color = rgb(70, 75, 100):Lerp(w.cloudColor, math.max(day, 0.15)):Lerp(rgb(255, 190, 160), golden * 0.45)
	workspace.GlobalWind = Vector3.new(w.wind, 0, w.wind * 0.4)

	-- Postprocesado ("shaders" de Roblox): brillo suave, color vivo y rayos de sol
	bloom.Enabled = not low
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 1.7
	sunRays.Enabled = not low
	sunRays.Intensity = 0.07 * w.light * day + golden * 0.05
	sunRays.Spread = 0.55
	cc.Saturation = w.sat + golden * 0.1
	cc.Contrast = 0.08
	cc.TintColor = rgb(255, 255, 255):Lerp(rgb(215, 225, 255), night * 0.7)
	if prof and pw > 0 then
		cc.TintColor = cc.TintColor:Lerp(prof.tint, pw)
		cc.Saturation += (prof.sat or 0) * pw
	end
	cc.Brightness = flash * 0.45
	if flash > 0 then
		Lighting.Brightness += 4
	end

	-- Lluvia y sonido
	rain.Rate = w.rain * (low and 500 or 1800)
	if rainSound then
		rainSound.Volume = w.rain * 0.5
	end
	lightning(w.storm)

	-- Farolas: de noche o con tormenta/lluvia fuerte
	setLights(day < 0.75 or w.light < 0.65)
end)
