-- LocalScript: StarterPlayer/StarterPlayerScripts/Musica  (extras v0.7 para Slop ALPHA 1.2)
-- Música ambiental según dónde estés: Lobby, Mercado, Entrenamiento y Granjas (Config.Map.Areas), cada zona
-- del pasillo (Prado, Selva, Desierto, Tundra, Volcán) y una pista tranquila para el lobby y las granjas de noche.
--   · Pistas y volúmenes en ExtrasConfig.Musica.
--   · Fundido cruzado al cambiar de zona; si vuelves, la pista sigue por donde iba.
--   · Durante las cinemáticas (Lighting atributo "Cinematica") la música baja.
--   · ExtrasCliente pone SoundService atributo "MusicaOn" = false para apagarla (botón 🎵).
-- Script NUEVO: no toca ningún script del juego.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local M = require(ReplicatedStorage:WaitForChild("ExtrasConfig")).Musica

local player = Players.LocalPlayer

local group = Instance.new("SoundGroup")
group.Name = "MusicaAmbiental"
group.Volume = 1
group.Parent = SoundService

local sounds = {} -- [clave] = Sound | false
local function soundFor(key)
	if sounds[key] ~= nil then
		return sounds[key] or nil
	end
	local track = M.Tracks[key]
	if not track or not track.id or track.id == 0 then
		sounds[key] = false
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "Musica_" .. key
	s.SoundId = "rbxassetid://" .. tostring(track.id)
	s.Looped = true
	s.Volume = 0
	s.SoundGroup = group
	s.Parent = SoundService
	sounds[key] = s
	return s
end

-- ¿En qué zona del pasillo está esta posición? (Config.Pasillo + Config.Biomes)
local function pasilloZone(pos)
	local P = Config.Pasillo
	if not P then
		return nil
	end
	if math.abs(pos.X - P.CentroX) > P.Ancho / 2 + 12 or pos.Z > P.InicioZ then
		return nil
	end
	local index = math.floor((P.InicioZ - pos.Z) / P.LargoZona) + 1
	index = math.clamp(index, 1, #Config.Biomes)
	return Config.Biomes[index].id
end

local function areaAt(pos)
	for key, area in pairs(Config.Map.Areas) do
		local d = pos - area.center
		if math.abs(d.X) <= area.size.X / 2 and math.abs(d.Z) <= area.size.Z / 2 then
			return key
		end
	end
	return nil
end

local current = nil
local function pickTrack()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return current
	end
	local pos = root.Position
	local zone = pasilloZone(pos)
	if zone then
		return zone
	end
	local area = areaAt(pos)
	if not area then
		return current or "Lobby" -- bordes y caminos: sigue lo que sonaba
	end
	local clock = Lighting.ClockTime
	if (clock < 6 or clock >= 19.5) and (area == "Lobby" or area == "Granjas") and M.Tracks.Noche and M.Tracks.Noche.id ~= 0 then
		return "Noche"
	end
	return area
end

task.spawn(function()
	while true do
		current = pickTrack()
		task.wait(0.5)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	local master = (SoundService:GetAttribute("MusicaOn") ~= false) and M.Volume or 0
	if Lighting:GetAttribute("Cinematica") then
		master *= M.CinematicDuck
	end
	local cur = current and soundFor(current)
	local step = dt / math.max(M.FadeTime, 0.05)
	local maxVol = math.max(master, 0.01)
	for key, s in pairs(sounds) do
		if s then
			local target = 0
			if s == cur then
				target = master * (M.Tracks[key].vol or 1)
				if key == "Noche" then
					target *= M.NightVolume
				end
			end
			if s.Volume < target then
				s.Volume = math.min(target, s.Volume + step * maxVol)
			elseif s.Volume > target then
				s.Volume = math.max(target, s.Volume - step * maxVol)
			end
			if target > 0 and not s.IsPlaying then
				if s.TimePosition > 0 then
					s:Resume()
				else
					s:Play()
				end
			elseif target == 0 and s.Volume <= 0.001 and s.IsPlaying then
				s:Pause()
			end
		end
	end
end)
