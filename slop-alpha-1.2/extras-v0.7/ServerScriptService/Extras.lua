-- Script: ServerScriptService/Extras  (extras v0.7 para Slop ALPHA 1.2)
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
