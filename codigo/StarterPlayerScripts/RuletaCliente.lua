-- LocalScript: StarterPlayer/StarterPlayerScripts/RuletaCliente
-- Anima la 🎡 Ruleta de la suerte del lobby (la lógica y el premio los decide el servidor, en Progresion):
--   · Anticipación (la rueda retrocede un poco), giro rápido y frenada larga con easing (5 vueltas + sector).
--   · La flecha da un "tic" y rebota cada vez que pasa un separador (más rápido = más tics).
--   · Aro de 32 luces: en reposo se persiguen despacio; girando, a toda velocidad; al ganar parpadean del color del premio.
--   · Al parar: el sector ganador brilla, confeti y chispas, y el cartel anuncia quién ha ganado.
--   · El cartel muestra TU cuenta atrás para la próxima tirada gratis.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local P = Config.Progresion
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RuletaGiro = Remotes:WaitForChild("RuletaGiro", 60)
local okSlopSonidos, SlopSonidos = pcall(function()
	return require(ReplicatedStorage:WaitForChild("SlopUI", 15):WaitForChild("Sonidos", 5))
end)
local function slopSound(nombre)
	if okSlopSonidos and SlopSonidos then
		pcall(SlopSonidos.Play, nombre)
	end
end
local DataUpdated = Remotes:WaitForChild("DataUpdated")

local SECTOR = 360 / #P.Premios

local function now()
	return workspace:GetServerTimeNow()
end
local function sound(id, volume, speed, parent)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.5
	s.PlaybackSpeed = speed or 1
	s.RollOffMaxDistance = 120
	s.Parent = parent or workspace
	s:Play()
	Debris:AddItem(s, 3)
end

-- Espera al mapa y a la ruleta
local map = workspace:WaitForChild("Map", 120)
local ruleta = map and map:WaitForChild("Lobby", 60) and map.Lobby:WaitForChild("Ruleta", 60)
if not ruleta then
	warn("[RuletaCliente] No encuentro la ruleta")
	return
end
local rueda = ruleta:WaitForChild("Rueda")
local flecha = ruleta:WaitForChild("Flecha")
local eje = rueda:GetAttribute("Eje")
local pivote = flecha:GetAttribute("Pivote")

-- Posiciones base (ángulo 0) de todas las piezas de la rueda, relativas al eje
local wheelParts, wheelRel = {}, {}
local lights, sectors = {}, {}
local function collect()
	table.clear(wheelParts)
	table.clear(wheelRel)
	table.clear(lights)
	table.clear(sectors)
	-- El servidor deja la rueda girada al ángulo actual (atributo Angulo de la ruleta): la "desgiramos"
	local a0 = ruleta:GetAttribute("AnguloConstruido") or 0
	local undo = CFrame.Angles(0, 0, -math.rad(a0))
	for _, d in ipairs(rueda:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(wheelParts, d)
			table.insert(wheelRel, undo * eje:ToObjectSpace(d.CFrame))
			if d.Name == "LuzRuleta" then
				table.insert(lights, { part = d, orden = d:GetAttribute("Orden") or 0, color = d.Color })
			elseif d.Name:match("^Sector%d") then
				local i = tonumber(d.Name:match("%d+"))
				sectors[i] = sectors[i] or {}
				table.insert(sectors[i], { part = d, color = d.Color })
			end
		end
	end
end
collect()

local arrowParts, arrowRel = {}, {}
for _, d in ipairs(flecha:GetDescendants()) do
	if d:IsA("BasePart") then
		table.insert(arrowParts, d)
		table.insert(arrowRel, pivote:ToObjectSpace(d.CFrame))
	end
end

local angle = ruleta:GetAttribute("Angulo") or 0
local function placeWheel(deg)
	local rot = eje * CFrame.Angles(0, 0, math.rad(deg))
	local cfs = table.create(#wheelParts)
	for i, rel in ipairs(wheelRel) do
		cfs[i] = rot * rel
	end
	workspace:BulkMoveTo(wheelParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
local function placeArrow(deg)
	local rot = pivote * CFrame.Angles(0, 0, math.rad(deg))
	local cfs = table.create(#arrowParts)
	for i, rel in ipairs(arrowRel) do
		cfs[i] = rot * rel
	end
	workspace:BulkMoveTo(arrowParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
placeWheel(angle)

-- =====================================================================
-- CARTEL: cuenta atrás personal
-- =====================================================================
local cartel = ruleta:FindFirstChild("CartelRuleta")
local tiempoLabel = cartel and cartel:FindFirstChild("Tiempo", true)
local lastSpin, espera = 0, P.RuletaEspera
local anuncio, anuncioHasta = nil, 0
DataUpdated.OnClientEvent:Connect(function(snap)
	if typeof(snap) == "table" and snap.LastSpin then
		lastSpin = snap.LastSpin
		espera = snap.RuletaEspera or espera
	end
end)
local promptObj = ruleta:FindFirstChildWhichIsA("ProximityPrompt", true)

-- =====================================================================
-- GIRO
-- =====================================================================
local spin = nil -- { from, to, start, dur, index, name, userId }
local kick, kickVel = 0, 0 -- muelle de la flecha
local lastBoundary = math.floor((angle + SECTOR / 2) / SECTOR)
local winFlash = 0
local winColor = Color3.new(1, 1, 1)

local function easeOutQuint(x)
	return 1 - (1 - x) ^ 5
end
-- Anticipación: los primeros 0,35 s retrocede 14º; luego sale disparada y frena poco a poco
local function spinAngle(s, t)
	local u = math.clamp(t / s.dur, 0, 1)
	local anticip = 0.35 / s.dur
	if u < anticip then
		local k = u / anticip
		return s.from - 14 * math.sin(k * math.pi * 0.5)
	end
	local k = (u - anticip) / (1 - anticip)
	return (s.from - 14) + (s.to - s.from + 14) * easeOutQuint(k)
end

local function celebrateWin(s)
	local prize = P.Premios[s.index]
	winColor = prize and prize.color or Color3.new(1, 1, 1)
	winFlash = 2.8
	-- El sector ganador se enciende
	for _, piece in ipairs(sectors[s.index] or {}) do
		piece.part.Material = Enum.Material.Neon
		task.delay(2.8, function()
			piece.part.Material = Enum.Material.SmoothPlastic
			piece.part.Color = piece.color
		end)
	end
	local fx = ruleta:FindFirstChild("FXRuleta")
	if fx then
		for _, e in ipairs(fx:GetDescendants()) do
			if e:IsA("ParticleEmitter") then
				e:Emit(e.Name == "Confeti" and 140 or 70)
			end
		end
	end
	sound("rbxasset://sounds/electronicpingshort.wav", 0.8, 0.9, fx)
	if prize then
		anuncio = (s.userId == player.UserId and "¡Has ganado " or (s.name or "Alguien") .. " gana ") .. prize.icono .. " " .. prize.nombre .. "!"
		anuncioHasta = os.clock() + 5
	end
end

if RuletaGiro then
	RuletaGiro.OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" then
			return
		end
		-- Si llega tarde (lag), se recorta el tiempo transcurrido para acabar a la vez que el servidor
		local elapsed = math.clamp(now() - (data.start or now()), 0, data.dur or 6)
		spin = { from = data.from or angle, to = data.to, dur = data.dur or P.RuletaGiro, index = data.index, name = data.name,
			userId = data.userId, t0 = os.clock() - elapsed }
		sound("rbxasset://sounds/swoosh.wav", 0.6, 0.8, ruleta:FindFirstChild("Boton", true))
		if data.userId == game:GetService("Players").LocalPlayer.UserId then
			slopSound("Ruleta")
			-- mientras gira TU ruleta no sale ningún anuncio encima
			local PrioridadUI = require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI"))
			PrioridadUI.Bloquear("Ruleta", true)
			task.delay((data.dur or 6) + 3, PrioridadUI.Bloquear, "Ruleta", false)
		end
	end)
end

-- =====================================================================
-- BUCLE
-- =====================================================================
local textAcc, lightAcc = 0, 0
RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local near = cam and (cam.CFrame.Position - eje.Position).Magnitude < 260

	-- Rueda
	local speed = 0
	if spin then
		local t = os.clock() - spin.t0
		local prev = angle
		angle = spinAngle(spin, t)
		speed = math.abs(angle - prev) / math.max(dt, 1e-3)
		if t >= spin.dur then
			angle = spin.to
			local s = spin
			spin = nil
			celebrateWin(s)
		end
		if near then
			placeWheel(angle)
		end
		-- Tic de la flecha al pasar un separador
		local boundary = math.floor((angle + SECTOR / 2) / SECTOR)
		if boundary ~= lastBoundary then
			lastBoundary = boundary
			kickVel += (speed > 400 and 260 or 420) * (angle > prev and 1 or -1)
			if near and speed < 900 then
				sound("rbxasset://sounds/clickfast.wav", 0.35, 1 + math.min(speed / 1500, 0.6), flecha:FindFirstChildWhichIsA("BasePart"))
			end
		end
	end
	-- Muelle amortiguado de la flecha (se dobla en contra del giro y vuelve)
	kickVel += (-kick * 260 - kickVel * 14) * dt
	kick = math.clamp(kick + kickVel * dt, -32, 32)
	if near and (math.abs(kick) > 0.05 or math.abs(kickVel) > 0.5) then
		placeArrow(-kick)
	end

	-- Luces a 30 Hz
	lightAcc += dt
	if lightAcc >= 1 / 30 and near then
		lightAcc = 0
		local t = os.clock()
		winFlash = math.max(0, winFlash - 1 / 30)
		local n = #lights
		for _, l in ipairs(lights) do
			local p = l.part
			if winFlash > 0 then
				local on = math.floor(t * 8) % 2 == (l.orden % 2)
				p.Color = on and winColor or Color3.new(1, 1, 1)
				p.Transparency = on and 0 or 0.4
			else
				local chase = spin and 18 or 3
				local w = (math.sin((l.orden / n) * math.pi * 2 * 4 - t * chase) + 1) / 2
				p.Color = l.color
				p.Transparency = 0.6 * (1 - w ^ 3)
			end
		end
	end

	-- Cartel y prompt (4 veces por segundo)
	textAcc += dt
	if textAcc >= 0.25 then
		textAcc = 0
		local left = (lastSpin or 0) + espera - now()
		local txt
		if anuncio and os.clock() < anuncioHasta then
			txt = anuncio
		elseif spin then
			txt = "🎡 ¡" .. (spin.userId == player.UserId and "Tu tirada" or ("Gira " .. (spin.name or "alguien"))) .. "!"
		elseif left > 0 then
			txt = "Próxima tirada gratis: " .. string.format("%d:%02d", left // 60, left % 60)
		else
			txt = "¡Tirada GRATIS! 🎁"
		end
		if tiempoLabel then
			tiempoLabel.Text = txt
		end
		if promptObj then
			promptObj.ActionText = left > 0 and string.format("Girar (%d:%02d)", left // 60, left % 60) or "Girar la ruleta"
		end
	end
end)
