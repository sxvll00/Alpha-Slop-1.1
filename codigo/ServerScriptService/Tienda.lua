-- ModuleScript: ServerScriptService/Tienda (fase 3)
-- Tienda de boosts y huevos exclusivos (monedas), huevos de evento con fichas del lobby,
-- productos de Robux (ProcessReceipt) y trades de criaturas entre jugadores.
-- Lo inicia GameServer con Tienda.Init(ctx). Todo se valida aquí: el cliente solo pide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local T = Config.Tienda

local Tienda = {}
local ctx
local rng = Random.new()
local STUDIO = RunService:IsStudio()
local TiendaFunc, TiendaEvent, TradeFunc, TradeEvent
local petPublic -- (más abajo, en TRADES)

local function now()
	return workspace:GetServerTimeNow()
end

local function findIn(list, key, value)
	for _, x in ipairs(list) do
		if x[key] == value then
			return x
		end
	end
	return nil
end

-- =====================================================================
-- PRECIOS Y BOOSTS
-- =====================================================================
-- 🔥 Fase W: oferta del día. Cada día (UTC) un boost o huevo de la tienda cuesta un 40 % menos, igual para todos.
local OFERTA_DESCUENTO = 0.4
function Tienda.OfertaHoy()
	local lista = {}
	for _, b in ipairs(T.Boosts) do
		table.insert(lista, b)
	end
	for _, h in ipairs(T.Huevos) do
		table.insert(lista, h)
	end
	if #lista == 0 then
		return nil
	end
	local dia = math.floor(os.time() / 86400)
	return lista[(dia * 7 + 3) % #lista + 1]
end

-- Precio cotizado: el que ve el jugador (tienda e incubadoras) queda apuntado 120 s y es EXACTAMENTE el que se cobra.
-- Una sola fuente: Tienda.Price calcula, quotes guarda lo mostrado. El cliente solo dice qué precio vio;
-- el servidor solo acepta precios que él mismo cotizó a ese jugador.
local quotes = {} -- [player] = { [itemId] = { [precio] = caduca } }
local QUOTE_SEG = 120
local function quote(player, id, price)
	quotes[player] = quotes[player] or {}
	local q = quotes[player][id] or {}
	local t = os.clock()
	for p, exp in pairs(q) do
		if exp < t then
			q[p] = nil
		end
	end
	q[price] = t + QUOTE_SEG
	quotes[player][id] = q
	return price
end
local function quotedPrice(player, id, shown, current)
	if typeof(shown) ~= "number" then
		return current -- cliente antiguo: precio actual
	end
	local q = quotes[player] and quotes[player][id]
	if shown == current or (q and q[shown] and q[shown] >= os.clock()) then
		return shown
	end
	return nil
end
game:GetService("Players").PlayerRemoving:Connect(function(p)
	quotes[p] = nil
end)

-- 🥚 Apertura en curso: mientras dura la escena del huevo no puedes lanzarte ni abrir otro (lo comprueba GameServer)
local lastEgg = {}
local function abriendo(player)
	return (player:GetAttribute("AbriendoHuevoHasta") or 0) > workspace:GetServerTimeNow()
end
-- Las incubadoras del mapa son la tienda de huevos: hay que estar cerca de la del huevo
local function cercaIncubadora(player, eggId)
	if not T.HuevosSoloEnIncubadora then
		return true -- ALPHA 1.4: también se compran desde la ventana de la tienda
	end
	local map = workspace:FindFirstChild("Map")
	local inc = map and map:FindFirstChild("Incubadora_" .. tostring(eggId), true)
	if not inc then
		return true -- si el mapa no tiene incubadoras, no se bloquea nada
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - inc:GetPivot().Position).Magnitude <= 28
end

function Tienda.Price(data, item)
	local p = math.max(item.minimo, math.floor(ctx.farmIncome(data) * (item.segIngreso or 0)))
	if item == Tienda.OfertaHoy() then
		p = math.floor(p * (1 - OFERTA_DESCUENTO))
	end
	return p
end

local function pay(data, price)
	if data.Coins < price then
		return false
	end
	data.Coins -= price
	return true
end

local function addBoost(player, data, attr, seg)
	local cur = player:GetAttribute(attr)
	local base = (typeof(cur) == "number" and cur > now()) and cur or now()
	local fin = math.min(base + seg, now() + T.MaxBoostSeg)
	player:SetAttribute(attr, fin)
	data.Boosts = data.Boosts or {}
	data.Boosts[attr] = os.time() + math.floor(fin - now())
end

-- Al entrar: recupera los boosts comprados que aún no han caducado
local function restoreBoosts(player)
	local data
	for _ = 1, 60 do
		data = ctx.DataManager.Get(player)
		if data or not player.Parent then
			break
		end
		task.wait(0.5)
	end
	if not data or type(data.Boosts) ~= "table" then
		return
	end
	for attr, fin in pairs(data.Boosts) do
		local left = (tonumber(fin) or 0) - os.time()
		if left > 0 then
			player:SetAttribute(attr, now() + left)
		else
			data.Boosts[attr] = nil
		end
	end
end

-- =====================================================================
-- HUEVOS
-- =====================================================================
local function bestBiome(data)
	local list = ctx.unlockedBiomes(data)
	local biome = Formulas.GetBiome(list[#list] or "")
	return biome or Config.Biomes[1]
end

local function tierOf(pet)
	return (Config.Rarities[pet.rarity] or Config.Rarities.Comun).tier or 0
end

-- Lo que puede salir de un huevo y con qué probabilidad. Lo usan el sorteo Y la tienda: lo que se enseña es lo que hay.
local function probabilidades(player, data, egg, biomeOverride)
	local biome = biomeOverride or bestBiome(data)
	local chances = Formulas.PetChances(biome, (egg.suerte or 1) * ctx.Progresion.LuckMult(player))
	local lista, total = {}, 0
	for i, p in ipairs(biome.pets) do
		-- Solo las criaturas que cumplen la rareza mínima, con sus probabilidades renormalizadas
		if tierOf(p) >= (egg.minRareza or 0) then
			total += chances[i]
			table.insert(lista, { pet = p, p = chances[i] })
		end
	end
	if total <= 0 then
		return { { pet = biome.pets[#biome.pets], p = 1 } }, biome
	end
	for _, e in ipairs(lista) do
		e.p /= total
	end
	return lista, biome
end

-- egg: { suerte, variantes, minRareza }. festiva = huevo de evento (variante Festiva garantizada)
-- sinAviso: al abrir varios a la vez no se anuncia cada criatura rara (se avisa una vez, de la mejor)
local function rollEgg(player, data, egg, festiva, biomeOverride, sinAviso)
	local lista, biome = probabilidades(player, data, egg, biomeOverride)
	local pet, chance
	local roll = rng:NextNumber()
	for _, e in ipairs(lista) do
		roll -= e.p
		pet, chance = e.pet, e.p
		if roll <= 0 then
			break
		end
	end
	local variant, vchance
	if festiva then
		variant, vchance = Formulas.GetVariant("Evento"), 1
	else
		variant, vchance = Formulas.RollVariantBoost(rng, egg.variantes or 1)
	end
	local owned = { id = HttpService:GenerateGUID(false), name = pet.name, variant = variant.id }
	-- 🥚 bloqueo mientras se ve la apertura (el cliente lo libera con "huevoFin"; si no, caduca solo)
	player:SetAttribute("AbriendoHuevoHasta", workspace:GetServerTimeNow() + 30)
	lastEgg[player] = owned.id
	local added, sold = false, nil
	if sinAviso then
		added = false -- varios a la vez: los guarda rollVarios, empezando por los mejores
	elseif #data.Pets < Config.MaxInventory then
		table.insert(data.Pets, owned)
		ctx.autoPlace(data, owned.id)
		added = true
	else
		sold = Formulas.SellValue(owned)
		data.Coins += sold
	end
	-- Aviso al servidor cuando ya se ha visto el revelado (si sale antes, destripa la sorpresa)
	if tierOf(pet) >= 3 and not sinAviso then
		local txt = "🥚 " .. player.DisplayName .. " ha sacado " .. (variant.icono ~= "" and variant.icono .. " " or "") .. pet.name .. " ("
			.. ((Config.Rarities[pet.rarity] or {}).label or pet.rarity) .. ") de un " .. tostring(egg.nombre)
		task.delay(14, function()
			ctx.notifyAll(txt)
		end)
	end
	return {
		ok = true,
		huevo = egg.nombre,
		huevoId = festiva and "Evento" or egg.id,
		exclusivo = biomeOverride ~= nil or nil,
		pet = { name = pet.name, rarity = pet.rarity, mult = pet.mult, icon = pet.icon },
		chance = chance,
		biome = biome.id,
		variant = { id = variant.id, label = variant.label, icono = variant.icono, color = variant.color, chance = vchance },
		income = Formulas.PetIncome(owned),
		added = added,
		sold = sold,
		id = owned.id,
	}, owned
end

-- ALPHA 1.4: abre n huevos de golpe (ya pagados). Devuelve la lista de resultados.
local function rollVarios(player, data, egg, n)
	local lista, nuevas, mejor = {}, {}, nil
	for _ = 1, n do
		local r, owned = rollEgg(player, data, egg, false, nil, true)
		table.insert(lista, r)
		table.insert(nuevas, { r = r, owned = owned })
		if not mejor or tierOf(r.pet) > tierOf(mejor.pet) then
			mejor = r
		end
	end
	-- Si no caben todas, se quedan las que más ganan y se venden las demás
	table.sort(nuevas, function(a, b)
		if a.r.income ~= b.r.income then
			return a.r.income > b.r.income
		end
		return a.r.id < b.r.id
	end)
	for _, x in ipairs(nuevas) do
		if #data.Pets < Config.MaxInventory then
			table.insert(data.Pets, x.owned)
			ctx.autoPlace(data, x.owned.id)
			x.r.added = true
		else
			x.r.sold = Formulas.SellValue(x.owned)
			data.Coins += x.r.sold
		end
	end
	if tierOf(mejor.pet) >= 4 then
		local txt = "🥚 " .. player.DisplayName .. " ha sacado " .. (mejor.variant.icono ~= "" and mejor.variant.icono .. " " or "") .. mejor.pet.name .. " ("
			.. ((Config.Rarities[mejor.pet.rarity] or {}).label or mejor.pet.rarity) .. ") abriendo " .. n .. " de " .. tostring(egg.nombre)
		task.delay(8, function()
			ctx.notifyAll(txt)
		end)
	end
	require(script.Parent:WaitForChild("Misiones")).Add(player, "Huevos", n)
	return lista
end

-- Regalos: se guardan en data.HuevosRegalo = { [id de huevo] = cantidad } (se crea solo) y se abren gratis desde la tienda.
local MAX_REGALOS = 500
-- El huevo sale de la mejor zona de quien lo RECIBE, así que cuesta el precio más alto de los dos (si no, una cuenta nueva
-- compraría huevos baratos para otra avanzada).
local function precioRegalo(data, dataPara, egg)
	return math.max(Tienda.Price(data, egg), Tienda.Price(dataPara, egg))
end

-- =====================================================================
-- ROBUX (Developer Products)
-- =====================================================================
-- Huevo EXCLUSIVO de un evento temático (lo recoge el jugador en el mapa): criatura de su bioma de evento.
-- Abre la escena del huevo en el cliente. Lo llama ServerScriptService/EventosTematicos.
function Tienda.OpenExclusive(player, temaId)
	local data = ctx.DataManager.Get(player)
	local tema = Config.EventosTema[temaId]
	local biome = tema and tema.bioma and Formulas.GetBiome(tema.bioma, true)
	if not (data and biome) then
		return nil
	end
	local egg = { id = tema.huevo, nombre = tema.huevoNombre, suerte = Config.HuevoExclusivo.suerte, variantes = Config.HuevoExclusivo.variantes,
		minRareza = 0 }
	local result = rollEgg(player, data, egg, false, biome)
	result.evento = temaId
	TiendaEvent:FireClient(player, { tipo = "abrir", result = result, color = tema.color })
	ctx.push(player)
	task.spawn(pcall, ctx.DataManager.Save, player)
	return result
end

local function grantProduct(player, data, item)
	if item.tipo == "monedas" then
		local amount = math.max(item.minimo or 0, math.floor(ctx.farmIncome(data) * (item.seg or 0)))
		data.Coins += amount
		ctx.notify(player, "💰 +" .. Formulas.Abbrev(amount) .. " monedas. ¡Gracias por tu compra!")
	elseif item.tipo == "boost" then
		local b = findIn(T.Boosts, "id", item.boost)
		addBoost(player, data, b.attr, item.seg)
		ctx.notify(player, b.nombre .. " activado. ¡Gracias por tu compra!")
	elseif item.tipo == "huevo" then
		local egg = findIn(T.Huevos, "id", item.huevo)
		local result = rollEgg(player, data, egg, false)
		TiendaEvent:FireClient(player, { tipo = "abrir", result = result })
	end
	ctx.push(player)
end

local byProductId = {}
for _, item in ipairs(T.Robux) do
	if item.id and item.id ~= 0 then
		byProductId[item.id] = item
	end
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = ctx.DataManager.Get(player)
	local item = byProductId[info.ProductId]
	if not data or not item then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Recibos = data.Recibos or {}
	if table.find(data.Recibos, info.PurchaseId) then
		-- Ya entregada en este servidor: solo falta confirmar que quedó guardada (F7)
		local okSave, saved = pcall(ctx.DataManager.SaveConfirmed, player)
		return (okSave and saved) and Enum.ProductPurchaseDecision.PurchaseGranted or Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(grantProduct, player, data, item)
	if not ok then
		warn("[Tienda] Error al entregar " .. tostring(item.key) .. ": " .. tostring(err))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(data.Recibos, info.PurchaseId)
	while #data.Recibos > 60 do
		table.remove(data.Recibos, 1)
	end
	-- F7: solo se da por entregada si quedó guardada. Si el guardado falla, Roblox reintentará el recibo:
	-- como el PurchaseId ya está en data.Recibos, no se entrega dos veces en este servidor, y si los datos
	-- nunca llegaron a guardarse, otro servidor lo entregará de nuevo (que es lo correcto).
	local okSave, saved = pcall(ctx.DataManager.SaveConfirmed, player)
	if not (okSave and saved) then
		warn("[Tienda] Compra " .. tostring(item.key) .. " entregada pero sin confirmar el guardado: se reintentará")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- =====================================================================
-- REMOTO DE LA TIENDA
-- =====================================================================
local function info(player, data)
	local out = { boosts = {}, huevos = {}, robux = {}, fichas = data.FichasEvento or 0, studio = STUDIO }
	for _, b in ipairs(T.Boosts) do
		out.boosts[b.id] = Tienda.Price(data, b)
	end
	out.prob = {}
	for _, h in ipairs(T.Huevos) do
		out.huevos[h.id] = quote(player, h.id, Tienda.Price(data, h))
		local filas = {}
		for _, e in ipairs((probabilidades(player, data, h))) do
			table.insert(filas, { n = e.pet.name, p = e.p })
		end
		out.prob[h.id] = filas
	end
	out.regalos = type(data.HuevosRegalo) == "table" and data.HuevosRegalo or {}
	out.libres = math.max(0, Config.MaxInventory - #data.Pets)
	local e = ctx.Progresion.CurrentEvent()
	if e then
		out.evento = { nombre = e.nombre, precio = quote(player, "__evento", Tienda.Price(data, T.HuevoEvento)), fin = ReplicatedStorage:GetAttribute("EventoFin") }
	end
	for _, r in ipairs(T.Robux) do
		out.robux[r.key] = (r.id ~= 0) or STUDIO
	end
	local biome = bestBiome(data)
	out.zona = biome.id
	local of = Tienda.OfertaHoy()
	if of then
		out.oferta = of.id
		out.ofertaPct = math.floor(OFERTA_DESCUENTO * 100 + 0.5)
		out.ofertaFin = 86400 - os.time() % 86400
	end
	-- Huevo destacado: el de la oferta de hoy; si hoy la oferta es un boost, van rotando
	local destacado = findIn(T.Huevos, "id", of and of.id) or T.Huevos[math.floor(os.time() / 86400) % #T.Huevos + 1]
	out.destacado = destacado and destacado.id
	return out
end

local busy = {}
local function onTienda(player, action, arg, arg2)
	local data = ctx.DataManager.Get(player)
	if not data or typeof(action) ~= "string" then
		return false, "Sin datos"
	end
	if action == "info" then
		return true, info(player, data)
	elseif action == "mascotas" then
		-- Lista para vender y para el trade (el snapshot solo manda Pets cuando cambian)
		local list = {}
		local eq = {}
		for _, id in ipairs(data.Equipped) do
			eq[id] = true
		end
		for _, p in ipairs(data.Pets) do
			local pub = petPublic(data, p.id)
			if pub then
				pub.equipada = eq[p.id] == true
				pub.venta = Formulas.SellValue(p)
				table.insert(list, pub)
			end
		end
		table.sort(list, function(x, y)
			return x.income > y.income
		end)
		return true, list
	end
	if action == "decoInfo" then
		-- Fase I: qué decoración de la granja ya tienes
		local owned = {}
		for id, v in pairs(type(data.DecoGranja) == "table" and data.DecoGranja or {}) do
			owned[id] = v == true
		end
		return true, owned
	end
	if action == "comidaInfo" then
		local precios = {}
		for _, c in ipairs(T.Comida or {}) do
			precios[c.id] = Tienda.Price(data, c)
		end
		return true, precios
	end
	if action == "huevoFin" then
		-- el cliente terminó de enseñar la apertura: se libera el bloqueo (solo el de su último huevo)
		if lastEgg[player] ~= nil and arg == lastEgg[player] then
			player:SetAttribute("AbriendoHuevoHasta", nil)
			lastEgg[player] = nil
		end
		return true
	end
	if (action == "huevo" or action == "evento" or action == "huevos" or action == "huevoRegalo") and abriendo(player) then
		return false, "🥚 Espera a que termine de abrirse el huevo"
	end
	if busy[player] then
		return false, "Espera un momento"
	end
	busy[player] = true
	local ok, a, b = pcall(function()
		if action == "boost" then
			local item = findIn(T.Boosts, "id", arg)
			if not item then
				return false, "Boost no válido"
			end
			local price = Tienda.Price(data, item)
			if not pay(data, price) then
				return false, "Te faltan " .. Formulas.Abbrev(price - data.Coins) .. " monedas"
			end
			addBoost(player, data, item.attr, item.seg)
			ctx.push(player)
			return true, item.nombre .. " activado (+" .. math.floor(item.seg / 60) .. " min)"
		elseif action == "huevo" then
			local egg = findIn(T.Huevos, "id", arg)
			if not egg then
				return false, "Huevo no válido"
			end
			if not cercaIncubadora(player, egg.id) then
				return false, "🥚 Ve a la incubadora del huevo para abrirlo"
			end
			local current = Tienda.Price(data, egg)
			local price = quotedPrice(player, egg.id, arg2, current)
			if not price then
				quote(player, egg.id, current)
				return false, "💰 El precio ha cambiado: ahora cuesta " .. Formulas.Abbrev(current)
			end
			if not pay(data, price) then
				return false, "Te faltan " .. Formulas.Abbrev(price - data.Coins) .. " monedas"
			end
			local result = rollEgg(player, data, egg, false)
			require(script.Parent:WaitForChild("Misiones")).Add(player, "Huevos", 1) -- fase L
			ctx.push(player)
			return true, result
		elseif action == "huevos" then
			-- ALPHA 1.4: varios huevos de una vez. arg2 = { n, precio } (precio de UN huevo, el que vio el jugador)
			local egg = findIn(T.Huevos, "id", arg)
			local n = type(arg2) == "table" and arg2.n
			if not egg or type(n) ~= "number" or not table.find(T.Cantidades, n) then
				return false, "Huevo no válido"
			end
			if not cercaIncubadora(player, egg.id) then
				return false, "🥚 Ve a la incubadora del huevo para abrirlo"
			end
			local current = Tienda.Price(data, egg)
			local price = quotedPrice(player, egg.id, arg2.precio, current)
			if not price then
				quote(player, egg.id, current)
				return false, "💰 El precio ha cambiado: ahora cuesta " .. Formulas.Abbrev(current)
			end
			if not pay(data, price * n) then
				return false, "Te faltan " .. Formulas.Abbrev(price * n - data.Coins) .. " monedas"
			end
			local lista = rollVarios(player, data, egg, n)
			ctx.push(player)
			return true, lista
		elseif action == "regaloInfo" then
			local egg = findIn(T.Huevos, "id", arg)
			local para = type(arg2) == "number" and Players:GetPlayerByUserId(arg2)
			local dataPara = para and para ~= player and ctx.DataManager.Get(para)
			if not (egg and dataPara) then
				return false, "Ese jugador ya no está"
			end
			return true, quote(player, "regalo:" .. egg.id .. ":" .. para.UserId, precioRegalo(data, dataPara, egg))
		elseif action == "regalar" then
			local egg = findIn(T.Huevos, "id", arg)
			local n = type(arg2) == "table" and arg2.n
			local para = type(arg2) == "table" and type(arg2.para) == "number" and Players:GetPlayerByUserId(arg2.para)
			local dataPara = para and para ~= player and ctx.DataManager.Get(para)
			if not egg or type(n) ~= "number" or not table.find(T.Cantidades, n) then
				return false, "Regalo no válido"
			end
			if not dataPara then
				return false, "Ese jugador ya no está"
			end
			local current = precioRegalo(data, dataPara, egg)
			local price = quotedPrice(player, "regalo:" .. egg.id .. ":" .. para.UserId, arg2.precio, current)
			if not price then
				return false, "💰 El precio ha cambiado: vuelve a elegir"
			end
			if type(dataPara.HuevosRegalo) ~= "table" then
				dataPara.HuevosRegalo = {}
			end
			local tiene = dataPara.HuevosRegalo[egg.id] or 0
			if tiene + n > MAX_REGALOS then
				return false, "Ya tiene demasiados regalos sin abrir"
			end
			if not pay(data, price * n) then
				return false, "Te faltan " .. Formulas.Abbrev(price * n - data.Coins) .. " monedas"
			end
			dataPara.HuevosRegalo[egg.id] = tiene + n
			ctx.push(player)
			ctx.notify(para, "🎁 " .. player.DisplayName .. " te ha regalado " .. egg.nombre .. " x" .. n .. ". Ábrelo en Tienda+")
			-- se guardan los dos, para que ninguno se quede sin monedas o sin huevos si el servidor se cae
			task.spawn(pcall, ctx.DataManager.Save, player)
			task.spawn(pcall, ctx.DataManager.Save, para)
			return true, "🎁 Regalado a " .. para.DisplayName .. ": " .. egg.nombre .. " x" .. n
		elseif action == "huevoRegalo" then
			local egg = findIn(T.Huevos, "id", arg)
			local tengo = egg and type(data.HuevosRegalo) == "table" and data.HuevosRegalo[egg.id] or 0
			if tengo < 1 then
				return false, "No te quedan huevos de regalo"
			end
			local n = math.min(tengo, 10)
			data.HuevosRegalo[egg.id] = tengo > n and tengo - n or nil
			local lista = rollVarios(player, data, egg, n)
			ctx.push(player)
			return true, lista
		elseif action == "evento" then
			if not ctx.Progresion.CurrentEvent() then
				return false, "Ahora no hay ningún evento"
			end
			if arg == true and (data.FichasEvento or 0) > 0 then
				data.FichasEvento -= 1
			else
				local current = Tienda.Price(data, T.HuevoEvento)
				local price = quotedPrice(player, "__evento", arg2, current)
				if not price then
					quote(player, "__evento", current)
					return false, "💰 El precio ha cambiado: ahora cuesta " .. Formulas.Abbrev(current)
				end
				if not pay(data, price) then
					return false, "Te faltan " .. Formulas.Abbrev(price - data.Coins) .. " monedas"
				end
			end
			local result = rollEgg(player, data, T.HuevoEvento, true)
			ctx.push(player)
			return true, result
		elseif action == "comida" then
			local item = findIn(T.Comida or {}, "id", arg)
			if not item then
				return false, "Comida no válida"
			end
			if #data.Equipped == 0 then
				return false, "Equipa alguna criatura primero"
			end
			local set = {}
			for _, id in ipairs(data.Equipped) do
				set[id] = true
			end
			local hambrientas = 0
			for _, p in ipairs(data.Pets) do
				if set[p.id] and Formulas.Level(p) < Formulas.LevelCap(Formulas.Stage(p)) then
					hambrientas += 1
				end
			end
			if hambrientas == 0 then
				return false, "Tus criaturas equipadas ya están al nivel máximo: ¡evoluciónalas!"
			end
			local price = Tienda.Price(data, item)
			if not pay(data, price) then
				return false, "Te faltan " .. Formulas.Abbrev(price - data.Coins) .. " monedas"
			end
			local niveles = 0
			for _, p in ipairs(data.Pets) do
				if set[p.id] then
					niveles += Formulas.AddXP(p, item.xp) or 0
				end
			end
			ctx.push(player)
			return true, item.nombre .. ": +" .. item.xp .. " XP a tus criaturas" .. (niveles > 0 and (" · ¡+" .. niveles .. " niveles!") or "")
		elseif action == "deco" then
			-- Fase I: decoración de la granja (una vez cada una, precio fijo de Config.DecoGranja)
			local item = findIn(Config.DecoGranja or {}, "id", arg)
			if not item then
				return false, "Decoración no válida"
			end
			if type(data.DecoGranja) ~= "table" then
				data.DecoGranja = {}
			end
			if data.DecoGranja[item.id] then
				return false, "Ya la tienes en tu granja"
			end
			if not pay(data, item.precio) then
				return false, "Te faltan " .. Formulas.Abbrev(item.precio - data.Coins) .. " monedas"
			end
			data.DecoGranja[item.id] = true
			ctx.push(player)
			return true, item.icono .. " " .. item.nombre .. " en tu granja"
		elseif action == "robux" then
			local item = findIn(T.Robux, "key", arg)
			if not item then
				return false, "Producto no válido"
			end
			if item.id == 0 then
				if STUDIO then
					grantProduct(player, data, item) -- prueba en Studio: se regala
					return true, "Prueba en Studio: entregado gratis"
				end
				return false, "Disponible muy pronto"
			end
			MarketplaceService:PromptProductPurchase(player, item.id)
			return true, "Abriendo compra..."
		end
		return false, "Acción no válida"
	end)
	busy[player] = nil
	if not ok then
		warn("[Tienda] " .. tostring(a))
		return false, "Error en la tienda"
	end
	return a, b
end

-- =====================================================================
-- 🎉 HUEVOS DE EVENTO POR EL LOBBY
-- =====================================================================
local eggFolder
local function lobbyCenter()
	local spawnLoc = workspace:FindFirstChildWhichIsA("SpawnLocation")
	return spawnLoc and spawnLoc.Position or Vector3.new(2.5, 1, -50)
end

local function spawnEventEgg()
	local center = lobbyCenter()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { eggFolder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	for _ = 1, 8 do
		local ang = rng:NextNumber() * math.pi * 2
		local r = rng:NextNumber(10, 38)
		local from = center + Vector3.new(math.cos(ang) * r, 60, math.sin(ang) * r)
		local hit = workspace:Raycast(from, Vector3.new(0, -120, 0), params)
		if hit and hit.Position.Y < center.Y + 12 and hit.Position.Y > center.Y - 12 then
			local egg = Instance.new("Part")
			egg.Name = "HuevoEvento"
			egg.Size = Vector3.new(2.4, 3, 2.4)
			egg.Anchored = true
			egg.CanCollide = false
			egg.CanQuery = false
			egg.Color = Color3.fromRGB(255, 150, 70)
			egg.Material = Enum.Material.SmoothPlastic
			egg.CFrame = CFrame.new(hit.Position + Vector3.new(0, 2.2, 0))
			egg:SetAttribute("BaseY", egg.Position.Y)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = egg
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 170, 80)
			light.Range = 10
			light.Brightness = 1.6
			light.Parent = egg
			local sp = Instance.new("ParticleEmitter")
			sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sp.Rate = 5
			sp.Lifetime = NumberRange.new(0.6, 1.1)
			sp.Size = NumberSequence.new(0.4, 0)
			sp.Speed = NumberRange.new(1, 2)
			sp.SpreadAngle = Vector2.new(180, 180)
			sp.LightEmission = 0.8
			sp.Parent = egg
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(90, 40)
			bb.StudsOffset = Vector3.new(0, 2.8, 0)
			bb.AlwaysOnTop = false
			bb.MaxDistance = 90
			bb.Parent = egg
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundTransparency = 1
			t.Text = "🎉 ¡Cógeme!"
			t.TextScaled = true
			t.Font = Enum.Font.FredokaOne
			t.TextColor3 = Color3.fromRGB(255, 230, 150)
			t.TextStrokeTransparency = 0.3
			t.Parent = bb
			local taken = false
			egg.Touched:Connect(function(other)
				if taken then
					return
				end
				local player = Players:GetPlayerFromCharacter(other.Parent)
				local data = player and ctx.DataManager.Get(player)
				if not data then
					return
				end
				taken = true
				data.FichasEvento = (data.FichasEvento or 0) + 1
				TiendaEvent:FireClient(player, { tipo = "ficha", total = data.FichasEvento, pos = egg.Position })
				egg:Destroy()
				ctx.push(player)
			end)
			CollectionService:AddTag(egg, "HuevoEvento")
			egg.Parent = eggFolder
			return
		end
	end
end

local function eventEggLoop()
	eggFolder = Instance.new("Folder")
	eggFolder.Name = "HuevosEvento"
	eggFolder.Parent = workspace
	task.spawn(function()
		while true do
			local ev = ctx.Progresion.CurrentEvent()
			if ev and ev.id == "Festival" then -- los huevos 🎉 son solo del Festival (los demás eventos tienen los suyos)
				for _ = #eggFolder:GetChildren() + 1, T.FichasLobby do
					spawnEventEgg()
				end
				task.wait(T.FichasCada)
			else
				eggFolder:ClearAllChildren()
				task.wait(2)
			end
		end
	end)
end

-- =====================================================================
-- 🤝 TRADES
-- =====================================================================
local sessions = {} -- [player] = session (la misma tabla para los dos)
local invites = {}  -- [target] = { [from] = os.clock() }

petPublic = function(data, id)
	for _, p in ipairs(data.Pets) do
		if p.id == id then
			local pet = Formulas.FindPet(p.name)
			local v = Formulas.OwnedVariant(p)
			return { id = p.id, name = p.name, rarity = pet and pet.rarity or "Comun", variant = v.id, icono = v.icono, stage = p.stage or 1,
				lvl = p.lvl or 1, income = Formulas.PetIncome(p) }
		end
	end
	return nil
end

local function other(s, player)
	return s.a == player and s.b or s.a
end

local function sendState(s)
	for _, p in ipairs({ s.a, s.b }) do
		local o = other(s, p)
		local dp, dov = ctx.DataManager.Get(p), ctx.DataManager.Get(o)
		local mine, theirs = {}, {}
		for _, id in ipairs(s.offer[p]) do
			table.insert(mine, dp and petPublic(dp, id))
		end
		for _, id in ipairs(s.offer[o]) do
			table.insert(theirs, dov and petPublic(dov, id))
		end
		TradeEvent:FireClient(p, { tipo = "estado", otro = o.Name, otroId = o.UserId, mia = mine, suya = theirs,
			listoYo = s.ok[p], listoOtro = s.ok[o], cuenta = s.countdownEnd and math.max(0, s.countdownEnd - os.clock()) or nil })
	end
end

local function endSession(s, msg)
	for _, p in ipairs({ s.a, s.b }) do
		if sessions[p] == s then
			sessions[p] = nil
			if p.Parent then
				TradeEvent:FireClient(p, { tipo = "fin", msg = msg })
			end
		end
	end
	s.closed = true
end

local function removeIds(data, ids)
	local moved = {}
	local set = {}
	for _, id in ipairs(ids) do
		set[id] = true
	end
	for i = #data.Pets, 1, -1 do
		if set[data.Pets[i].id] then
			table.insert(moved, table.remove(data.Pets, i))
		end
	end
	local function filter(list)
		local out = {}
		for _, id in ipairs(list) do
			if not set[id] then
				table.insert(out, id)
			end
		end
		return out
	end
	data.Equipped = filter(data.Equipped)
	data.FarmPets = filter(data.FarmPets)
	return moved
end

local function owns(data, ids)
	for _, id in ipairs(ids) do
		local found = false
		for _, p in ipairs(data.Pets) do
			if p.id == id then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	return true
end

local function execute(s)
	local da, db = ctx.DataManager.Get(s.a), ctx.DataManager.Get(s.b)
	if not (da and db) then
		return endSession(s, "Trade cancelado")
	end
	local oa, ob = s.offer[s.a], s.offer[s.b]
	if not (owns(da, oa) and owns(db, ob)) then
		return endSession(s, "Trade cancelado: las criaturas han cambiado")
	end
	if #da.Pets - #oa + #ob > Config.MaxInventory or #db.Pets - #ob + #oa > Config.MaxInventory then
		return endSession(s, "Trade cancelado: inventario lleno")
	end
	-- Fase A (E3): antes del cambio, los dos perfiles tienen que guardarse bien. Si el DataStore falla, no se hace
	-- el trade (así no queda uno guardado con las criaturas nuevas y el otro sin guardar con las viejas).
	s.executing = true
	local okA, savedA = pcall(ctx.DataManager.SaveConfirmed, s.a)
	local okB, savedB = pcall(ctx.DataManager.SaveConfirmed, s.b)
	if not (okA and savedA and okB and savedB) then
		return endSession(s, "Trade cancelado: no se pudo guardar. Inténtalo de nuevo")
	end
	-- Guardar ha tardado: comprobar otra vez que siguen aquí y que nada ha cambiado
	da, db = ctx.DataManager.Get(s.a), ctx.DataManager.Get(s.b)
	if s.closed or not (da and db and s.a.Parent and s.b.Parent) then
		return endSession(s, "Trade cancelado")
	end
	if not (owns(da, oa) and owns(db, ob)) then
		return endSession(s, "Trade cancelado: las criaturas han cambiado")
	end
	if #da.Pets - #oa + #ob > Config.MaxInventory or #db.Pets - #ob + #oa > Config.MaxInventory then
		return endSession(s, "Trade cancelado: inventario lleno")
	end
	local fromA = removeIds(da, oa)
	local fromB = removeIds(db, ob)
	for _, p in ipairs(fromB) do
		table.insert(da.Pets, p)
		ctx.autoPlace(da, p.id)
	end
	for _, p in ipairs(fromA) do
		table.insert(db.Pets, p)
		ctx.autoPlace(db, p.id)
	end
	ctx.sanitizeFarm(da)
	ctx.sanitizeFarm(db)
	ctx.push(s.a)
	ctx.push(s.b)
	-- Fase A (E3): guardar los dos a la vez justo después del cambio y esperar a que terminen
	local pending = 2
	for _, p in ipairs({ s.a, s.b }) do
		task.spawn(function()
			local ok, saved = pcall(ctx.DataManager.SaveConfirmed, p)
			if not (ok and saved) then
				warn("[Tienda] trade hecho pero sin confirmar el guardado de " .. p.Name .. " (se reintentará en el autosave)")
			end
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 25 do
		task.wait(0.1)
	end
	for _, p in ipairs({ s.a, s.b }) do
		TradeEvent:FireClient(p, { tipo = "hecho", recibes = p == s.a and #fromB or #fromA, das = p == s.a and #fromA or #fromB })
	end
	endSession(s, nil)
end

local function onTrade(player, action, arg)
	local data = ctx.DataManager.Get(player)
	if not data or typeof(action) ~= "string" then
		return false, "Sin datos"
	end
	local s = sessions[player]
	if action == "pedir" then
		local target = typeof(arg) == "number" and Players:GetPlayerByUserId(arg)
		if not target or target == player then
			return false, "Jugador no válido"
		end
		if s or sessions[target] then
			return false, "Ese jugador ya está en un trade"
		end
		-- Fase A (S4): no se puede repetir la misma petición en bucle
		if invites[target] and invites[target][player] and os.clock() - invites[target][player] < 5 then
			return false, "Espera un poco antes de volver a pedirlo"
		end
		invites[target] = invites[target] or {}
		invites[target][player] = os.clock()
		TradeEvent:FireClient(target, { tipo = "invitacion", de = player.Name, deId = player.UserId })
		return true, "Petición enviada a " .. target.Name
	elseif action == "aceptar" or action == "rechazar" then
		local from = typeof(arg) == "number" and Players:GetPlayerByUserId(arg)
		local t = from and invites[player] and invites[player][from]
		if invites[player] and from then
			invites[player][from] = nil
		end
		if not t or os.clock() - t > 30 then
			return false, "La petición ha caducado"
		end
		if action == "rechazar" then
			ctx.notify(from, "❌ " .. player.Name .. " ha rechazado el trade")
			return true
		end
		if s or sessions[from] then
			return false, "Uno de los dos ya está en un trade"
		end
		local ns = { a = from, b = player, offer = { [from] = {}, [player] = {} }, ok = { [from] = false, [player] = false } }
		sessions[from], sessions[player] = ns, ns
		sendState(ns)
		return true
	end
	if not s then
		return false, "No estás en un trade"
	end
	if s.executing then
		return false, "El trade se está completando"
	end
	if action == "poner" then
		if typeof(arg) ~= "table" or #arg > T.Trade.MaxPorLado then
			return false, "Máximo " .. T.Trade.MaxPorLado .. " criaturas"
		end
		local clean, seen = {}, {}
		for _, id in ipairs(arg) do
			if typeof(id) == "string" and not seen[id] then
				seen[id] = true
				table.insert(clean, id)
			end
		end
		if not owns(data, clean) then
			return false, "Criatura no válida"
		end
		s.offer[player] = clean
		s.ok[s.a], s.ok[s.b] = false, false -- cualquier cambio quita el "listo" de los dos
		s.countdownEnd = nil
		s.token = (s.token or 0) + 1
		sendState(s)
		return true
	elseif action == "listo" then
		s.ok[player] = arg ~= false
		s.token = (s.token or 0) + 1
		s.countdownEnd = nil
		if s.ok[s.a] and s.ok[s.b] then
			if #s.offer[s.a] + #s.offer[s.b] == 0 then
				s.ok[s.a], s.ok[s.b] = false, false
				sendState(s)
				return false, "Pon alguna criatura"
			end
			local token = s.token
			s.countdownEnd = os.clock() + T.Trade.Espera
			task.delay(T.Trade.Espera, function()
				if not s.closed and s.token == token and s.ok[s.a] and s.ok[s.b] then
					execute(s)
				end
			end)
		end
		sendState(s)
		return true
	elseif action == "cancelar" then
		endSession(s, player.Name .. " ha cancelado el trade")
		return true
	end
	return false, "Acción no válida"
end

-- =====================================================================
-- INIT
-- =====================================================================
function Tienda.Init(c)
	ctx = c
	TiendaFunc = ctx.makeRemote("RemoteFunction", "Tienda")
	TiendaEvent = ctx.makeRemote("RemoteEvent", "TiendaAviso")
	TradeFunc = ctx.makeRemote("RemoteFunction", "Trade")
	TradeEvent = ctx.makeRemote("RemoteEvent", "TradeAviso")
	TiendaFunc.OnServerInvoke = onTienda
	TradeFunc.OnServerInvoke = onTrade
	MarketplaceService.ProcessReceipt = processReceipt
	Players.PlayerAdded:Connect(restoreBoosts)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(restoreBoosts, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		local s = sessions[p]
		if s then
			endSession(s, p.Name .. " se ha ido")
		end
		invites[p] = nil
		busy[p] = nil
	end)
	eventEggLoop()
	-- Eventos temáticos (meteoritos, hora dorada, fiebre, festival): anuncio, ambiente y huevos exclusivos
	local okE, EventosTematicos = pcall(require, script.Parent:WaitForChild("EventosTematicos", 5))
	if okE and EventosTematicos then
		EventosTematicos.Init(ctx, Tienda)
	else
		warn("[Tienda] sin EventosTematicos: " .. tostring(EventosTematicos))
	end
end

return Tienda
