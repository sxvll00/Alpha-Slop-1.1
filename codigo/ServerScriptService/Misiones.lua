-- ModuleScript: ServerScriptService/Misiones  (fase L: misiones diarias)
-- Cada día (UTC) el jugador recibe ExtrasConfig.Misiones.PorDia misiones al azar (la misma tirada para él todo el día).
-- GameServer y Tienda avisan con Misiones.Add(player, id, n) cuando pasa algo; todo se cuenta en el servidor.
-- Se guarda en data.Misiones = { dia, lista = { {id, prog, meta, hecha} }, bonus } (se crea solo: partidas viejas OK).
-- Al completar una misión se pagan sus monedas al momento; con todas hechas, el premio extra.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local X = require(ReplicatedStorage:WaitForChild("ExtrasConfig"))

local Misiones = {}
local ctx = {}
local cambia
local pendiente = {}
local sesion = {} -- fase T: { inicio = os.clock() al entrar, sig = siguiente regalo }

local function today()
	return math.floor(os.time() / 86400)
end

local function def(id)
	for _, d in ipairs(X.Misiones.Lista) do
		if d.id == id then
			return d
		end
	end
end

local function escala(player, coins)
	local lvl = math.max(tonumber(player:GetAttribute("NivelJugador")) or 1, 1)
	return math.floor(coins * (1 + X.Misiones.PorNivel * (lvl - 1)))
end

local function estadoDatos(player, data)
	local m = data.Misiones
	if type(m) ~= "table" or m.dia ~= today() or type(m.lista) ~= "table" then
		local rng = Random.new(today() * 7919 + player.UserId % 1000003)
		local pool = table.clone(X.Misiones.Lista)
		local lista = {}
		for _ = 1, math.min(X.Misiones.PorDia, #pool) do
			local d = table.remove(pool, rng:NextInteger(1, #pool))
			table.insert(lista, { id = d.id, prog = 0, meta = d.meta, hecha = false })
		end
		m = { dia = today(), lista = lista, bonus = false }
		data.Misiones = m
	end
	return m
end

-- =====================================================================
-- 🏆 LOGROS (fase M): metas permanentes de ExtrasConfig.Logros, calculadas con los datos que ya se guardan.
-- =====================================================================
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local lastCheck = {}
-- Apartado 16: tier de rareza por nombre de criatura, calculado una vez (FindPet recorre las 238 especies)
local tierCache = {}
local function tierDe(name)
	local t = tierCache[name]
	if t == nil then
		local def = Formulas.FindPet(name)
		local r = def and Config.Rarities[def.rarity]
		t = r and r.tier or 0
		tierCache[name] = t
	end
	return t
end

local function valorLogro(data, tipo)
	if tipo == "carreras" then
		return data.TotalThrows or 0
	elseif tipo == "zonas" then
		local n = 0
		for _, b in ipairs(Config.Biomes) do
			if (data.BestHeight or 0) >= b.unlock then
				n += 1
			end
		end
		return n
	elseif tipo == "criaturas" then
		return #(data.Pets or {})
	elseif tipo == "rareza" then
		local best = 0
		for _, p in ipairs(data.Pets or {}) do
			local t = tierDe(p.name)
			if t > best then
				best = t
			end
		end
		return best
	elseif tipo == "granjaLlena" then
		local cap = Config.PetFarm.BaseCapacity + (data.FarmLevel or 0) * Config.PetFarm.CapacityPerLevel
		return #(data.FarmPets or {}) >= cap and 1 or 0
	elseif tipo == "granjaMax" then
		return data.FarmLevel or 0
	elseif tipo == "deco" then
		local n = 0
		for _, v in pairs(type(data.DecoGranja) == "table" and data.DecoGranja or {}) do
			if v == true then
				n += 1
			end
		end
		return n
	elseif tipo == "rebirths" then
		return data.Rebirths or 0
	elseif tipo == "nivel" then
		return data.Level or 1
	elseif tipo == "indice" then
		local n = 0
		for _ in pairs(type(data.Indice) == "table" and data.Indice or {}) do
			n += 1
		end
		return n
	end
	return 0
end

-- La llama GameServer en cada push (como mucho una vez cada 2 s por jugador). Paga los logros nuevos dentro de data,
-- antes de que se mande el snapshot, así que no hace falta otro push.
function Misiones.Check(player, data)
	local now = os.clock()
	if lastCheck[player] and now - lastCheck[player] < 2 then
		return
	end
	lastCheck[player] = now
	local ok, err = pcall(function()
		if type(data.Logros) ~= "table" then
			data.Logros = {}
		end
		Misiones.Indice(player, data)
		local nuevos, total = {}, 0
		for _, l in ipairs(X.Logros or {}) do
			if not data.Logros[l.id] and valorLogro(data, l.tipo) >= l.meta then
				data.Logros[l.id] = true
				data.Coins += l.coins
				total += l.coins
				table.insert(nuevos, l)
			end
		end
		if #nuevos > 0 and ctx.notify then
			if #nuevos <= 2 then
				for k, l in ipairs(nuevos) do
					task.delay((k - 1) * 1.5, ctx.notify, player, "🏆 ¡Logro! " .. l.icono .. " " .. l.nombre .. " +" .. l.coins .. " monedas")
					end
			else
				ctx.notify(player, "🏆 ¡" .. #nuevos .. " logros conseguidos! +" .. total .. " monedas (mira 📜)")
			end
			if Misiones._enviar then -- se define más abajo
				Misiones._enviar(player)
			end
		end
	end)
	if not ok then
		warn("[Logros] " .. tostring(err))
	end
end

-- =====================================================================
-- 📖 ÍNDICE DE CRIATURAS (fase R)
-- data.Indice = { [nombre] = true } (especies que has tenido alguna vez)
-- data.IndiceZonas = { [número de zona] = true } (zonas completas ya pagadas)
-- data.IndiceVar = { [id de variante] = { [nombre] = true } } (ALPHA 1.4: Gold, Diamante, Shiny y Evento; se crea solo)
-- =====================================================================
function Misiones.PremioZona(i)
	local cfg = X.Indice or { Base = 1000, Exp = 1.6 }
	return math.floor(cfg.Base * i ^ cfg.Exp / 100 + 0.5) * 100
end

function Misiones.Indice(player, data)
	local primera = type(data.Indice) ~= "table" -- la primera vez se apuntan de golpe las que ya tenía: sin avisos
	if primera then
		data.Indice = {}
	end
	if type(data.IndiceZonas) ~= "table" then
		data.IndiceZonas = {}
	end
	if type(data.IndiceVar) ~= "table" then
		data.IndiceVar = {}
	end
	local nuevas, nuevasVar = 0, 0
	for _, p in ipairs(data.Pets or {}) do
		if type(p) == "table" and type(p.name) == "string" and (p.variant or p.golden) then
			local v = Formulas.OwnedVariant(p).id
			local lista = data.IndiceVar[v]
			if v ~= "Normal" and not (lista and lista[p.name]) and Formulas.FindPet(p.name) then
				if not lista then
					lista = {}
					data.IndiceVar[v] = lista
				end
				lista[p.name] = true
				nuevasVar += 1
			end
		end
		if type(p) == "table" and type(p.name) == "string" and not data.Indice[p.name] and Formulas.FindPet(p.name) then
			data.Indice[p.name] = true
			nuevas += 1
			-- Fase S: aviso de especie nueva (como mucho 3 avisos seguidos)
			if not primera and nuevas <= 3 and ctx.notify then
				task.delay(0.8 * nuevas, ctx.notify, player, "📖 ¡Nueva especie en tu índice! " .. p.name)
			end
		end
	end
	if nuevas + nuevasVar > 0 and Misiones._enviarIndice then
		Misiones._enviarIndice(player)
	end
	if nuevas == 0 then
		return
	end
	for i, b in ipairs(Config.Biomes) do
		if not data.IndiceZonas[tostring(i)] and #b.pets > 0 then
			local todas = true
			for _, pet in ipairs(b.pets) do
				if not data.Indice[pet.name] then
					todas = false
					break
				end
			end
			if todas then
				data.IndiceZonas[tostring(i)] = true
				local c = Misiones.PremioZona(i)
				data.Coins += c
				if ctx.notify then
					ctx.notify(player, "📖 ¡Índice de " .. (b.nombre or ("zona " .. i)) .. " completo! +" .. c .. " monedas")
				end
			end
		end
	end
	if Misiones._enviar then
		Misiones._enviar(player)
	end
end

local function listaLogros(data)
	local out = {}
	local got = type(data.Logros) == "table" and data.Logros or {}
	for _, l in ipairs(X.Logros or {}) do
		table.insert(out, { id = l.id, icono = l.icono, nombre = l.nombre, coins = l.coins, meta = l.meta, tipo = l.tipo,
			prog = math.min(valorLogro(data, l.tipo), l.meta), hecho = got[l.id] == true })
	end
	return out
end

-- Lo que ve el cliente
function Misiones.Estado(player)
	local data = DataManager.Get(player)
	if not data then
		return nil
	end
	local m = estadoDatos(player, data)
	local out = { lista = {}, bonus = m.bonus, bonusCoins = escala(player, X.Misiones.Bonus), resetIn = 86400 - os.time() % 86400,
		logros = listaLogros(data) }
	for _, e in ipairs(m.lista) do
		local d = def(e.id)
		if d then
			table.insert(out.lista, { id = e.id, icono = d.icono, texto = string.format(d.texto, e.meta), prog = math.min(e.prog, e.meta),
				meta = e.meta, hecha = e.hecha, coins = escala(player, d.coins) })
		end
	end
	return out
end

-- Manda el estado al cliente como mucho 2 veces por segundo (entrenar llama a Add en cada clic)
local function enviar(player)
	if pendiente[player] then
		return
	end
	pendiente[player] = true
	task.delay(0.5, function()
		pendiente[player] = nil
		if player.Parent and cambia then
			cambia:FireClient(player, Misiones.Estado(player))
		end
	end)
end

Misiones._enviar = enviar

-- 📖 ALPHA 1.4: lo que ve la ventana del índice. Va por su propio remoto y solo cuando cambia (antes viajaba con las misiones).
function Misiones.EstadoIndice(player)
	local data = DataManager.Get(player)
	if not data then
		return nil
	end
	return { especies = type(data.Indice) == "table" and data.Indice or {}, variantes = type(data.IndiceVar) == "table" and data.IndiceVar or {},
		zonas = type(data.IndiceZonas) == "table" and data.IndiceZonas or {} }
end
local indicePendiente = {}
function Misiones._enviarIndice(player)
	if indicePendiente[player] then
		return
	end
	indicePendiente[player] = true
	task.delay(0.5, function()
		indicePendiente[player] = nil
		if player.Parent and Misiones._indiceE then
			Misiones._indiceE:FireClient(player, Misiones.EstadoIndice(player))
		end
	end)
end

function Misiones.Add(player, id, n)
	local ok, err = pcall(function()
		local data = DataManager.Get(player)
		if not data then
			return
		end
		local m = estadoDatos(player, data)
		local changed, paid = false, false
		for _, e in ipairs(m.lista) do
			if e.id == id and not e.hecha then
				e.prog = math.min(e.meta, e.prog + (n or 1))
				changed = true
				if e.prog >= e.meta then
					e.hecha = true
					local d = def(id)
					local c = escala(player, d.coins)
					data.Coins += c
					paid = true
					if ctx.notify then
						ctx.notify(player, "📜 ¡Misión completada! " .. d.icono .. " +" .. c .. " monedas")
					end
				end
			end
		end
		if not changed then
			return
		end
		local todas = true
		for _, e in ipairs(m.lista) do
			if not e.hecha then
				todas = false
			end
		end
		if todas and not m.bonus then
			m.bonus = true
			local c = escala(player, X.Misiones.Bonus)
			data.Coins += c
			paid = true
			if ctx.notify then
				task.delay(1.5, ctx.notify, player, "🌟 ¡Todas las misiones de hoy! Premio extra +" .. c .. " monedas")
			end
		end
		if paid and ctx.push then
			ctx.push(player)
		end
		enviar(player)
	end)
	if not ok then
		warn("[Misiones] " .. tostring(err))
	end
end

-- c = { push = function(player), notify = function(player, msg), makeRemote = function(class, name) }
function Misiones.Init(c)
	ctx = c
	cambia = c.makeRemote("RemoteEvent", "MisionesCambia")
	Misiones._indiceE = c.makeRemote("RemoteEvent", "IndiceCambia")
	local ultimoIndice = setmetatable({}, { __mode = "k" })
	c.makeRemote("RemoteFunction", "IndiceEstado").OnServerInvoke = function(player)
		local u = ultimoIndice[player]
		if u and os.clock() - u.t < 0.3 then
			return u.s
		end
		local s = Misiones.EstadoIndice(player)
		ultimoIndice[player] = { t = os.clock(), s = s }
		return s
	end
	local f = c.makeRemote("RemoteFunction", "MisionesEstado")
	local ultimoEstado = {}
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		ultimoEstado[p] = nil
	end)
	f.OnServerInvoke = function(player)
		-- Apartado 16: como mucho un estado nuevo cada 0,3 s por jugador
		local c = ultimoEstado[player]
		if c and os.clock() - c.t < 0.3 then
			return c.s
		end
		local s = Misiones.Estado(player)
		ultimoEstado[player] = { t = os.clock(), s = s }
		return s
	end
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		pendiente[p] = nil
		lastCheck[p] = nil
		sesion[p] = nil
	end)

	-- 🎁 Regalos por tiempo jugado (fase T). El reloj lo lleva el servidor; el cliente solo pregunta y pide recoger.
	local rf = c.makeRemote("RemoteFunction", "RegaloTiempo")
	rf.OnServerInvoke = function(player, accion)
		local s = sesion[player]
		if not s then
			s = { inicio = os.clock(), sig = 1 }
			sesion[player] = s
		end
		local lista = X.RegalosTiempo or {}
		local function estado()
			local r = lista[s.sig]
			if not r then
				return { fin = true, total = #lista }
			end
			return { sig = s.sig, total = #lista, faltan = math.max(0, math.ceil(r.min * 60 - (os.clock() - s.inicio))),
				coins = escala(player, r.coins) }
		end
		if accion == "recoger" then
			local r = lista[s.sig]
			local data = DataManager.Get(player)
			if r and data and os.clock() - s.inicio >= r.min * 60 then
				local coins = escala(player, r.coins)
				s.sig += 1
				data.Coins += coins
				if ctx.push then
					ctx.push(player)
				end
				if ctx.notify then
					ctx.notify(player, "🎁 ¡Regalo por jugar! +" .. coins .. " monedas")
				end
			end
		end
		return estado()
	end
	game:GetService("Players").PlayerAdded:Connect(function(p)
		sesion[p] = { inicio = os.clock(), sig = 1 }
	end)
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		sesion[p] = sesion[p] or { inicio = os.clock(), sig = 1 }
	end
end

return Misiones
