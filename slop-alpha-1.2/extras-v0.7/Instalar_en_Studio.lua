local parents={ReplicatedStorage=game.ReplicatedStorage,ServerScriptService=game.ServerScriptService,StarterPlayerScripts=game.StarterPlayer.StarterPlayerScripts}
local function add(p,c,n,src) local par=parents[p] if par:FindFirstChild(n) then warn("[Extras] ya existe "..p.."."..n..": no se toca") return end local s=Instance.new(c) s.Name=n s.Source=src s.Parent=par print("[Extras] añadido "..p.."."..n.." ("..#src.." bytes)") end
add("ReplicatedStorage","ModuleScript","ExtrasConfig",[===[-- ModuleScript: ReplicatedStorage/ExtrasConfig  (extras v0.7 para Slop ALPHA 1.2)
-- Música por zona, premio diario, códigos y guía de inicio. Son scripts NUEVOS que se suman al juego sin tocar
-- ninguno de los que ya había (Config, GameServer, ClientUI...). Todo lo que se puede cambiar está aquí.

local ExtrasConfig = {}

-- ===================== 🎵 MÚSICA AMBIENTAL =====================
-- Una canción por zona del mapa (Config.Map.Areas) y por zona del pasillo (Config.Biomes), y otra para la noche.
-- Al cambiar de zona la música pasa de una a otra con un fundido. Para cambiar una canción, pon otro número
-- (Studio: Toolbox > Audio > Music). id = 0 = esa zona sin música. vol = volumen de esa pista (0-1).
-- Los ids son de la biblioteca de música con licencia que Roblox ofrece gratis a todos los juegos.
ExtrasConfig.Musica = {
	Volume = 0.35,        -- volumen general
	FadeTime = 2.5,       -- segundos del fundido entre pistas
	NightVolume = 0.75,   -- la pista de noche suena un poco más baja
	CinematicDuck = 0.25, -- durante las cinemáticas (Lighting atributo "Cinematica") baja a este nivel
	Tracks = {
		-- Zonas del mapa
		Lobby         = { id = 1840777062, vol = 0.9 }, -- "Wonderment": alegre, de bienvenida
		Mercado       = { id = 1840794448, vol = 0.8 }, -- "Hip Sway": animada, de tienda
		Entrenamiento = { id = 1840891751, vol = 0.9 }, -- "Rise Above": energía para entrenar
		Granjas       = { id = 1836658876, vol = 0.8 }, -- "Floating On Air": tranquila
		Noche         = { id = 1840892201, vol = 0.8 }, -- "Unwind Your Mind": lobby y granjas de noche
		-- Zonas del pasillo
		Prado         = { id = 1836674595, vol = 0.9 }, -- "Magical Scene"
		Selva         = { id = 1839081942, vol = 0.8 }, -- "Jungle Dub"
		Desierto      = { id = 1836549181, vol = 0.9 }, -- "Beyond The Ganges"
		Tundra        = { id = 1843471292, vol = 0.9 }, -- "Winter Longing"
		Volcan        = { id = 1840418714, vol = 0.8 }, -- "Dark Ambition"
	},
}

-- ===================== 🎁 PREMIO DIARIO =====================
-- Un premio al día (se renueva a las 00:00 UTC). Días seguidos = racha; si te saltas uno vuelve al día 1.
-- Monedas = coins × (1 + PorNivel × (nivel de jugador - 1)), para que sirva igual al principio que al final.
ExtrasConfig.Diario = {
	PorNivel = 0.15,
	Dias = {
		{ coins = 150 },
		{ coins = 250 },
		{ coins = 400 },
		{ coins = 600 },
		{ coins = 900 },
		{ coins = 1300 },
		{ coins = 2500 }, -- día 7: el gordo
	},
}

-- ===================== 🎟️ CÓDIGOS =====================
-- Cada jugador puede usar cada código una vez. Escríbelos aquí en mayúsculas.
-- coins: monedas · expires: os.time() en que caduca (nil = nunca)
ExtrasConfig.Codigos = {
	LANZAMIENTO = { coins = 1000 },
	SLOP        = { coins = 500 },
	ALPHA12     = { coins = 750 },
}

-- ===================== 🧭 GUÍA DE INICIO =====================
-- Para quien entra por primera vez: ir a entrenar, entrenar unas veces y lanzarse por el pasillo.
ExtrasConfig.Tutorial = {
	RewardCoins = 300,
	TrainGoal = 15,
}

return ExtrasConfig
]===])
add("ServerScriptService","Script","Extras",[===[-- Script: ServerScriptService/Extras  (extras v0.7 para Slop ALPHA 1.2)
-- Premio diario, códigos, guía de inicio y ajuste de música. Script NUEVO: no modifica ningún script existente.
--   · Usa el mismo DataManager que GameServer (require devuelve la misma tabla), así lo que guarda aquí
--     (data.Extras y las monedas) se guarda con el resto de tus datos.
--   · Las monedas se suman a data.Coins; el contador del HUD se pone al día con el siguiente envío de GameServer.
--   · Los avisos salen por Remotes.Notify (el toast que ya enseña ClientUI) y por la interfaz de ExtrasCliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local X = require(ReplicatedStorage:WaitForChild("ExtrasConfig"))
local DataManager = require(ServerScriptService:WaitForChild("DataManager"))

-- ===================== REMOTES (carpeta propia, no toca Remotes) =====================
local folder = Instance.new("Folder")
folder.Name = "ExtrasRemotes"
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = folder
	return r
end
local EstadoFunc = remote("RemoteFunction", "Estado")       -- () -> estado
local EstadoEvent = remote("RemoteEvent", "EstadoCambia")   -- servidor -> cliente cuando cambia
local DiarioFunc = remote("RemoteFunction", "Diario")       -- () -> { ok, day, coins } | { ok = false, msg }
local CodigoFunc = remote("RemoteFunction", "Codigo")       -- (texto) -> { ok, msg }
local TutorialFunc = remote("RemoteFunction", "Tutorial")   -- () -> { ok, coins }
local AjusteEvent = remote("RemoteEvent", "Ajuste")         -- ("music", bool)
folder.Parent = ReplicatedStorage

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
local Notify = Remotes and Remotes:WaitForChild("Notify", 30)
local function notify(player, msg)
	if Notify then
		Notify:FireClient(player, msg)
	end
end

local function abbrev(n)
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
	local i = 1
	while math.abs(n) >= 1000 and i < #suffixes do
		n /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(math.floor(n))
	end
	return string.format("%.2f%s", n, suffixes[i])
end

-- ===================== DATOS =====================
local function extras(data)
	local e = data.Extras
	if type(e) ~= "table" then
		e = {}
		data.Extras = e
	end
	if type(e.daily) ~= "table" then
		e.daily = { day = 0, streak = 0 }
	end
	if type(e.codes) ~= "table" then
		e.codes = {}
	end
	if e.music == nil then
		e.music = true
	end
	if e.tutorial == nil then
		-- Quien ya se había lanzado antes no tiene que hacer la guía
		e.tutorial = (data.TotalThrows or 0) > 0
	end
	return e
end

local function today()
	return math.floor(os.time() / 86400) -- días desde 1970 (UTC)
end
local function dailyReady(e)
	return (e.daily.day or 0) < today()
end
local function nextDailyIndex(e)
	local streak = e.daily.streak or 0
	if (e.daily.day or 0) < today() - 1 then
		streak = 0
	end
	if (e.daily.day or 0) >= today() then
		streak -= 1
	end
	return (math.max(streak, 0) % #X.Diario.Dias) + 1
end
local function dailyCoins(data, index)
	local lvl = math.max(1, tonumber(data.Level) or 1)
	return math.floor(X.Diario.Dias[index].coins * (1 + X.Diario.PorNivel * (lvl - 1)))
end

local function estado(player)
	local data = DataManager.Get(player)
	if not data then
		return nil
	end
	local e = extras(data)
	local index = nextDailyIndex(e)
	local coins = {}
	for i = 1, #X.Diario.Dias do
		coins[i] = dailyCoins(data, i)
	end
	return {
		DailyReady = dailyReady(e),
		DailyNext = index,
		DailyCoins = coins,
		Tutorial = e.tutorial,
		Music = e.music,
		Stats = (data.Fuerza or 0) + (data.Agilidad or 0) + (data.Dureza or 0),
		Throws = data.TotalThrows or 0,
	}
end

-- Envía el estado solo cuando cambia algo de lo que enseña la interfaz (entrenar cambia Stats a menudo:
-- solo se manda mientras la guía está abierta)
local lastKey = {}
local function pushEstado(player, force)
	local s = estado(player)
	if not s then
		return
	end
	local key = table.concat({ tostring(s.DailyReady), s.DailyNext, tostring(s.Tutorial), tostring(s.Music),
		s.Tutorial and 0 or math.min(s.Stats, X.Tutorial.TrainGoal), s.Tutorial and 0 or s.Throws }, "|")
	if force or lastKey[player] ~= key then
		lastKey[player] = key
		EstadoEvent:FireClient(player, s)
	end
end

task.spawn(function()
	while true do
		task.wait(1)
		for _, p in ipairs(Players:GetPlayers()) do
			task.spawn(pushEstado, p, false)
		end
	end
end)
Players.PlayerRemoving:Connect(function(player)
	lastKey[player] = nil
end)

EstadoFunc.OnServerInvoke = function(player)
	-- Espera un poco a que DataManager cargue los datos
	local t0 = os.clock()
	while not DataManager.Get(player) and os.clock() - t0 < 20 and player.Parent do
		task.wait(0.25)
	end
	return estado(player)
end

-- ===================== PREMIO DIARIO =====================
local busy = {}
DiarioFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data then
		return { ok = false, msg = "Tus datos aún se están cargando" }
	end
	local e = extras(data)
	if busy[player] or not dailyReady(e) then
		return { ok = false, msg = "Ya has recogido el premio de hoy. ¡Vuelve mañana!" }
	end
	busy[player] = true
	local index = nextDailyIndex(e)
	local coins = dailyCoins(data, index)
	data.Coins = (data.Coins or 0) + coins
	e.daily.day = today()
	e.daily.streak = index
	busy[player] = nil
	pushEstado(player, true)
	notify(player, string.format("🎁 Premio diario (día %d): +%s monedas", index, abbrev(coins)))
	return { ok = true, day = index, coins = coins }
end

-- ===================== CÓDIGOS =====================
-- El texto solo se compara con ExtrasConfig.Codigos; nadie más lo ve, así que no pasa por el filtro de chat.
local lastCode = {}
CodigoFunc.OnServerInvoke = function(player, code)
	local data = DataManager.Get(player)
	if not data or typeof(code) ~= "string" or #code > 40 then
		return { ok = false, msg = "Código no válido" }
	end
	if os.clock() - (lastCode[player] or 0) < 2 then
		return { ok = false, msg = "Espera un momento" }
	end
	lastCode[player] = os.clock()
	code = string.upper((string.gsub(code, "%s", "")))
	local def = X.Codigos[code]
	if not def or (def.expires and os.time() > def.expires) then
		return { ok = false, msg = "Ese código no existe o ha caducado" }
	end
	local e = extras(data)
	if e.codes[code] then
		return { ok = false, msg = "Ya has usado este código" }
	end
	e.codes[code] = true
	local coins = def.coins or 0
	data.Coins = (data.Coins or 0) + coins
	notify(player, "🎟️ Código canjeado: +" .. abbrev(coins) .. " monedas")
	return { ok = true, msg = "¡Código canjeado! +" .. abbrev(coins) .. " monedas" }
end

-- ===================== GUÍA DE INICIO =====================
TutorialFunc.OnServerInvoke = function(player)
	local data = DataManager.Get(player)
	if not data then
		return { ok = false }
	end
	local e = extras(data)
	if e.tutorial then
		return { ok = false }
	end
	e.tutorial = true
	local coins = 0
	if (data.TotalThrows or 0) > 0 then -- el premio solo si de verdad se ha lanzado (no al saltarla)
		coins = X.Tutorial.RewardCoins
		data.Coins = (data.Coins or 0) + coins
	end
	pushEstado(player, true)
	return { ok = true, coins = coins }
end

-- ===================== AJUSTES =====================
AjusteEvent.OnServerEvent:Connect(function(player, key, value)
	local data = DataManager.Get(player)
	if data and key == "music" and typeof(value) == "boolean" then
		extras(data).music = value
	end
end)

Players.PlayerRemoving:Connect(function(player)
	busy[player] = nil
	lastCode[player] = nil
end)
]===])
add("StarterPlayerScripts","LocalScript","Musica",[===[-- LocalScript: StarterPlayer/StarterPlayerScripts/Musica  (extras v0.7 para Slop ALPHA 1.2)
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
]===])
add("StarterPlayerScripts","LocalScript","ExtrasCliente",[===[-- LocalScript: StarterPlayer/StarterPlayerScripts/ExtrasCliente  (extras v0.7 para Slop ALPHA 1.2)
-- Interfaz de los extras, en su propia ScreenGui ("Extras") para no tocar la de ClientUI:
--   · 3 botones redondos: 🎁 premio diario (con punto rojo si está sin recoger), 🎟️ códigos y 🎵 música sí/no.
--   · Ventana del premio diario (7 días) y ventana de códigos.
--   · Guía de inicio para quien entra por primera vez, con una flecha de luz hasta el sitio:
--       1) ir a la Zona de Entrenamiento  2) entrenar  3) lanzarse por el pasillo. Se puede saltar.
-- Mismo estilo que el juego: FredokaOne, paneles oscuros con borde de color.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local X = require(ReplicatedStorage:WaitForChild("ExtrasConfig"))
local R = ReplicatedStorage:WaitForChild("ExtrasRemotes")

local player = Players.LocalPlayer
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local Theme = {
	Panel = rgb(22, 24, 46),
	PanelSoft = rgb(34, 38, 68),
	Outline = rgb(10, 10, 25),
	Gold = rgb(255, 204, 51),
	Muted = rgb(170, 175, 210),
	Green = rgb(60, 220, 120),
	Red = rgb(255, 80, 90),
	White = rgb(255, 255, 255),
	Font = Enum.Font.FredokaOne,
	Body = Enum.Font.GothamBold,
}
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function corner(p, r)
	return make("UICorner", { CornerRadius = UDim.new(0, r) }, p)
end
local function stroke(p, c, t)
	return make("UIStroke", { Color = c, Thickness = t, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
end
local function label(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = Theme.Font, TextScaled = true, TextColor3 = Theme.White,
		TextStrokeTransparency = 0, TextStrokeColor3 = Theme.Outline }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end
local function button(text, color, props, parent)
	local b = make("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = color }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	corner(b, 12)
	stroke(b, Theme.Outline, 3)
	local l = label({ Text = text, Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5) }, b)
	return b, l
end
local function abbrev(n)
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
	local i = 1
	while math.abs(n) >= 1000 and i < #suffixes do
		n /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(math.floor(n))
	end
	return string.format("%.2f%s", n, suffixes[i])
end

local gui = make("ScreenGui", { Name = "Extras", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 3 }, player:WaitForChild("PlayerGui"))
local scalers = {}
local function scaled(f)
	table.insert(scalers, make("UIScale", {}, f))
	return f
end
local function updateScale()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = cam.ViewportSize
	local s = math.clamp(math.min(v.X / 1280, v.Y / 720), touch and 0.62 or 0.55, 1.25)
	for _, sc in ipairs(scalers) do
		sc.Scale = s
	end
end

local state = nil

-- =====================================================================
-- BOTONES (columna pequeña a la derecha, debajo del centro)
-- =====================================================================
local bar = scaled(make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0.72, 0),
	Size = UDim2.fromOffset(3 * 56 + 2 * 8, 56), BackgroundTransparency = 1 }, gui))
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, bar)
local function roundButton(icon, a, order)
	local b = make("TextButton", { Text = "", AutoButtonColor = true, Size = UDim2.fromOffset(56, 56), BackgroundColor3 = a,
		LayoutOrder = order }, bar)
	corner(b, 28)
	stroke(b, Theme.Outline, 3)
	local l = label({ Text = icon, TextStrokeTransparency = 1, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.19, 0.19) }, b)
	return b, l
end
local dailyBtn = roundButton("🎁", rgb(255, 90, 150), 1)
local codesBtn = roundButton("🎟️", rgb(90, 140, 255), 2)
local musicBtn, musicIcon = roundButton("🎵", rgb(60, 200, 140), 3)
local dot = make("Frame", { Size = UDim2.fromOffset(20, 20), Position = UDim2.new(1, -16, 0, -4), BackgroundColor3 = Theme.Red,
	Visible = false, ZIndex = 3 }, dailyBtn)
corner(dot, 10)
stroke(dot, Theme.White, 2)
label({ Text = "!", Size = UDim2.fromScale(1, 1), ZIndex = 4 }, dot)

-- =====================================================================
-- VENTANAS
-- =====================================================================
local windows = {}
local openName = nil
local function window(name, title, color, height)
	local w = scaled(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(600, height), BackgroundColor3 = Theme.Panel, Visible = false, ZIndex = 20 }, gui))
	corner(w, 20)
	stroke(w, color, 4)
	label({ Text = title, Size = UDim2.new(1, -90, 0, 40), Position = UDim2.fromOffset(20, 12), ZIndex = 21,
		TextXAlignment = Enum.TextXAlignment.Left }, w)
	local close = button("X", Theme.Red, { Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -54, 0, 10), ZIndex = 21 }, w)
	close.Activated:Connect(function()
		w.Visible = false
		openName = nil
	end)
	local body = make("Frame", { Size = UDim2.new(1, -40, 1, -74), Position = UDim2.fromOffset(20, 62), BackgroundTransparency = 1,
		ZIndex = 21 }, w)
	windows[name] = w
	return body
end
local function open(name)
	for n, w in pairs(windows) do
		w.Visible = (n == name) and not w.Visible
	end
	openName = windows[name] and windows[name].Visible and name or nil
end

local toastLabel = scaled(label({ Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120),
	Size = UDim2.fromOffset(520, 40), Visible = false, ZIndex = 40 }, gui))
local toastId = 0
local function toast(msg, color)
	toastId += 1
	local my = toastId
	toastLabel.Text = msg
	toastLabel.TextColor3 = color or Theme.Gold
	toastLabel.Visible = true
	task.delay(2.6, function()
		if toastId == my then
			toastLabel.Visible = false
		end
	end)
end

-- ---------- PREMIO DIARIO ----------
local dailyBody = window("Diario", "🎁 Premio diario", Theme.Gold, 330)
local streakText = label({ Text = "", Font = Theme.Body, Size = UDim2.new(1, 0, 0, 22), ZIndex = 22,
	TextXAlignment = Enum.TextXAlignment.Left }, dailyBody)
local row = make("Frame", { Size = UDim2.new(1, 0, 0, 130), Position = UDim2.fromOffset(0, 32), BackgroundTransparency = 1, ZIndex = 22 }, dailyBody)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
	HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, row)
local cards = {}
for i = 1, #X.Diario.Dias do
	local c = make("Frame", { Size = UDim2.fromOffset(70, 126), BackgroundColor3 = Theme.PanelSoft, LayoutOrder = i, ZIndex = 22 }, row)
	corner(c, 12)
	local st = stroke(c, Theme.Outline, 3)
	label({ Text = "Día " .. i, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 6), ZIndex = 23 }, c)
	label({ Text = i == #X.Diario.Dias and "💰💰" or "💰", TextStrokeTransparency = 1, Size = UDim2.new(1, -8, 0, 34),
		Position = UDim2.fromOffset(4, 30), ZIndex = 23 }, c)
	local amount = label({ Text = "", Font = Theme.Body, TextColor3 = Theme.Gold, Size = UDim2.new(1, -8, 0, 18),
		Position = UDim2.fromOffset(4, 70), ZIndex = 23 }, c)
	local check = label({ Text = "✅", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 96), Visible = false, ZIndex = 23 }, c)
	cards[i] = { frame = c, stroke = st, amount = amount, check = check }
end
local claimBtn, claimLabel = button("🎁 ¡Recoger!", Theme.Green, { Size = UDim2.fromOffset(240, 52),
	Position = UDim2.new(0.5, -120, 1, -78), ZIndex = 22 }, dailyBody)
label({ Text = "Entra cada día para no perder la racha. Se renueva a medianoche (hora UTC).", Font = Theme.Body,
	TextColor3 = Theme.Muted, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 1, -18), ZIndex = 22 }, dailyBody)

local function renderDaily()
	if not state then
		return
	end
	local today = state.DailyNext
	for i, c in ipairs(cards) do
		c.amount.Text = abbrev(state.DailyCoins and state.DailyCoins[i] or X.Diario.Dias[i].coins)
		local done = i < today or (i == today and not state.DailyReady)
		c.check.Visible = done
		c.frame.BackgroundColor3 = done and rgb(40, 90, 70) or Theme.PanelSoft
		c.stroke.Color = (i == today) and Theme.Gold or Theme.Outline
	end
	if state.DailyReady then
		streakText.Text = string.format("🔥 Toca el día %d de %d", today, #cards)
		claimLabel.Text = "🎁 ¡Recoger!"
		claimBtn.BackgroundColor3 = Theme.Green
	else
		streakText.Text = string.format("🔥 Racha: %d día%s. ¡Vuelve mañana!", today, today == 1 and "" or "s")
		claimLabel.Text = "✅ Recogido hoy"
		claimBtn.BackgroundColor3 = rgb(90, 90, 110)
	end
	dot.Visible = state.DailyReady == true
end

local claiming = false
claimBtn.Activated:Connect(function()
	if claiming or not (state and state.DailyReady) then
		return
	end
	claiming = true
	local ok, res = pcall(function()
		return R.Diario:InvokeServer()
	end)
	if ok and res and res.ok then
		toast("🎁 ¡Premio del día " .. res.day .. "! +" .. abbrev(res.coins) .. " monedas", Theme.Gold)
	else
		toast("⚠️ " .. ((ok and res and res.msg) or "No se pudo recoger"), Theme.Red)
	end
	claiming = false
end)

-- ---------- CÓDIGOS ----------
local codesBody = window("Codigos", "🎟️ Códigos", rgb(90, 140, 255), 300)
label({ Text = "¿Tienes un código? Escríbelo aquí", Size = UDim2.new(1, 0, 0, 28), ZIndex = 22 }, codesBody)
label({ Text = "Los códigos nuevos se anuncian en la descripción del juego.", Font = Theme.Body, TextColor3 = Theme.Muted,
	Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 32), ZIndex = 22 }, codesBody)
local box = make("TextBox", { Text = "", PlaceholderText = "CÓDIGO", ClearTextOnFocus = false, Font = Theme.Font, TextScaled = true,
	TextColor3 = Theme.White, PlaceholderColor3 = Theme.Muted, BackgroundColor3 = Theme.PanelSoft, ZIndex = 22,
	Size = UDim2.new(0.8, 0, 0, 56), Position = UDim2.new(0.1, 0, 0, 64) }, codesBody)
corner(box, 12)
stroke(box, rgb(90, 140, 255), 3)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10),
	PaddingRight = UDim.new(0, 10) }, box)
local redeemBtn = button("🎟️ Canjear", rgb(90, 140, 255), { Size = UDim2.fromOffset(220, 52), Position = UDim2.new(0.5, -110, 0, 140),
	ZIndex = 22 }, codesBody)
local redeeming = false
redeemBtn.Activated:Connect(function()
	if redeeming or box.Text == "" then
		return
	end
	redeeming = true
	local ok, res = pcall(function()
		return R.Codigo:InvokeServer(box.Text)
	end)
	if ok and res and res.ok then
		box.Text = ""
		toast("🎉 " .. res.msg, Theme.Green)
	else
		toast("⚠️ " .. ((ok and res and res.msg) or "No se pudo canjear"), Theme.Red)
	end
	redeeming = false
end)

-- ---------- MÚSICA ----------
local musicOn = true
local function paintMusic()
	SoundService:SetAttribute("MusicaOn", musicOn)
	musicIcon.Text = musicOn and "🎵" or "🔇"
	musicBtn.BackgroundColor3 = musicOn and rgb(60, 200, 140) or rgb(90, 90, 110)
end
musicBtn.Activated:Connect(function()
	musicOn = not musicOn
	paintMusic()
	R.Ajuste:FireServer("music", musicOn)
	toast(musicOn and "🎵 Música activada" or "🔇 Música desactivada", Theme.Muted)
end)
paintMusic()

dailyBtn.Activated:Connect(function()
	open("Diario")
end)
codesBtn.Activated:Connect(function()
	open("Codigos")
end)

-- =====================================================================
-- GUÍA DE INICIO
-- =====================================================================
local tutGui = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(460, 74),
	BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.08, Visible = false, ZIndex = 15 }, gui)
scaled(tutGui)
corner(tutGui, 16)
stroke(tutGui, Theme.Gold, 3)
local tutStep = label({ Text = "", Font = Theme.Body, TextColor3 = Theme.Gold, Size = UDim2.fromOffset(90, 16), Position = UDim2.fromOffset(14, 6),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16 }, tutGui)
local tutTitle = label({ Text = "", Size = UDim2.new(1, -130, 0, 28), Position = UDim2.fromOffset(14, 22),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16 }, tutGui)
local tutSub = label({ Text = "", Font = Theme.Body, TextColor3 = Theme.Muted, Size = UDim2.new(1, -130, 0, 16), Position = UDim2.fromOffset(14, 52),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16 }, tutGui)
local skipBtn = button("Saltar", rgb(70, 70, 90), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(92, 40), ZIndex = 16 }, tutGui)

-- Flecha de luz (Beam) del personaje al objetivo + "⬇️ ¡Aquí!"
local marker = make("Part", { Name = "GuiaObjetivo", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
	Transparency = 1, Size = Vector3.new(1, 1, 1) })
local markerAtt = make("Attachment", {}, marker)
local bb = make("BillboardGui", { Size = UDim2.fromOffset(150, 60), StudsOffset = Vector3.new(0, 6, 0), AlwaysOnTop = true }, marker)
label({ Text = "⬇️ ¡Aquí!", TextColor3 = rgb(255, 220, 60), Size = UDim2.fromScale(1, 1) }, bb)
local beam = make("Beam", { Attachment1 = markerAtt, Color = ColorSequence.new(rgb(255, 220, 60)), LightEmission = 1, FaceCamera = true,
	Width0 = 1.2, Width1 = 1.2, Segments = 20,
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 0.6) }) })

local function setTarget(pos)
	if not pos then
		marker.Parent = nil
		beam.Parent = nil
		return
	end
	marker.Position = Vector3.new(pos.X, 2, pos.Z)
	marker.Parent = workspace
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local att = root:FindFirstChild("GuiaAtt") or make("Attachment", { Name = "GuiaAtt" }, root)
		beam.Attachment0 = att
		beam.Parent = marker
	end
end

local function inTrainingZone()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	for _, z in pairs(Config.Zones) do
		local d = root.Position - z.center
		if math.abs(d.X) <= z.size.X / 2 and math.abs(d.Z) <= z.size.Z / 2 then
			return true
		end
	end
	return false
end

local P = Config.Pasillo
local STEPS = {
	{ title = "🏋️ Ve a la Zona de Entrenamiento", sub = "Sigue la flecha de luz",
		target = Config.Zones.Fuerza.center,
		done = function(s) return s.Stats > 0 or inTrainingZone() end },
	{ title = touch and "👆 Toca la pantalla para entrenar" or "🖱️ Haz clic para entrenar", sub = "Más Fuerza = te lanzas más lejos",
		progress = true,
		done = function(s) return s.Stats >= X.Tutorial.TrainGoal end },
	{ title = "🚀 ¡Ve al borde del pasillo y lánzate!", sub = "Pisa el borde brillante y para la barra lo más arriba posible",
		target = P and Vector3.new(P.CentroX, 0, P.InicioZ + 6) or nil,
		done = function(s) return s.Throws > 0 end },
}

local finished = false
local currentStep = 0
local function finish(skipped)
	if finished then
		return
	end
	finished = true
	tutGui.Visible = false
	setTarget(nil)
	local ok, res = pcall(function()
		return R.Tutorial:InvokeServer()
	end)
	if not skipped and ok and res and res.ok and res.coins > 0 then
		toast("🎉 ¡Guía completada! +" .. abbrev(res.coins) .. " monedas", Theme.Gold)
	end
end
skipBtn.Activated:Connect(function()
	finish(true)
end)

local function refreshTutorial()
	if finished or not state then
		return
	end
	if state.Tutorial then
		finished = true
		tutGui.Visible = false
		setTarget(nil)
		return
	end
	local step
	for i, s in ipairs(STEPS) do
		if not s.done(state) then
			step = i
			break
		end
	end
	if not step then
		finish(false)
		return
	end
	tutGui.Visible = not Lighting:GetAttribute("Cinematica")
	if step ~= currentStep then
		currentStep = step
	end
	local def = STEPS[step]
	tutStep.Text = string.format("PASO %d/%d", step, #STEPS)
	local title = def.title
	if def.progress then
		title = string.format("%s  (%d/%d)", title, math.min(math.floor(state.Stats), X.Tutorial.TrainGoal), X.Tutorial.TrainGoal)
	end
	tutTitle.Text = title
	tutSub.Text = def.sub
	setTarget(def.target)
end

-- =====================================================================
-- ESTADO
-- =====================================================================
local autoOpened = false
local function apply(s)
	if not s then
		return
	end
	local first = state == nil
	state = s
	if first then
		musicOn = s.Music ~= false
		paintMusic()
	end
	renderDaily()
	refreshTutorial()
	-- La primera vez que hay premio en esta sesión se abre solo (pero no encima de la guía)
	if s.DailyReady and s.Tutorial and not autoOpened then
		autoOpened = true
		task.delay(3, function()
			if openName == nil and not Lighting:GetAttribute("Cinematica") then
				open("Diario")
			end
		end)
	end
end
R.EstadoCambia.OnClientEvent:Connect(apply)

task.spawn(function()
	while true do
		task.wait(0.5)
		if not finished then
			refreshTutorial() -- el paso 1 depende de dónde estás, no de los datos
		end
	end
end)
player.CharacterAdded:Connect(function()
	task.wait(1)
	refreshTutorial()
end)

while not workspace.CurrentCamera do
	task.wait()
end
updateScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
local ok, s = pcall(function()
	return R.Estado:InvokeServer()
end)
if ok then
	apply(s)
end
]===])
