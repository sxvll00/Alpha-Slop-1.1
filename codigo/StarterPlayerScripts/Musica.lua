-- LocalScript: StarterPlayer/StarterPlayerScripts/Musica  (v0.7)
-- Música ambiental según dónde estés: una pista por zona de la granja (Lobby, Mercado, Entrenamiento, Granjas),
-- otra para la granja de noche y una por isla de bioma (Desierto, Tundra, Volcán, Cosmos).
--   · Las pistas y volúmenes están en Config.Musica (cambia los ids allí, sin tocar este script).
--   · Al cambiar de zona, la pista vieja se apaga y la nueva sube a la vez (fundido de Config.Musica.FadeTime s).
--   · Si vuelves a una zona, su pista sigue por donde iba (se pausa en vez de pararse).
--   · Durante la cinemática de lanzamiento (Lighting atributo "Cinematica") la música baja.
--   · Ajustes ⚙️: ClientUI pone SoundService atributo "MusicaOn" = false para apagarla.
-- Todo es local: cada jugador oye la música de donde está él, sin gastar red.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local M = Config.Musica

local player = Players.LocalPlayer

local group = Instance.new("SoundGroup")
group.Name = "Musica"
group.Volume = 1
group.Parent = SoundService

local sounds = {} -- [clave] = Sound (se crean la primera vez que hacen falta)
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

-- ¿Qué pista toca aquí?
local current = nil
local function pickTrack()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return current
	end
	local mundo = Formulas.MundoAt(root.Position)
	if mundo then
		return mundo
	end
	local area = Formulas.AreaAt(root.Position)
	if not area then
		return current or "Lobby" -- fuera de la valla (caminos, bordes): seguimos con lo que sonaba
	end
	local clock = Lighting.ClockTime
	local night = clock < 6 or clock >= 19.5
	if night and (area == "Lobby" or area == "Granjas") and M.Tracks.Noche and M.Tracks.Noche.id ~= 0 then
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

-- Fundidos: cada pista va hacia su volumen objetivo a la velocidad de FadeTime
RunService.Heartbeat:Connect(function(dt)
	local enabled = SoundService:GetAttribute("MusicaOn") ~= false
	local master = enabled and M.Volume or 0
	if Lighting:GetAttribute("Cinematica") then
		master *= M.CinematicDuck
	end
	local cur = current and soundFor(current)
	local step = dt / math.max(M.FadeTime, 0.05)
	for key, s in pairs(sounds) do
		if s then
			local target = 0
			if s == cur then
				target = master * (M.Tracks[key].vol or 1)
				if key == "Noche" then
					target *= M.NightVolume
				end
			end
			local maxVol = math.max(master, 0.01)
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
				s:Pause() -- se queda donde iba para cuando vuelvas
			end
		end
	end
end)
