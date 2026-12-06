-- ModuleScript: ReplicatedStorage/Config
-- Todos los números de balance del juego viven aquí. Cambia valores sin tocar la lógica.

local Config = {}

-- ===================== STATS =====================
-- Cada clic en "Entrenar" suma esta cantidad base (antes de multiplicadores).
Config.Stats = {
	Fuerza   = { base = 1, descripcion = "Altura del lanzamiento" },
	Agilidad = { base = 1, descripcion = "Velocidad de lanzamiento y altura extra" },
	Dureza   = { base = 1, descripcion = "Fuerza de rotura al caer" },
}

Config.TrainCooldown = 0.15 -- segundos mínimos entre clics de entrenamiento (anti-autoclicker, ~6 clics/s)

-- ===================== LANZAMIENTO =====================
Config.Throw = {
	BaseCooldown = 3,        -- segundos entre lanzamientos con 0 agilidad
	MinCooldown = 0.6,       -- límite inferior
	VisualMaxStuds = 400,    -- altura visual máxima en el cliente (la altura "real" puede ser mayor)
}

-- ===================== REBIRTH =====================
Config.Rebirth = {
	-- Coste: Fuerza+Agilidad+Dureza totales necesarias = BaseCost * (Growth ^ rebirths)
	BaseCost = 1000,
	Growth = 2.5,
	MultPerRebirth = 0.5, -- cada rebirth +50% al entrenamiento
}

-- ===================== RAREZAS =====================
-- tier se usa en la fórmula de suerte: cuanto mayor el tier, más la beneficia la suerte.
Config.Rarities = {
	Comun      = { tier = 0, label = "Común", color = Color3.fromRGB(200, 200, 200) },
	Raro       = { tier = 1, label = "Raro", color = Color3.fromRGB(80, 160, 255) },
	Epico      = { tier = 2, label = "Épico", color = Color3.fromRGB(170, 80, 255) },
	Legendario = { tier = 3, label = "Legendario", color = Color3.fromRGB(255, 180, 40) },
	Mitico     = { tier = 4, label = "Mítico", color = Color3.fromRGB(255, 60, 90) },
	Secreto    = { tier = 5, label = "Secreto", color = Color3.fromRGB(20, 20, 20) },
	Quimera    = { tier = 4, label = "Quimera", color = Color3.fromRGB(40, 230, 170) }, -- solo sale del Huevo Quimera
}

-- ===================== BIOMAS =====================
-- reqAltura: altura media necesaria para que el bioma "rinda" (suerte = 1 cuando alturaTotal == reqAltura).
-- unlock: altura máxima (récord) que necesitas haber alcanzado para desbloquear el bioma.
-- weight: peso base de cada mascota. mult: multiplicador de stats que da al equiparla.
-- icon: emoji provisional. Cuando tengas imágenes propias pon "rbxassetid://123456" y la UI mostrará la imagen.
Config.Biomes = {
	{
		id = "Pradera", icon = "🌿", unlock = 0, reqAltura = 50,
		pets = {
			{ name = "Conejo",        rarity = "Comun",      weight = 600, mult = 1.05, icon = "🐰" },
			{ name = "Pollito",       rarity = "Comun",      weight = 300, mult = 1.08, icon = "🐥" },
			{ name = "Zorro",         rarity = "Raro",       weight = 80,  mult = 1.15, icon = "🦊" },
			{ name = "Ciervo",        rarity = "Epico",      weight = 15,  mult = 1.30, icon = "🦌" },
			{ name = "Unicornio",     rarity = "Legendario", weight = 4,   mult = 1.60, icon = "🦄" },
			{ name = "Trébol Vivo",   rarity = "Mitico",     weight = 0.8, mult = 2.20, icon = "🍀" },
		},
	},
	{
		id = "Desierto", icon = "🏜️", unlock = 300, reqAltura = 400,
		pets = {
			{ name = "Escorpión",     rarity = "Comun",      weight = 600, mult = 1.25, icon = "🦂" },
			{ name = "Camello",       rarity = "Comun",      weight = 300, mult = 1.30, icon = "🐫" },
			{ name = "Fénec",         rarity = "Raro",       weight = 80,  mult = 1.45, icon = "🐾" },
			{ name = "Esfinge",       rarity = "Epico",      weight = 15,  mult = 1.80, icon = "🗿" },
			{ name = "Escarabajo Sol",rarity = "Legendario", weight = 4,   mult = 2.50, icon = "🐞" },
			{ name = "Faraón Momia",  rarity = "Mitico",     weight = 0.8, mult = 3.50, icon = "👑" },
		},
	},
	{
		id = "Tundra", icon = "❄️", unlock = 2500, reqAltura = 3000,
		pets = {
			{ name = "Pingüino",      rarity = "Comun",      weight = 600, mult = 1.8, icon = "🐧" },
			{ name = "Foca",          rarity = "Comun",      weight = 300, mult = 1.9, icon = "🐳" },
			{ name = "Lobo Ártico",   rarity = "Raro",       weight = 80,  mult = 2.3, icon = "🐺" },
			{ name = "Yeti",          rarity = "Epico",      weight = 15,  mult = 3.0, icon = "🦍" },
			{ name = "Fénix de Hielo",rarity = "Legendario", weight = 4,   mult = 4.5, icon = "🐦" },
			{ name = "Mamut Eterno",  rarity = "Mitico",     weight = 0.8, mult = 7.0, icon = "🐘" },
		},
	},
	{
		id = "Volcan", icon = "🌋", unlock = 20000, reqAltura = 25000,
		pets = {
			{ name = "Salamandra",    rarity = "Comun",      weight = 600, mult = 3, icon = "🦎" },
			{ name = "Golem de Lava", rarity = "Raro",       weight = 100, mult = 4, icon = "💎" },
			{ name = "Dragón Rojo",   rarity = "Epico",      weight = 18,  mult = 6, icon = "🐉" },
			{ name = "Ifrit",         rarity = "Legendario", weight = 4,   mult = 10, icon = "🔥" },
			{ name = "Titán Magma",   rarity = "Mitico",     weight = 0.8, mult = 16, icon = "🌋" },
		},
	},
	{
		id = "Cosmos", icon = "🌌", unlock = 200000, reqAltura = 250000,
		pets = {
			{ name = "Alien",         rarity = "Comun",      weight = 600, mult = 6, icon = "👽" },
			{ name = "Cometa",        rarity = "Raro",       weight = 100, mult = 9, icon = "☄️" },
			{ name = "Nebulosa",      rarity = "Epico",      weight = 18,  mult = 14, icon = "🌌" },
			{ name = "Agujero Negro", rarity = "Legendario", weight = 4,   mult = 25, icon = "🕳️" },
			{ name = "Dios Estelar",  rarity = "Mitico",     weight = 0.8, mult = 45, icon = "✨" },
			{ name = "???",           rarity = "Secreto",    weight = 0.002, mult = 100, icon = "❓" },
		},
	},
}

-- ===================== SUERTE =====================
Config.Luck = {
	-- suerte = sqrt(puntuación / reqAltura del bioma), limitada entre MinLuck y MaxLuck
	-- peso_final = peso_base * (suerte ^ (tier * LuckPower))
	LuckPower = 0.7,
	MinLuck = 0.3,
	MaxLuck = 4, -- tope: aunque estés muy sobrado, el Mítico sigue siendo ~1/40 y te conviene subir de bioma
}

Config.MaxEquippedPets = 3
Config.MaxInventory = 100

-- ===================== HUEVOS DE LA TIENDA =====================
-- Se compran con monedas en la Tienda y se abren al momento (no se lanzan, la suerte no cuenta).
-- Sueltan mascotas que no salen en ningún bioma. Probabilidad de cada una = weight / suma de weights.
-- sellBiome: a qué bioma equivalen al venderlas (fórmula de Config.Sell).
Config.Eggs = {
	Quimera = {
		id = "Quimera", label = "Huevo Quimera", icon = "🧬", cost = 50000, sellBiome = 2,
		pets = {
			{ name = "Conejicornio",   rarity = "Quimera", weight = 40,  mult = 1.9, fusion = "Conejo + Unicornio",            icon = "🐇" },
			{ name = "Zorropión",      rarity = "Quimera", weight = 30,  mult = 2.8, fusion = "Zorro + Escorpión",             icon = "🦊" },
			{ name = "Camello Volcán", rarity = "Quimera", weight = 12,  mult = 5,   fusion = "Camello + Titán Magma",         icon = "🐫" },
			{ name = "Pingüifénix",    rarity = "Quimera", weight = 9,   mult = 6,   fusion = "Pingüino + Fénix de Hielo",     icon = "🐧" },
			{ name = "Lobo Cometa",    rarity = "Quimera", weight = 5,   mult = 9,   fusion = "Lobo Ártico + Cometa",          icon = "🐺" },
			{ name = "Yeti Alien",     rarity = "Quimera", weight = 2.5, mult = 12,  fusion = "Yeti + Alien",                  icon = "👽" },
			{ name = "Dragopollo",     rarity = "Quimera", weight = 1.2, mult = 15,  fusion = "Pollito + Dragón Rojo",         icon = "🐉" },
			{ name = "Mamut Alado",    rarity = "Quimera", weight = 0.3, mult = 20,  fusion = "Mamut Eterno + Fénix de Hielo", icon = "🐘" },
		},
	},
}
Config.EggCooldown = 1 -- segundos entre abrir huevos

-- ===================== EVOLUCIÓN (sustituye a la fusión) =====================
-- Cada mascota tiene 3 fases. Gana experiencia mientras está equipada (entrenar y lanzar) o comiéndose
-- un duplicado de su especie. Al llegar al nivel EvolveAt[fase] puede evolucionar (cuesta monedas).
-- Mult. real = 1 + (mult base - 1) × StageMult[fase] × (1 + LevelBonus × (nivel - 1))
-- (Ej.: Unicornio ×1,6 → fase 3 nivel 30 = ×3,71. Conejo ×1,05 → ×1,23.)
Config.Evolution = {
	MaxStage = 3,
	MaxLevel = 30,
	EvolveAt = { [1] = 10, [2] = 25 },     -- nivel necesario para pasar a la fase 2 y a la 3
	StageMult = { 1, 2, 3.5 },
	LevelBonus = 0.01,                     -- +1 % por nivel
	StageScale = { 1, 1.16, 1.32 },        -- tamaño del modelo de cada fase (además de la rareza)
	SellMult = { 1, 3, 8 },
	CostMult = { [1] = 10, [2] = 40 },     -- coste de evolucionar = valor de venta × esto
	XPPerTrain = 1,                        -- por clic de entreno, a cada mascota equipada
	XPPerThrow = 12,                       -- por lanzamiento, a cada mascota equipada
	XPPerFeed = 60,                        -- por duplicado comido: × (tier + 1) × fase del duplicado
	-- XP para pasar del nivel n al n+1 = XPBase + XPStep × n
	XPBase = 20,
	XPStep = 8,
	-- Nombres de la fase 2 y 3 (la fase 1 es el nombre normal)
	Names = {
		["Conejo"] = { "Liebrón", "Liebre Rey" },
		["Pollito"] = { "Gallito", "Gallo Trueno" },
		["Zorro"] = { "Zorro Bravo", "Kitsune" },
		["Ciervo"] = { "Ciervo Real", "Ciervo Ancestral" },
		["Unicornio"] = { "Unicornio Estelar", "Alicornio" },
		["Trébol Vivo"] = { "Trébol Dorado", "Rey Trébol" },
		["Escorpión"] = { "Escorpión Duna", "Escorpión Rey" },
		["Camello"] = { "Camello Nómada", "Camello Sultán" },
		["Fénec"] = { "Fénec Arena", "Fénec Espejismo" },
		["Esfinge"] = { "Esfinge Dorada", "Gran Esfinge" },
		["Escarabajo Sol"] = { "Escarabajo Aurum", "Escarabajo Ra" },
		["Faraón Momia"] = { "Faraón Dorado", "Faraón Eterno" },
		["Pingüino"] = { "Pingüino Patinador", "Pingüino Emperador" },
		["Foca"] = { "Foca Glaciar", "Morsa Titán" },
		["Lobo Ártico"] = { "Lobo Ventisca", "Lobo Aurora" },
		["Yeti"] = { "Yeti Glaciar", "Yeti Rey" },
		["Fénix de Hielo"] = { "Fénix Cristal", "Fénix Boreal" },
		["Mamut Eterno"] = { "Mamut Glaciar", "Mamut Primigenio" },
		["Salamandra"] = { "Salamandra Brasa", "Salamandra Ígnea" },
		["Golem de Lava"] = { "Golem Obsidiana", "Coloso de Lava" },
		["Dragón Rojo"] = { "Dragón Llama", "Dragón Infernal" },
		["Ifrit"] = { "Ifrit Ardiente", "Sultán Ifrit" },
		["Titán Magma"] = { "Titán Núcleo", "Titán Primordial" },
		["Alien"] = { "Alien Explorador", "Alien Supremo" },
		["Cometa"] = { "Cometa Veloz", "Cometa Real" },
		["Nebulosa"] = { "Nebulosa Viva", "Nebulosa Madre" },
		["Agujero Negro"] = { "Singularidad", "Devorador Estelar" },
		["Dios Estelar"] = { "Dios Galáctico", "Dios Primordial" },
		["???"] = { "?!?", "¡¡!!" },
		["Conejicornio"] = { "Conejicornio Mágico", "Conejicornio Astral" },
		["Zorropión"] = { "Zorropión Feroz", "Zorropión Rey" },
		["Camello Volcán"] = { "Camello Magma", "Camello Erupción" },
		["Pingüifénix"] = { "Pingüifénix Brasa", "Pingüifénix Supremo" },
		["Lobo Cometa"] = { "Lobo Meteoro", "Lobo Galaxia" },
		["Yeti Alien"] = { "Yeti Ovni", "Yeti Galáctico" },
		["Dragopollo"] = { "Dragogallo", "Dragopollo Rey" },
		["Mamut Alado"] = { "Mamut Celeste", "Mamut Divino" },
	},
}

-- ===================== VENTA DE MASCOTAS =====================
-- Monedas al vender = Base[tier] * BiomeGrowth^(nº de bioma - 1)  (x GoldenMult si es Dorada).
-- Con el inventario lleno, la mascota nueva sustituye a la peor que tengas sin equipar (y la peor se vende);
-- si la nueva es peor que todas, se vende ella. Así nunca se pierde nada sin compensación.
Config.Sell = {
	Base = { [0] = 2, [1] = 10, [2] = 50, [3] = 250, [4] = 2000, [5] = 50000 },
	BiomeGrowth = 3,
	GoldenMult = 3,
}

-- ===================== CIELO, DÍA/NOCHE Y TIEMPO =====================
-- Todo se calcula en cada cliente a partir de la hora del servidor, así todos ven lo mismo sin gastar red.
Config.Ambiente = {
	DayLength = 900,        -- segundos reales que dura un día completo (15 min)
	DayShare = 0.72,        -- parte del ciclo que es de día (6:00 a 18:30); la noche es más corta para farmear bien
	WeatherSlot = 240,      -- cada cuánto puede cambiar el tiempo (s)
	Transition = 25,        -- segundos que tarda en pasar de un tiempo a otro
	-- Probabilidad de cada tiempo (pesos)
	Weights = { Despejado = 40, Nublado = 25, Lluvia = 15, Tormenta = 7, Niebla = 13 },
	-- Sonidos opcionales: pon un rbxassetid de tu inventario/Toolbox (0 = sin sonido)
	RainSoundId = 0,
	ThunderSoundId = 0,
}

-- ===================== MUNDOS (una isla por bioma) =====================
-- La Pradera es la granja. Cada otro bioma es una isla con escenario propio, lejos de la granja:
-- elegir el bioma te lleva allí, y cada isla tiene 3 zonas de entreno y un portal de vuelta.
-- origin: centro de la isla (el suelo llano está a origin.Y). zones: offset desde el centro y tamaño (cuadrado).
-- Cada isla tiene la misma distribución por zonas que la granja (Config.Map): mercado arriba a la izquierda,
-- lobby en el centro, entrenamiento a la derecha (fuerza / dureza al fondo / agilidad) y explanada abajo.
-- radius: media anchura de la parte llana en X (150; en Z mide 120).
-- trainMult (v0.7): multiplicador de cada clic en las zonas de entrenamiento de la isla. Sin él, desde la Tundra
--      el ritmo dependía solo de mascotas y rebirths y se hacía eterno (ver vault 08 Balance y ritmo).
-- amb: luz y niebla de la isla (las aplica el script Ambiente al acercarse). clock = hora fija (nil = la del servidor).
--      clouds = false quita las nubes; gravity = gravedad mientras estás en la isla (196,2 es la normal).
Config.FarmSpawn = Vector3.new(2.5, 4, -50) -- centro de la plaza del lobby (= Config.Map.Spawn)
Config.HubPortal = Vector3.new(34, 0, -46) -- Portal de Mundos en el lobby, a la derecha del spawn (abre el menú de biomas)
Config.Mundos = {
	Desierto = {
		trainMult = 3, -- cada clic en las zonas de esta isla vale ×3
		origin = Vector3.new(-2000, 0, 0), radius = 150, color = Color3.fromRGB(255, 190, 70),
		zones = {
			Fuerza = { name = "Canteras del Faraón", offset = Vector3.new(107, 0, -80), size = 46 },
			Agilidad = { name = "Dunas Veloces", offset = Vector3.new(107, 0, 80), size = 46 },
			Dureza = { name = "Oasis Sereno", offset = Vector3.new(122, 0, 0), size = 50 },
		},
		amb = { atmColor = Color3.fromRGB(255, 214, 160), atmDecay = Color3.fromRGB(220, 150, 90), density = 0.36, haze = 1.6,
			tint = Color3.fromRGB(255, 240, 215), sat = 0.12, clock = 13.5 },
	},
	Tundra = {
		trainMult = 15, -- cada clic en las zonas de esta isla vale ×15
		origin = Vector3.new(-3000, 0, 0), radius = 150, color = Color3.fromRGB(140, 220, 255),
		zones = {
			Fuerza = { name = "Bloques de Hielo", offset = Vector3.new(107, 0, -80), size = 46 },
			Agilidad = { name = "Lago Patinador", offset = Vector3.new(107, 0, 80), size = 46 },
			Dureza = { name = "Cueva del Yeti", offset = Vector3.new(122, 0, 0), size = 50 },
		},
		amb = { atmColor = Color3.fromRGB(215, 235, 255), atmDecay = Color3.fromRGB(150, 180, 220), density = 0.42, haze = 2,
			tint = Color3.fromRGB(225, 240, 255), sat = -0.05, clock = 10 },
	},
	Volcan = {
		trainMult = 80, -- cada clic en las zonas de esta isla vale ×80
		origin = Vector3.new(-4000, 0, 0), radius = 150, color = Color3.fromRGB(255, 110, 40),
		zones = {
			Fuerza = { name = "Forja de Magma", offset = Vector3.new(107, 0, -80), size = 46 },
			Agilidad = { name = "Saltos de Ceniza", offset = Vector3.new(107, 0, 80), size = 46 },
			Dureza = { name = "Baño de Lava", offset = Vector3.new(122, 0, 0), size = 50 },
		},
		amb = { atmColor = Color3.fromRGB(255, 120, 70), atmDecay = Color3.fromRGB(110, 40, 30), density = 0.45, haze = 2.4,
			tint = Color3.fromRGB(255, 215, 195), sat = 0.15, clock = 18.6 },
	},
	Cosmos = {
		trainMult = 400, -- cada clic en las zonas de esta isla vale ×400
		origin = Vector3.new(-5000, 0, 0), radius = 150, color = Color3.fromRGB(170, 110, 255),
		zones = {
			Fuerza = { name = "Gravedad x10", offset = Vector3.new(107, 0, -80), size = 46 },
			Agilidad = { name = "Anillo Orbital", offset = Vector3.new(107, 0, 80), size = 46 },
			Dureza = { name = "Núcleo Estelar", offset = Vector3.new(122, 0, 0), size = 50 },
		},
		amb = { atmColor = Color3.fromRGB(90, 60, 160), atmDecay = Color3.fromRGB(30, 15, 70), density = 0.3, haze = 0.5,
			tint = Color3.fromRGB(225, 210, 255), sat = 0.2, clock = 0, clouds = false, gravity = 110 },
	},
}

-- ===================== SONIDOS DE LA INTERFAZ =====================
-- Los "rbxasset://sounds/..." vienen con Studio y sirven para probar. En el juego publicado algunos NO existen
-- en el cliente del jugador: cambia cada id por un audio tuyo o gratuito del Creator Store ("rbxassetid://123").
-- vol = volumen base · speed = velocidad base (tono)
Config.Sonidos = {
	Moneda     = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.25, speed = 1.6 },
	Comun      = { id = "rbxasset://sounds/action_jump_land.mp3", vol = 0.4 },
	Raro       = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.45, speed = 1.1 },
	Epico      = { id = "rbxasset://sounds/flashbulb.wav", vol = 0.6 },
	Legendario = { id = "rbxasset://sounds/victory.wav", vol = 0.6 },
	Mitico     = { id = "rbxasset://sounds/victory.wav", vol = 0.8, speed = 0.85 },
	Secreto    = { id = "rbxasset://sounds/impact_explosion_03.mp3", vol = 0.7 },
	Record     = { id = "rbxasset://sounds/victory.wav", vol = 0.45, speed = 1.15 },
	Combo      = { id = "rbxasset://sounds/switch.wav", vol = 0.35 },
	Anuncio    = { id = "rbxasset://sounds/bass.wav", vol = 0.5 },
	Listo      = { id = "rbxasset://sounds/switch.wav", vol = 0.3, speed = 1.3 },
	Nivel      = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.4, speed = 0.8 },
}

-- ===================== PRUEBAS =====================
-- ProbarEjercicios = true: al pulsar Probar, tu personaje recorre todos los aparatos (7 s cada uno)
-- con una cámara lateral, para revisar las animaciones. Déjalo en false para jugar normal.
Config.Debug = { ProbarEjercicios = false }

-- ===================== RED =====================
-- Cada cuánto se envían al cliente los cambios del entrenamiento (agrupados, en vez de uno por clic).
Config.SyncInterval = 0.25

-- ===================== MONEDAS =====================
-- Cada lanzamiento da monedas = max(1, floor(sqrt(puntuación) * CoinMult)). Sirven para comprar objetos lanzables.
Config.CoinMult = 1

-- ===================== OBJETOS LANZABLES =====================
-- luck: multiplica la suerte (se aplica DESPUÉS del tope MaxLuck). height: multiplica la altura.
-- cost en monedas. El orden importa: solo puedes comprar el siguiente de la lista.
Config.Throwables = {
	{ id = "Huevo",          icon = "🥚", cost = 0,         luck = 1.00, height = 1.00, color = Color3.fromRGB(255, 240, 200) },
	{ id = "Caja",           icon = "📦", cost = 500,       luck = 1.15, height = 1.10, color = Color3.fromRGB(160, 110, 60) },
	{ id = "Cofre",          icon = "💼", cost = 10000,     luck = 1.35, height = 1.25, color = Color3.fromRGB(200, 150, 40) },
	{ id = "Huevo Dorado",   icon = "🌟", cost = 250000,    luck = 1.60, height = 1.45, color = Color3.fromRGB(255, 210, 40) },
	{ id = "Meteorito",      icon = "☄️", cost = 10000000,  luck = 2.00, height = 1.75, color = Color3.fromRGB(120, 60, 200) },
}

-- ===================== MAPA (la granja por zonas) =====================
-- Vista desde arriba (el norte es -Z, el este es +X). La valla va de X -150..150 y Z -120..120.
--
--   +------------------+---------------------+---------------------------+
--   |  🏪 MERCADO      |   🏠 LOBBY          |  🏋️ ZONA DE ENTRENAMIENTO  |
--   |  tienda, ranking |   spawn, caminos    |  💪 gimnasio (izquierda)   |
--   |  y compras       |   y teletransportes |  🛡️ cascada (fondo, centro)|
--   +----+-----+-----+-+--------------------+  ⚡ agilidad (derecha)     |
--   | 🐾1 | 🐾2 | 🐾3 | 🐾4  granjas de mascotas |                          |
--   +----+-----+-----+-----------------------+---------------------------+
--
-- center/size: rectángulos en el suelo (se ignora la altura). Sirven para colocar cosas y para los carteles.
Config.Map = {
	HalfX = 150, -- la valla va de -HalfX a HalfX
	HalfZ = 120,
	Areas = {
		Mercado       = { name = "Mercado",                icon = "🏪", center = Vector3.new(-102.5, 0, -60), size = Vector3.new(95, 0, 120) },
		Lobby         = { name = "Lobby",                  icon = "🏠", center = Vector3.new(2.5, 0, -60),    size = Vector3.new(115, 0, 120) },
		Entrenamiento = { name = "Zona de Entrenamiento",  icon = "🏋️", center = Vector3.new(105, 0, 0),       size = Vector3.new(90, 0, 240) },
		Granjas       = { name = "Granjas de Mascotas",    icon = "🐾", center = Vector3.new(-45, 0, 60),     size = Vector3.new(210, 0, 120) },
	},
	Spawn = Vector3.new(2.5, 0, -50), -- centro de la plaza del lobby
	-- Destinos de los teletransportes (piedras mágicas del lobby y "volver al lobby" de cada zona).
	-- "Granja" no está aquí: te lleva a la entrada de TU parcela.
	Teleports = {
		Lobby = Vector3.new(2.5, 0, -38),
		Mercado = Vector3.new(-70, 0, -50),
		Entrenamiento = Vector3.new(76, 0, -28),
	},
}

-- ===================== ZONAS DE ENTRENAMIENTO (granja) =====================
-- Solo entrenas una stat si estás DENTRO de su zona. Fuera de las zonas, los clics no dan nada.
-- Las tres están dentro de la Zona de Entrenamiento (derecha del mapa): la cascada al fondo en el centro,
-- el gimnasio a la izquierda (norte) y la pista de agilidad a la derecha (sur), entrando desde el lobby.
-- center/size: rectángulo en el suelo (se ignora la altura). MapBuilder gira cada zona para que su entrada
-- mire a la plaza de entrenamiento; si cambias size, cambia también DESIGN en MapBuilder.
Config.Zones = {
	Fuerza   = { name = "Gimnasio de la Granja", icon = "💪", center = Vector3.new(107, 0, -80), size = Vector3.new(46, 0, 52) },
	Agilidad = { name = "Pista de Agilidad",     icon = "⚡", center = Vector3.new(107, 0, 80),  size = Vector3.new(46, 0, 52) },
	Dureza   = { name = "Cascada del Maestro",   icon = "🛡️", center = Vector3.new(122, 0, 0),   size = Vector3.new(48, 0, 66) },
}

-- ===================== GRANJAS DE MASCOTAS =====================
-- Cada jugador recibe una parcela al entrar (hay Plots parcelas; si el servidor está lleno, se queda sin granja).
-- Pon el "Max Players" del juego igual a Plots para que todo el mundo tenga la suya.
-- En la parcela pasean tus mejores mascotas que NO llevas equipadas (las equipadas te siguen a ti).
-- Aforo = BaseCapacity + FarmLevel * CapacityPerLevel. FarmLevel se guarda en los datos del jugador y empieza en 0.
-- Para activar las mejoras en el futuro, rellena UpgradeCosts (monedas de cada nivel) y MaxLevel.
Config.PetFarm = {
	Plots = 4,
	BaseCapacity = 10,
	CapacityPerLevel = 5,
	MaxLevel = 0,          -- 0 = mejoras desactivadas de momento
	UpgradeCosts = {},     -- p.ej. { 50000, 500000, 5000000 }
}

Config.Training = {
	ClickGain = 1,        -- cada clic dentro de la zona: +1 (× multiplicador de mascotas y rebirths)
	EquipmentMult = 1.3,  -- usando un aparato de la zona: ×1,3
	EquipmentRange = 10,  -- distancia máxima al aparato para que cuente (anti-trampas)
}

-- ===================== FUSIÓN =====================
Config.Fusion = {
	Amount = 5,          -- 5 mascotas iguales (no doradas) ...
	GoldenMult = 1.5,    -- ... = 1 Dorada con mult * 1.5
}

-- ===================== LEADERBOARD GLOBAL =====================
Config.Leaderboard = {
	StoreName = "BestHeight_v1",
	Top = 10,
	Refresh = 60, -- segundos
	Pos = Vector3.new(-141, 11, -60),    -- pared oeste del Mercado
	LookAt = Vector3.new(-100, 11, -60), -- el cartel mira hacia la plaza del Mercado
}

-- ===================== GAMEPASSES =====================
-- Pon aquí los IDs reales de tus gamepasses. Con 0 la función es GRATIS (útil para probar en Studio).
Config.GamePasses = {
	AutoTrain = 0,
	AutoThrow = 0,
}
Config.AutoTrainInterval = 0.5 -- el auto entrena más lento que clicar a mano

-- ===================== MÚSICA AMBIENTAL (v0.7) =====================
-- Una pista por zona de la granja y por isla. El script Musica (StarterPlayerScripts) mira dónde estás y
-- cambia de pista con un fundido suave. Para cambiar una canción, sustituye el número del id.
-- Los ids de abajo son de la biblioteca de música con licencia que Roblox subió al Creator Store (pública y
-- gratis para cualquier juego). Si alguna no suena en tu juego, busca otra en Studio: Toolbox > Audio >
-- Music y pega aquí su número. id = 0 deja esa zona en silencio.
-- vol: volumen de esa pista (0-1) antes del volumen general.
Config.Musica = {
	Volume = 0.35,        -- volumen general de la música
	FadeTime = 2.5,       -- segundos del fundido entre pistas
	NightVolume = 0.75,   -- de noche la música de la granja baja un poco (× esto)
	CinematicDuck = 0.25, -- durante la cinemática de lanzamiento la música baja a este nivel (× volumen)
	Tracks = {
		-- Granja (Config.Map.Areas)
		Lobby         = { id = 1840777062, vol = 0.9 },  -- "Wonderment" (Dave Hewson): alegre, de bienvenida
		Mercado       = { id = 1840794448, vol = 0.8 },  -- "Hip Sway" (Paul Clarvis): animada, de tienda
		Entrenamiento = { id = 1840891751, vol = 0.9 },  -- "Rise Above" (Andy Clark): energía para entrenar
		Granjas       = { id = 1836658876, vol = 0.8 },  -- "Floating On Air" (Patrick Wilson): tranquila
		Noche         = { id = 1840892201, vol = 0.8 },  -- "Unwind Your Mind" (Andy Clark): la granja de noche
		-- Islas de los biomas (Config.Mundos)
		Desierto      = { id = 1836549181, vol = 0.9 },  -- "Beyond The Ganges" (Terry Oldfield): aire oriental
		Tundra        = { id = 1843471292, vol = 0.9 },  -- "Winter Longing" (Nick Hinton): fría y suave
		Volcan        = { id = 1840418714, vol = 0.8 },  -- "Dark Ambition" (Nick Bardoni): tensión, fuego
		Cosmos        = { id = 1836707689, vol = 0.9 },  -- "Star Birth" (Mark Cousins): espacial
	},
}

-- ===================== PREMIO DIARIO (v0.7) =====================
-- Un premio al día (se reinicia a las 00:00 UTC). Si entras días seguidos la racha sube; si te saltas un día,
-- vuelve al día 1. Tras el día 7 empieza otra vez.
-- coins: monedas fijas · throws: además, lo que ganarías en N lanzamientos con tu poder actual (así el premio
-- sirve igual al principio que al final del juego) · egg: abre gratis ese huevo de Config.Eggs.
Config.DailyRewards = {
	{ coins = 100,  throws = 10 },
	{ coins = 200,  throws = 15 },
	{ coins = 350,  throws = 20 },
	{ coins = 500,  throws = 30 },
	{ coins = 750,  throws = 40 },
	{ coins = 1000, throws = 60 },
	{ coins = 2000, throws = 100, egg = "Quimera" }, -- día 7: ¡Huevo Quimera gratis!
}

-- ===================== TUTORIAL (v0.7) =====================
-- Guía de 4 pasos para quien entra por primera vez (ir a entrenar, entrenar, lanzar y equipar).
-- Al acabarla se dan estas monedas (lo justo para comprar la Caja enseguida).
Config.Tutorial = { RewardCoins = 500, TrainGoal = 15 }

-- ===================== CÓDIGOS (v0.7) =====================
-- Códigos que puedes anunciar en el grupo o en la descripción del juego. Cada jugador puede usar cada uno
-- una vez. Se escriben en mayúsculas aquí (el jugador puede escribirlos como quiera).
-- coins: monedas · egg: huevo gratis · expires: os.time() en que caduca (nil = nunca)
Config.Codigos = {
	LANZAMIENTO = { coins = 1000 },
	SLOP        = { coins = 500 },
	QUIMERA     = { egg = "Quimera" },
}

-- ===================== AMIGOS (v0.7) =====================
-- Jugar con amigos da un extra al entrenamiento: +PerFriend por cada amigo en el servidor, hasta Max.
Config.FriendBoost = { PerFriend = 0.1, Max = 0.3 }

return Config
