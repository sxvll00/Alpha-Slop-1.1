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

Config.SyncInterval = 0.25 -- cada cuánto se mandan los datos al entrenar (agrupados, para no dar lag)
Config.TrainCooldown = 0.15

-- Garantía: si llevas tantos lanzamientos seguidos sin un Súper Raro o mejor, el siguiente es Súper Raro seguro.
Config.Pity = { Lanzamientos = 60 } -- segundos mínimos entre clics de entrenamiento (anti-autoclicker, ~6 clics/s)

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
-- Cada zona del pasillo tiene 6 criaturas: 2 Comunes, 2 Raras, 1 Súper Rara y 1 Mítica.
Config.Rarities = {
	Comun      = { tier = 0, label = "Común", color = Color3.fromRGB(200, 200, 200) },
	Raro       = { tier = 1, label = "Raro", color = Color3.fromRGB(80, 160, 255) },
	Epico      = { tier = 2, label = "Épico", color = Color3.fromRGB(170, 80, 255) },      -- (antiguo, ya no sale)
	SuperRaro  = { tier = 3, label = "Súper Raro", color = Color3.fromRGB(190, 70, 255) },
	Legendario = { tier = 3, label = "Legendario", color = Color3.fromRGB(255, 180, 40) }, -- (antiguo, ya no sale)
	Mitico     = { tier = 4, label = "Mítico", color = Color3.fromRGB(255, 60, 90) },
	Secreto    = { tier = 5, label = "Secreto", color = Color3.fromRGB(255, 43, 214) },
}

-- ===================== VARIANTES =====================
-- Cada criatura puede salir Normal, Gold, Diamante o Shiny. Cuanto más difícil, más dinero da.
-- peso: probabilidad relativa (85 + 10 + 4 + 1 = 100 → Shiny es un 1 %).
-- dinero: multiplica lo que la criatura genera por segundo en tu granja. stats: multiplica su bonus de entreno.
Config.Variants = {
	{ id = "Normal",   label = "Normal",   peso = 85, dinero = 1,  stats = 1,   icono = "",   color = Color3.fromRGB(230, 230, 230) },
	{ id = "Gold",     label = "Gold",     peso = 10, dinero = 3,  stats = 1.5, icono = "🥇", color = Color3.fromRGB(255, 205, 50) },
	{ id = "Diamante", label = "Diamante", peso = 4,  dinero = 10, stats = 2,   icono = "💎", color = Color3.fromRGB(90, 230, 255) },
	{ id = "Shiny",    label = "Shiny",    peso = 1,  dinero = 30, stats = 3,   icono = "🌈", color = Color3.fromRGB(255, 120, 230) },
	-- Solo sale de los huevos de evento (peso 0: nunca en un lanzamiento normal). rareza = % para el "1 entre X".
	{ id = "Evento",   label = "Festiva",  peso = 0,  dinero = 15, stats = 2.5, icono = "🎉", color = Color3.fromRGB(255, 140, 60), rareza = 0.5 },
}

-- ===================== DINERO DE LAS CRIATURAS =====================
-- Cada criatura que vive en tu granja da monedas por segundo:
--   dinero/s = PorRareza[rareza] × dinero de la zona × dinero de la variante
Config.Income = {
	PorRareza = { Comun = 1, Raro = 5, Epico = 8, SuperRaro = 25, Legendario = 25, Mitico = 120, Secreto = 500 },
	Intervalo = 1, -- cada cuántos segundos se cobra
}

-- ===================== ZONAS DEL PASILLO (biomas) =====================
-- El pasillo sale del norte del lobby. Te lanzas pisando el borde y, según lo lejos que llegues,
-- aterrizas en una zona y te toca una de SUS criaturas.
-- unlock: metros de lanzamiento para llegar a esa zona. reqAltura: metros para que la suerte "rinda" en ella.
-- dinero: multiplicador de lo que generan las criaturas de esa zona.
-- icon: emoji provisional. Cuando tengas imágenes propias pon "rbxassetid://123456" y la UI mostrará la imagen.
Config.Biomes = {
	{
		id = "Prado", nombre = "Prado", icon = "🌿", unlock = 0, reqAltura = 60, dinero = 1,
		color = Color3.fromRGB(110, 200, 80),
		pets = {
			{ name = "Conejo",         rarity = "Comun",     weight = 500, mult = 1.05, icon = "🐰" },
			{ name = "Oveja",          rarity = "Comun",     weight = 350, mult = 1.08, icon = "🐑" },
			{ name = "Zorro",          rarity = "Raro",      weight = 90,  mult = 1.18, icon = "🦊" },
			{ name = "Ciervo",         rarity = "Raro",      weight = 55,  mult = 1.25, icon = "🦌" },
			{ name = "Búho Sabio",     rarity = "SuperRaro", weight = 12,  mult = 1.55, icon = "🦉" },
			{ name = "Unicornio",      rarity = "Mitico",    weight = 1.5, mult = 2.20, icon = "🦄" },
		},
	},
	{
		id = "Selva", nombre = "Selva", icon = "🌴", unlock = 100, reqAltura = 250, dinero = 4,
		color = Color3.fromRGB(40, 150, 60),
		pets = {
			{ name = "Rana",           rarity = "Comun",     weight = 500, mult = 1.25, icon = "🐸" },
			{ name = "Loro",           rarity = "Comun",     weight = 350, mult = 1.30, icon = "🦜" },
			{ name = "Mono",           rarity = "Raro",      weight = 90,  mult = 1.50, icon = "🐒" },
			{ name = "Perezoso",       rarity = "Raro",      weight = 55,  mult = 1.60, icon = "🦥" },
			{ name = "Jaguar",         rarity = "SuperRaro", weight = 12,  mult = 2.10, icon = "🐆" },
			{ name = "Gorila Rey",     rarity = "Mitico",    weight = 1.5, mult = 3.20, icon = "🦍" },
		},
	},
	{
		id = "Desierto", nombre = "Desierto", icon = "🏜️", unlock = 400, reqAltura = 900, dinero = 15,
		color = Color3.fromRGB(235, 200, 120),
		pets = {
			{ name = "Escorpión",      rarity = "Comun",     weight = 500, mult = 1.60, icon = "🦂" },
			{ name = "Lagarto",        rarity = "Comun",     weight = 350, mult = 1.70, icon = "🦎" },
			{ name = "Camello",        rarity = "Raro",      weight = 90,  mult = 2.00, icon = "🐫" },
			{ name = "Serpiente",      rarity = "Raro",      weight = 55,  mult = 2.20, icon = "🐍" },
			{ name = "Escarabajo Sol", rarity = "SuperRaro", weight = 12,  mult = 3.00, icon = "🪲" },
			{ name = "Esfinge",        rarity = "Mitico",    weight = 1.5, mult = 4.80, icon = "🗿" },
		},
	},
	{
		id = "Tundra", nombre = "Tundra", icon = "❄️", unlock = 1500, reqAltura = 3500, dinero = 60,
		color = Color3.fromRGB(170, 225, 255),
		pets = {
			{ name = "Pingüino",       rarity = "Comun",     weight = 500, mult = 2.40, icon = "🐧" },
			{ name = "Foca",           rarity = "Comun",     weight = 350, mult = 2.60, icon = "🦭" },
			{ name = "Lobo Ártico",    rarity = "Raro",      weight = 90,  mult = 3.10, icon = "🐺" },
			{ name = "Oso Polar",      rarity = "Raro",      weight = 55,  mult = 3.40, icon = "🐻‍❄️" },
			{ name = "Yeti",           rarity = "SuperRaro", weight = 12,  mult = 4.80, icon = "🧊" },
			{ name = "Mamut Eterno",   rarity = "Mitico",    weight = 1.5, mult = 7.50, icon = "🦣" },
		},
	},
	{
		id = "Volcan", nombre = "Volcán", icon = "🌋", unlock = 6000, reqAltura = 14000, dinero = 250,
		color = Color3.fromRGB(255, 90, 40),
		pets = {
			{ name = "Salamandra",     rarity = "Comun",     weight = 500, mult = 3.80, icon = "🦎" },
			{ name = "Murciélago",     rarity = "Comun",     weight = 350, mult = 4.10, icon = "🦇" },
			{ name = "Golem de Lava",  rarity = "Raro",      weight = 90,  mult = 5.00, icon = "🪨" },
			{ name = "Cangrejo Magma", rarity = "Raro",      weight = 55,  mult = 5.50, icon = "🦀" },
			{ name = "Fénix",          rarity = "SuperRaro", weight = 12,  mult = 7.50, icon = "🔥" },
			{ name = "Dragón Rojo",    rarity = "Mitico",    weight = 1.5, mult = 12.0, icon = "🐉" },
		},
	},
	-- ===== Zonas nuevas (diciembre 2026): cada una ~3x más lejos, ~4x más dinero =====
	{
		id = "Piratas", nombre = "Isla Pirata", icon = "🏴‍☠️", unlock = 20000, reqAltura = 45000, dinero = 1000,
		color = Color3.fromRGB(60, 170, 230),
		pets = {
			{ name = "Loro Pirata", rarity = "Comun", weight = 500, mult = 6.0, icon = "🦜" },
			{ name = "Cangrejo Bucanero", rarity = "Comun", weight = 350, mult = 6.48, icon = "🦀" },
			{ name = "Mono Grumete", rarity = "Raro", weight = 90, mult = 7.8, icon = "🐒" },
			{ name = "Pulpo Corsario", rarity = "Raro", weight = 55, mult = 8.7, icon = "🐙" },
			{ name = "Capitán Calavera", rarity = "SuperRaro", weight = 12, mult = 12.0, icon = "💀" },
			{ name = "Kraken", rarity = "Mitico", weight = 1.5, mult = 19.2, icon = "🦑" },
		},
	},
	{
		id = "Zombis", nombre = "Cementerio Zombi", icon = "🧟", unlock = 65000, reqAltura = 150000, dinero = 4000,
		color = Color3.fromRGB(120, 200, 80),
		pets = {
			{ name = "Rata Zombi", rarity = "Comun", weight = 500, mult = 9.5, icon = "🐀" },
			{ name = "Cuervo Zombi", rarity = "Comun", weight = 350, mult = 10.26, icon = "🐦‍⬛" },
			{ name = "Gato Zombi", rarity = "Raro", weight = 90, mult = 12.35, icon = "🐈" },
			{ name = "Esqueleto", rarity = "Raro", weight = 55, mult = 13.78, icon = "💀" },
			{ name = "Momia", rarity = "SuperRaro", weight = 12, mult = 19.0, icon = "🧻" },
			{ name = "Dragón Zombi", rarity = "Mitico", weight = 1.5, mult = 30.4, icon = "🐲" },
		},
	},
	{
		id = "Fantasmas", nombre = "Mansión Fantasma", icon = "👻", unlock = 200000, reqAltura = 460000, dinero = 16000,
		color = Color3.fromRGB(160, 120, 255),
		pets = {
			{ name = "Fantasmita", rarity = "Comun", weight = 500, mult = 15.0, icon = "👻" },
			{ name = "Calabaza Embrujada", rarity = "Comun", weight = 350, mult = 16.2, icon = "🎃" },
			{ name = "Gato Negro", rarity = "Raro", weight = 90, mult = 19.5, icon = "🐈‍⬛" },
			{ name = "Vela Encantada", rarity = "Raro", weight = 55, mult = 21.75, icon = "🕯️" },
			{ name = "Espectro", rarity = "SuperRaro", weight = 12, mult = 30.0, icon = "🌫️" },
			{ name = "Rey Fantasma", rarity = "Mitico", weight = 1.5, mult = 48.0, icon = "👑" },
		},
	},
	{
		id = "Dulces", nombre = "Reino de Dulces", icon = "🍭", unlock = 650000, reqAltura = 1500000, dinero = 64000,
		color = Color3.fromRGB(255, 130, 200),
		pets = {
			{ name = "Osito de Gominola", rarity = "Comun", weight = 500, mult = 24.0, icon = "🧸" },
			{ name = "Cupcake", rarity = "Comun", weight = 350, mult = 25.92, icon = "🧁" },
			{ name = "Poni de Algodón", rarity = "Raro", weight = 90, mult = 31.2, icon = "🦄" },
			{ name = "Rana Caramelo", rarity = "Raro", weight = 55, mult = 34.8, icon = "🐸" },
			{ name = "Dragón de Chicle", rarity = "SuperRaro", weight = 12, mult = 48.0, icon = "🐉" },
			{ name = "Reina Pastel", rarity = "Mitico", weight = 1.5, mult = 76.8, icon = "🎂" },
		},
	},
	{
		id = "Abismo", nombre = "Abismo Marino", icon = "🌊", unlock = 2000000, reqAltura = 4600000, dinero = 256000,
		color = Color3.fromRGB(40, 110, 220),
		pets = {
			{ name = "Pez Linterna", rarity = "Comun", weight = 500, mult = 38.0, icon = "🐟" },
			{ name = "Medusa", rarity = "Comun", weight = 350, mult = 41.04, icon = "🪼" },
			{ name = "Caballito de Mar", rarity = "Raro", weight = 90, mult = 49.4, icon = "🐠" },
			{ name = "Tortuga Marina", rarity = "Raro", weight = 55, mult = 55.1, icon = "🐢" },
			{ name = "Tiburón Abisal", rarity = "SuperRaro", weight = 12, mult = 76.0, icon = "🦈" },
			{ name = "Leviatán", rarity = "Mitico", weight = 1.5, mult = 121.6, icon = "🐋" },
		},
	},
	{
		id = "Cristal", nombre = "Cueva de Cristal", icon = "💎", unlock = 6500000, reqAltura = 15000000, dinero = 1024000,
		color = Color3.fromRGB(90, 230, 255),
		pets = {
			{ name = "Topo Minero", rarity = "Comun", weight = 500, mult = 60.0, icon = "⛏️" },
			{ name = "Escarabajo Gema", rarity = "Comun", weight = 350, mult = 64.8, icon = "🪲" },
			{ name = "Tortuga Cristal", rarity = "Raro", weight = 90, mult = 78.0, icon = "🐢" },
			{ name = "Golem de Cristal", rarity = "Raro", weight = 55, mult = 87.0, icon = "🗿" },
			{ name = "Lobo Amatista", rarity = "SuperRaro", weight = 12, mult = 120.0, icon = "🐺" },
			{ name = "Dragón de Cristal", rarity = "Mitico", weight = 1.5, mult = 192.0, icon = "🐉" },
		},
	},
	{
		id = "Robots", nombre = "Ciudad Robot", icon = "🤖", unlock = 20000000, reqAltura = 46000000, dinero = 4096000,
		color = Color3.fromRGB(60, 240, 255),
		pets = {
			{ name = "Perro Robot", rarity = "Comun", weight = 500, mult = 95.0, icon = "🐕" },
			{ name = "Dron", rarity = "Comun", weight = 350, mult = 102.6, icon = "🛸" },
			{ name = "Tostadora Robot", rarity = "Raro", weight = 90, mult = 123.5, icon = "🍞" },
			{ name = "Araña Mecánica", rarity = "Raro", weight = 55, mult = 137.75, icon = "🕷️" },
			{ name = "Robot Ninja", rarity = "SuperRaro", weight = 12, mult = 190.0, icon = "🥷" },
			{ name = "Mega Mecha", rarity = "Mitico", weight = 1.5, mult = 304.0, icon = "🤖" },
		},
	},
	{
		id = "Galaxia", nombre = "Galaxia", icon = "🌌", unlock = 65000000, reqAltura = 150000000, dinero = 16384000,
		color = Color3.fromRGB(150, 90, 255),
		pets = {
			{ name = "Alien Blob", rarity = "Comun", weight = 500, mult = 150.0, icon = "👽" },
			{ name = "Gato Astronauta", rarity = "Comun", weight = 350, mult = 162.0, icon = "🐱" },
			{ name = "Estrellita", rarity = "Raro", weight = 90, mult = 195.0, icon = "⭐" },
			{ name = "Ovni", rarity = "Raro", weight = 55, mult = 217.5, icon = "🛸" },
			{ name = "Ballena Cósmica", rarity = "SuperRaro", weight = 12, mult = 300.0, icon = "🐳" },
			{ name = "Titán Nebuloso", rarity = "Mitico", weight = 1.5, mult = 480.0, icon = "🌌" },
		},
	},
	-- ===== 10 zonas más (diciembre 2026, parte 2): sus criaturas están en ReplicatedStorage.CriaturasZonas2 =====
	{
		id = "Pantano", nombre = "Pantano Tóxico", icon = "🐊", unlock = 200000000, reqAltura = 460000000, dinero = 65000000,
		color = Color3.fromRGB(120, 180, 60), mults = { Comun = 237, Raro = 331, SuperRaro = 474, Mitico = 632 },
		pets = {},
	},
	{
		id = "Samurai", nombre = "Templo Samurái", icon = "🏯", unlock = 650000000, reqAltura = 1500000000, dinero = 260000000,
		color = Color3.fromRGB(255, 140, 170), mults = { Comun = 375, Raro = 525, SuperRaro = 750, Mitico = 1001 },
		pets = {},
	},
	{
		id = "Oeste", nombre = "Lejano Oeste", icon = "🤠", unlock = 2000000000, reqAltura = 4600000000, dinero = 1050000000,
		color = Color3.fromRGB(215, 140, 70), mults = { Comun = 592, Raro = 828, SuperRaro = 1184, Mitico = 1580 },
		pets = {},
	},
	{
		id = "Dinos", nombre = "Valle Jurásico", icon = "🦖", unlock = 6500000000, reqAltura = 15000000000, dinero = 4200000000,
		color = Color3.fromRGB(100, 165, 75), mults = { Comun = 935, Raro = 1309, SuperRaro = 1870, Mitico = 2496 },
		pets = {},
	},
	{
		id = "Hongos", nombre = "Bosque de Setas", icon = "🍄", unlock = 20000000000, reqAltura = 46000000000, dinero = 16800000000,
		color = Color3.fromRGB(230, 70, 90), mults = { Comun = 1480, Raro = 2072, SuperRaro = 2960, Mitico = 3951 },
		pets = {},
	},
	{
		id = "Cielo", nombre = "Islas del Cielo", icon = "☁️", unlock = 65000000000, reqAltura = 150000000000, dinero = 67000000000,
		color = Color3.fromRGB(150, 210, 255), mults = { Comun = 2340, Raro = 3276, SuperRaro = 4680, Mitico = 6247 },
		pets = {},
	},
	{
		id = "Juguetes", nombre = "Taller de Juguetes", icon = "🧸", unlock = 200000000000, reqAltura = 460000000000, dinero = 268000000000,
		color = Color3.fromRGB(255, 190, 60), mults = { Comun = 3690, Raro = 5166, SuperRaro = 7380, Mitico = 9852 },
		pets = {},
	},
	{
		id = "Olimpo", nombre = "Monte Olimpo", icon = "⚡", unlock = 650000000000, reqAltura = 1500000000000, dinero = 1070000000000,
		color = Color3.fromRGB(255, 225, 130), mults = { Comun = 5830, Raro = 8161, SuperRaro = 11660, Mitico = 15566 },
		pets = {},
	},
	{
		id = "Arcoiris", nombre = "Dimensión Arcoíris", icon = "🌈", unlock = 2000000000000, reqAltura = 4600000000000, dinero = 4300000000000,
		color = Color3.fromRGB(255, 120, 220), mults = { Comun = 9200, Raro = 12880, SuperRaro = 18400, Mitico = 24564 },
		pets = {},
	},
	{
		id = "Vacio", nombre = "Agujero Negro", icon = "🕳️", unlock = 6500000000000, reqAltura = 15000000000000, dinero = 17000000000000,
		color = Color3.fromRGB(140, 70, 230), mults = { Comun = 14500, Raro = 20300, SuperRaro = 29000, Mitico = 38715 },
		pets = {},
	},
}

-- ===================== PASILLO DE LANZAMIENTO =====================
-- Sale del lado norte del lobby (-Z). Antes de entrar hay un BORDE brillante: al pisarlo te lanza solo.
-- Una barrera invisible impide entrar andando. Tras aterrizar vuelves al lobby a los TiempoEnZona segundos.
Config.Pasillo = {
	CentroX = 2.5,          -- centro del pasillo (alineado con el lobby)
	Ancho = 90,             -- ancho interior del pasillo
	LargoZona = 220,        -- largo de cada una de las 5 zonas
	InicioZ = -120,         -- empieza en la valla norte del lobby
	AltoMuro = 60,          -- muros de alrededor del mapa y del pasillo
	Baldosa = 12,           -- tamaño de cada cuadro del muro
	TiempoEnZona = 7,       -- segundos que te quedas en la zona antes de volver al lobby
	Retorno = Vector3.new(2.5, 0, -100), -- dónde apareces al volver (delante del borde)
	BaldosaSuelo = 15,      -- tamaño de los cuadros del suelo
	AnchoBorde = 36,        -- ancho del borde de despegue (el lobby tiene granero y huerto a los lados)
}

-- ===================== BARRA DE POTENCIA (montura) =====================
-- Al pisar el borde te montas en tu criatura y sale la barra: sube y baja y tienes que pararla lo más arriba posible.
-- mult multiplica la distancia del lanzamiento. size = parte de la barra que ocupa cada nivel (suman 1).
-- El servidor mide el tiempo entre PowerStart y PowerStop, así que no se puede hacer trampa desde el cliente.
Config.Power = {
	Period = 1.35,  -- segundos que tarda la barra en subir del todo
	Timeout = 12,   -- si no paras la barra en este tiempo, te bajas de la montura
	Levels = {
		{ name = "Flojo",      size = 0.22, mult = 0.50, color = Color3.fromRGB(150, 150, 160) },
		{ name = "Normal",     size = 0.18, mult = 0.70, color = Color3.fromRGB(110, 200, 255) },
		{ name = "Bien",       size = 0.15, mult = 0.85, color = Color3.fromRGB(90, 220, 120) },
		{ name = "Genial",     size = 0.13, mult = 1.00, color = Color3.fromRGB(190, 230, 60) },
		{ name = "Increíble",  size = 0.11, mult = 1.15, color = Color3.fromRGB(255, 210, 50) },
		{ name = "Épico",      size = 0.09, mult = 1.30, color = Color3.fromRGB(255, 140, 40) },
		{ name = "Legendario", size = 0.07, mult = 1.50, color = Color3.fromRGB(255, 70, 70) },
		{ name = "¡MÍTICO!",   size = 0.05, mult = 1.80, color = Color3.fromRGB(230, 80, 255) },
	},
}
-- Montura por defecto si todavía no tienes ninguna criatura
Config.MonturaInicial = { name = "Pollito Volador", icon = "🐤", rarity = "Comun", variant = "Normal" }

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

-- ===================== EVOLUCIÓN (traída de 1.1) =====================
-- Las criaturas equipadas ganan XP al entrenar y al lanzarte. Al llegar al nivel de evolución,
-- pagas monedas y pasa a la fase siguiente: nuevo modelo 3D con rasgos propios, más multiplicador y más monedas/s.
-- También puedes darle de comer un duplicado de su especie (sin equipar y fuera de la granja) para subirla rápido.
Config.Evolution = {
	MaxStage = 3,
	MaxLevel = 40,
	EvolveAt = { [1] = 10, [2] = 25 },      -- nivel necesario para pasar a la fase 2 y a la 3
	StageMult = { 1, 1.6, 2.5 },            -- multiplicador de entreno de cada fase
	StageIncome = { 1, 1.6, 2.5 },          -- monedas/s en la granja de cada fase
	LevelBonus = 0.01,                      -- +1 % por nivel
	CostSeconds = { [1] = 600, [2] = 2400 },-- coste de evolucionar = monedas/s de la criatura × esto
	MinCost = 500,
	XPPerTrain = 1,                         -- por clic de entreno, a cada criatura equipada
	XPPerThrow = 15,                        -- por lanzamiento, a cada criatura equipada
	XPPerFeed = 60,                         -- por duplicado comido: × (tier + 1) × fase del duplicado
	XPBase = 20,                            -- XP del nivel n al n+1 = XPBase + XPStep × n
	XPStep = 8,
	-- XP extra para TU MONTURA (la criatura que montas en el pasillo) al acabar la carrera:
	-- base + por estrella cogida + bonus si no te chocas + por nivel de la barra de potencia (1..8)
	XPMontura = { base = 35, porEstrella = 7, sinChoques = 35, porPotencia = 5 },
	-- Nombres de la fase 2 y 3 (la fase 1 es el nombre normal)
	Names = {
		["Conejo"] = { "Liebrón", "Liebre Rey" },
		["Oveja"] = { "Oveja Nube", "Carnero Celestial" },
		["Zorro"] = { "Zorro Bravo", "Kitsune" },
		["Ciervo"] = { "Ciervo Real", "Ciervo Ancestral" },
		["Búo Sabio"] = { "Búo Arcano", "Gran Búo Rúnico" },
		["Unicornio"] = { "Unicornio Estelar", "Alicornio" },
		["Pollito Volador"] = { "Gallito Volador", "Gallo Trueno" },
		["Rana"] = { "Rana Toro", "Rana Reina" },
		["Loro"] = { "Loro Tropical", "Guacamayo Real" },
		["Mono"] = { "Mono Travieso", "Rey Mono" },
		["Perezoso"] = { "Perezoso Musgo", "Perezoso Ancestral" },
		["Jaguar"] = { "Jaguar Guerrero", "Jaguar Sagrado" },
		["Gorila Rey"] = { "Gorila Emperador", "Gorila Coloso" },
		["Escorpión"] = { "Escorpión Duna", "Escorpión Rey" },
		["Lagarto"] = { "Lagarto Duna", "Dragón de Arena" },
		["Camello"] = { "Camello Nómada", "Camello Sultán" },
		["Serpiente"] = { "Cobra Real", "Serpiente Faraón" },
		["Escarabajo Sol"] = { "Escarabajo Aurum", "Escarabajo Ra" },
		["Esfinge"] = { "Esfinge Dorada", "Gran Esfinge" },
		["Pingüino"] = { "Pingüino Patinador", "Pingüino Emperador" },
		["Foca"] = { "Foca Glaciar", "Morsa Titán" },
		["Lobo Ártico"] = { "Lobo Ventisca", "Lobo Aurora" },
		["Oso Polar"] = { "Oso Glaciar", "Oso Boreal" },
		["Yeti"] = { "Yeti Glaciar", "Yeti Rey" },
		["Mamut Eterno"] = { "Mamut Glaciar", "Mamut Primigenio" },
		["Salamandra"] = { "Salamandra Brasa", "Salamandra Ígnea" },
		["Murciélago"] = { "Murciélago Brasa", "Vampiro de Lava" },
		["Golem de Lava"] = { "Golem Obsidiana", "Coloso de Lava" },
		["Cangrejo Magma"] = { "Cangrejo Volcán", "Cangrejo Titán" },
		["Fénix"] = { "Fénix Llama", "Fénix Eterno" },
		["Dragón Rojo"] = { "Dragón Llama", "Dragón Infernal" },
		-- Zonas nuevas (Piratas, Zombis, Fantasmas, Dulces, Abismo, Cristal, Robots, Galaxia)
		["Loro Pirata"] = { "Loro Contramaestre", "Loro Almirante" },
		["Cangrejo Bucanero"] = { "Cangrejo Corsario", "Cangrejo Capitán" },
		["Mono Grumete"] = { "Mono Marinero", "Mono Pirata Rey" },
		["Pulpo Corsario"] = { "Pulpo Filibustero", "Pulpo de los Siete Mares" },
		["Capitán Calavera"] = { "Capitán Maldito", "Capitán Fantasma" },
		["Kraken"] = { "Kraken Abisal", "Kraken Rey" },
		["Rata Zombi"] = { "Rata Pútrida", "Rata de la Cripta" },
		["Cuervo Zombi"] = { "Cuervo Sombrío", "Cuervo de la Muerte" },
		["Gato Zombi"] = { "Gato Resucitado", "Gato Nigromante" },
		["Esqueleto"] = { "Esqueleto Guerrero", "Rey Esqueleto" },
		["Momia"] = { "Momia Real", "Faraón Eterno" },
		["Dragón Zombi"] = { "Dragón Necrótico", "Dragón Lich" },
		["Fantasmita"] = { "Fantasma Juguetón", "Fantasma Mayor" },
		["Calabaza Embrujada"] = { "Calabaza Maldita", "Rey Calabaza" },
		["Gato Negro"] = { "Gato Brujo", "Gato de Medianoche" },
		["Vela Encantada"] = { "Candelabro Encantado", "Llama Eterna" },
		["Espectro"] = { "Espectro Errante", "Señor Espectral" },
		["Rey Fantasma"] = { "Emperador Fantasma", "Rey de las Almas" },
		["Osito de Gominola"] = { "Oso de Gominola", "Oso Gominola Gigante" },
		["Cupcake"] = { "Magdalena Real", "Tarta Suprema" },
		["Poni de Algodón"] = { "Poni Nube", "Pegaso de Algodón" },
		["Rana Caramelo"] = { "Rana Piruleta", "Rana Reina Dulce" },
		["Dragón de Chicle"] = { "Dragón Burbuja", "Dragón Golosina" },
		["Reina Pastel"] = { "Emperatriz Pastel", "Diosa del Azúcar" },
		["Pez Linterna"] = { "Pez Farol", "Pez Faro Abisal" },
		["Medusa"] = { "Medusa Brillante", "Medusa Reina" },
		["Caballito de Mar"] = { "Caballo de Mar", "Corcel Marino" },
		["Tortuga Marina"] = { "Tortuga Coral", "Tortuga Ancestral" },
		["Tiburón Abisal"] = { "Tiburón Sombra", "Megalodón" },
		["Leviatán"] = { "Leviatán Real", "Leviatán Primigenio" },
		["Topo Minero"] = { "Topo Excavador", "Topo Rey Minero" },
		["Escarabajo Gema"] = { "Escarabajo Rubí", "Escarabajo Diamante" },
		["Tortuga Cristal"] = { "Tortuga Geoda", "Tortuga Prisma" },
		["Golem de Cristal"] = { "Golem Prisma", "Coloso de Cristal" },
		["Lobo Amatista"] = { "Lobo Gema", "Lobo Prisma" },
		["Dragón de Cristal"] = { "Dragón Prisma", "Dragón Diamante" },
		["Perro Robot"] = { "Perro Cíber", "Perro Mecha" },
		["Dron"] = { "Dron Explorador", "Dron Guardián" },
		["Tostadora Robot"] = { "Tostadora Turbo", "Tostadora Suprema" },
		["Araña Mecánica"] = { "Araña Cíber", "Araña Titán" },
		["Robot Ninja"] = { "Ciber Ninja", "Ninja Omega" },
		["Mega Mecha"] = { "Giga Mecha", "Mecha Omega" },
		["Alien Blob"] = { "Alien Gelatina", "Alien Supremo" },
		["Gato Astronauta"] = { "Gato Cosmonauta", "Gato Comandante" },
		["Estrellita"] = { "Estrella Fugaz", "Supernova" },
		["Ovni"] = { "Platillo Volante", "Nave Nodriza" },
		["Ballena Cósmica"] = { "Ballena Estelar", "Ballena Galáctica" },
		["Titán Nebuloso"] = { "Titán Estelar", "Titán del Universo" },
		-- Exclusivas de evento
		["Cometín"] = { "Cometa Errante", "Gran Cometa" },
		["Lobo Meteoro"] = { "Lobo Supernova", "Lobo Galáctico" },
		["Dragón Estelar"] = { "Dragón Nebulosa", "Dragón Cosmos" },
		["Gato de la Fortuna"] = { "Gato del Tesoro", "Gato Emperador" },
		["Grifo Dorado"] = { "Grifo Solar", "Grifo Áureo" },
		["Toro Forzudo"] = { "Toro Titán", "Minotauro" },
		["Oso Campeón"] = { "Oso Leyenda", "Oso Inmortal" },
	},
}

-- ===================== MONEDAS =====================
-- Cada lanzamiento da monedas = max(1, floor(sqrt(puntuación) * CoinMult)). Sirven para huevos, boosts, comida, máquinas y granja.
Config.CoinMult = 1

-- ===================== OBJETOS LANZABLES =====================
-- luck: multiplica la suerte (se aplica DESPUÉS del tope MaxLuck). height: multiplica la altura.
-- ALPHA 1.4: YA NO SE VENDEN. La lista se queda porque ThrowableLevel guardado apunta aquí: quien compró alguno conserva su bonus.
Config.Throwables = {
	{ id = "Huevo",          icon = "🥚", cost = 0,         luck = 1.00, height = 1.00, color = Color3.fromRGB(255, 240, 200) },
	{ id = "Caja",           icon = "📦", cost = 500,       luck = 1.15, height = 1.10, color = Color3.fromRGB(160, 110, 60) },
	{ id = "Cofre",          icon = "💼", cost = 10000,     luck = 1.35, height = 1.25, color = Color3.fromRGB(200, 150, 40) },
	{ id = "Huevo Dorado",   icon = "🌟", cost = 250000,    luck = 1.60, height = 1.45, color = Color3.fromRGB(255, 210, 40) },
	{ id = "Meteorito",      icon = "☄️", cost = 10000000,  luck = 2.00, height = 1.75, color = Color3.fromRGB(120, 60, 200) },
	-- Nuevos (dic. 2026): SIEMPRE al final de la lista (ThrowableLevel guardado es un índice: no reordenar)
	{ id = "Cohete",         icon = "🚀", cost = 100000000,    luck = 2.40, height = 2.10, color = Color3.fromRGB(230, 70, 60) },
	{ id = "Planeta",        icon = "🪐", cost = 1000000000,   luck = 2.90, height = 2.50, color = Color3.fromRGB(240, 170, 90) },
	{ id = "Supernova",      icon = "💫", cost = 10000000000,  luck = 3.50, height = 3.00, color = Color3.fromRGB(255, 120, 220) },
	{ id = "Agujero Negro",  icon = "🕳️", cost = 100000000000, luck = 4.20, height = 3.60, color = Color3.fromRGB(40, 20, 70) },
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
	HalfX = 190, -- la valla va de -HalfX a HalfX (ALPHA 1.3: antes 150)
	HalfZ = 120,
	SurZ = 280, -- el mapa se alarga hacia el sur (de HalfZ a SurZ) para la segunda fila de granjas (ALPHA 1.3: antes 240)
	Areas = {
		Mercado       = { name = "Mercado",                icon = "🏪", center = Vector3.new(-102.5, 0, -60), size = Vector3.new(95, 0, 120) },
		Lobby         = { name = "Lobby",                  icon = "🏠", center = Vector3.new(2.5, 0, -60),    size = Vector3.new(115, 0, 120) },
		Entrenamiento = { name = "Zona de Entrenamiento",  icon = "🏋️", center = Vector3.new(105, 0, 0),       size = Vector3.new(90, 0, 240) },
		Granjas       = { name = "Granjas de Mascotas",    icon = "🐾", center = Vector3.new(-65, 0, 140),    size = Vector3.new(250, 0, 280) },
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

-- ===================== ZONAS DE ENTRENAMIENTO =====================
-- Solo entrenas una stat si estás DENTRO de su zona. Fuera de las zonas, los clics no dan nada.
-- Las tres están dentro de la Zona de Entrenamiento (derecha del mapa): la cascada al fondo en el centro,
-- el gimnasio a la izquierda (norte) y la pista de agilidad a la derecha (sur), entrando desde el lobby.
Config.Zones = {
	Fuerza   = { name = "Gimnasio de la Granja", icon = "💪", center = Vector3.new(107, 0, -80), size = Vector3.new(78, 0, 70) },
	Agilidad = { name = "Pista de Agilidad",     icon = "⚡", center = Vector3.new(107, 0, 80),  size = Vector3.new(78, 0, 70) },
	Dureza   = { name = "Cascada del Maestro",   icon = "🛡️", center = Vector3.new(123, 0, 0),   size = Vector3.new(50, 0, 84) },
}

-- ===================== GRANJAS DE MASCOTAS =====================
-- Cada jugador recibe una parcela al entrar (hay Plots parcelas; si el servidor está lleno, se queda sin granja).
-- Pon el "Max Players" del juego igual a Plots para que todo el mundo tenga la suya.
-- Aforo = BaseCapacity + FarmLevel * CapacityPerLevel. FarmLevel se guarda en los datos del jugador y empieza en 0.
-- Para activar las mejoras en el futuro, rellena UpgradeCosts (monedas de cada nivel) y MaxLevel.
Config.PetFarm = {
	Plots = 8,     -- fase K: 2 filas de 4 (antes 4)
	Columnas = 4,  -- parcelas por fila
	-- ALPHA 1.3: cada parcela sigue midiendo 46,5 x 105 (no cambia nada de lo guardado); solo se separan.
	AnchoParcela = 46.5,
	FilaZ = 140,   -- distancia entre filas (antes 120): deja un paseo de 35 studs entre la fila 1 y la 2
	BaseCapacity = 10,
	CapacityPerLevel = 2,  -- aforo 10 → 12 → 14 → 16 → 18 → 20 (antes de 5 en 5)
	MaxLevel = 5,          -- F6: mejoras activadas (cartel "🐾 N" de tu parcela → Mejorar granja). 0 = desactivadas
	UpgradeCosts = { 2500, 15000, 75000, 300000, 1200000 }, -- monedas de cada nivel (aforo 10 → 12 → 14 → 16 → 18 → 20)
	AutoPlace = true,      -- las mascotas nuevas entran solas en la granja si hay hueco
}

Config.Training = {
	ClickGain = 1,        -- cada clic dentro de la zona: +1 (× multiplicador de mascotas y rebirths)
	EquipmentMult = 1.3,  -- usando un aparato de la zona: ×1,3
	EquipmentRange = 10,  -- distancia máxima al aparato para que cuente (anti-trampas)
}

-- ===================== ⛏️ RANGOS DE LAS MÁQUINAS (minerales) =====================
-- Cada stat tiene su rango de máquina (Fuerza = banca/dominadas/neumático, Agilidad = cinta/yoga/escalera,
-- Dureza = sentadilla/cascada/Maestro/tronco). Empiezas en Hierro y lo mejoras con monedas.
-- Lo que ganas en un aparato = clic × EquipmentMult × mult del rango. Coste y ganancia suben exponencialmente:
--   mult  = Base ^ (rango - 1)          →  1 · 2,5 · 6,3 · 15,6 · 39 · 98
--   coste = Coste × Crece ^ (rango - 2) →  1K · 16K · 256K · 4,1M · 65,5M
Config.Maquinas = {
	Base = 2.5,
	Coste = 1000,
	Crece = 16,
	Rangos = {
		{ id = "Hierro",    nombre = "Hierro",    icono = "⛓️", color = Color3.fromRGB(150, 150, 158), color2 = Color3.fromRGB(95, 95, 105),   material = Enum.Material.Metal },
		{ id = "Bronce",    nombre = "Bronce",    icono = "🥉", color = Color3.fromRGB(214, 134, 66),  color2 = Color3.fromRGB(140, 80, 35),   material = Enum.Material.Metal },
		{ id = "Plata",     nombre = "Plata",     icono = "🥈", color = Color3.fromRGB(215, 222, 232), color2 = Color3.fromRGB(140, 150, 165), material = Enum.Material.Foil },
		{ id = "Platino",   nombre = "Platino",   icono = "💿", color = Color3.fromRGB(200, 235, 245), color2 = Color3.fromRGB(110, 170, 190), material = Enum.Material.Foil },
		{ id = "Esmeralda", nombre = "Esmeralda", icono = "💚", color = Color3.fromRGB(40, 215, 120),  color2 = Color3.fromRGB(10, 120, 70),   material = Enum.Material.Glass },
		{ id = "Diamante",  nombre = "Diamante",  icono = "💎", color = Color3.fromRGB(120, 235, 255), color2 = Color3.fromRGB(60, 140, 255),  material = Enum.Material.Glass },
		-- Progresión ampliada (hasta trillones de stats). Los 6 primeros no cambian: los datos guardados siguen igual.
		{ id = "Rubi",      nombre = "Rubí",      icono = "❤️", color = Color3.fromRGB(235, 40, 70),   color2 = Color3.fromRGB(140, 10, 35),   material = Enum.Material.Glass },
		{ id = "Zafiro",    nombre = "Zafiro",    icono = "🔷", color = Color3.fromRGB(40, 90, 255),   color2 = Color3.fromRGB(15, 40, 150),   material = Enum.Material.Glass },
		{ id = "Amatista",  nombre = "Amatista",  icono = "🔮", color = Color3.fromRGB(170, 80, 255),  color2 = Color3.fromRGB(90, 30, 160),   material = Enum.Material.Glass },
		{ id = "Obsidiana", nombre = "Obsidiana", icono = "🖤", color = Color3.fromRGB(60, 50, 80),    color2 = Color3.fromRGB(20, 15, 30),    material = Enum.Material.Glass },
		{ id = "Cosmico",   nombre = "Cósmico",   icono = "🌌", color = Color3.fromRGB(110, 70, 255),  color2 = Color3.fromRGB(255, 80, 200),  material = Enum.Material.Neon },
		{ id = "Divino",    nombre = "Divino",    icono = "👑", color = Color3.fromRGB(255, 225, 120), color2 = Color3.fromRGB(255, 160, 40),  material = Enum.Material.Neon },
	},
	BaseAlto = 6, -- a partir de Rubí cada rango multiplica x6 (Hierro…Diamante siguen siendo x2,5 cada uno)
}
-- mult: 1 · 2,5 · 6,3 · 15,6 · 39 · 98 | 586 · 3,5K · 21K · 127K · 760K · 4,6M
-- coste (Crece x16): … 65,5M (Diamante) · 1,05B · 16,8B · 268B · 4,3T · 68,7T · 1,1Qa
function Config.MaquinaMult(rango)
	local r = math.clamp(rango or 1, 1, #Config.Maquinas.Rangos)
	local M = Config.Maquinas
	if r <= 6 then
		return M.Base ^ (r - 1)
	end
	return M.Base ^ 5 * M.BaseAlto ^ (r - 6)
end
function Config.MaquinaCoste(rango) -- coste de pasar de (rango - 1) a rango
	if rango < 2 or rango > #Config.Maquinas.Rangos then
		return nil
	end
	return math.floor(Config.Maquinas.Coste * Config.Maquinas.Crece ^ (rango - 2))
end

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
	AutoTrain = 2121031788, -- pase "Auto-entrenar" 199 R$
	AutoThrow = 2125180262, -- pase "Auto-lanzar" 199 R$
}
Config.AutoTrainInterval = 0.5 -- el auto entrena más lento que clicar a mano

-- ===================== AMBIENTE (cielo, tiempo, animaciones) =====================
-- StarterPlayerScripts/Ambiente: hora del día, tiempo (lluvia, tormenta...) y postprocesado.
-- ServerScriptService/AmbienteMapa: terreno y luz base. StarterPlayerScripts/AmbientFX: todo lo que se mueve.
Config.Ambiente = {
	-- Ciclo de día y noche (lo usa el script Ambiente)
	DayLength = 720,         -- segundos de un día completo (12 min)
	DayShare = 0.85,         -- parte del ciclo que es de día (F1 v2: antes 0.72; menos noche, el mapa se ve mejor)
	-- Tiempo: cada WeatherSlot segundos se sortea uno con estos pesos; el cambio tarda Transition segundos
	Weights = { Despejado = 52, Nublado = 22, Lluvia = 12, Tormenta = 6, Niebla = 8 },
	WeatherSlot = 240,
	Transition = 35,
	RainSoundId = 9112843398,    -- P4: "Porch Rain 2 (SFX)" de ProSoundEffects (gratis, en bucle); 0 = sin sonido
	ThunderSoundId = 9113169432, -- P4: "Artillery Distant 2 (SFX)" de ProSoundEffects (su ficha dice: sirve de trueno)
	BirdsSoundId = 9112748456,   -- P4: "Birds Exterior Ambience 6 (SFX)" de ProSoundEffects: pájaros de día con buen tiempo
	-- Mapa y animaciones (AmbienteMapa y AmbientFX)
	Latitud = 38,            -- inclinación del sol
	Viento = Vector3.new(6, 0, -3), -- dirección base del balanceo de árboles y banderines
	DistanciaAnim = 260,     -- más lejos de esto no se anima nada (rendimiento)
	Mariposas = true,
	Pajaros = true,
	Vineta = 0.82,           -- 1 = sin viñeta; 0.8 = viñeta suave en los bordes
	Profundidad = false,     -- desenfoque de lo lejano (DepthOfField). Apagado: hacía halos y borrones en agua, cristal, partículas y carteles
}

-- ===================== CUERPO: los músculos crecen con tus stats =====================
-- Los niveles salen de log10(stat): 1 = 10, 3 = 1.000, 6 = 1.000.000. "Max" es el nivel en el que llegas al tope visual.
Config.Fisico = {
	MaxNivel = 7,            -- a 10 M de una stat su efecto visual está al máximo
	-- Escala del cuerpo (solo avatares R15): 1 = normal
	AnchoFuerza = 0.32,      -- espalda y hombros anchos con la Fuerza
	AnchoDureza = 0.22,      -- tronco macizo con la Dureza
	FondoFuerza = 0.25,
	FondoDureza = 0.30,
	AlturaDureza = 0.10,
	AlturaAgilidad = 0.06,
	-- Velocidad al andar: 16 normal, sube con la Agilidad
	VelocidadBase = 16,
	VelocidadExtra = 22,     -- a nivel máximo de Agilidad: 16 + 22
	SaltoExtra = 12,         -- JumpPower extra a nivel máximo de Agilidad
}

-- ===================== PROGRESIÓN: nivel, combo, eventos y ruleta =====================
Config.Progresion = {
	-- 💫 NIVEL DE JUGADOR: XP por entrenar y lanzar. XP para subir del nivel n: Base * n^Exp
	XPBase = 40,
	XPExp = 1.55,
	XPEntrenar = 1,          -- por cada clic que entrena
	XPLanzar = 12,           -- por cada lanzamiento
	XPRareza = { Comun = 0, Raro = 10, Epico = 40, SuperRaro = 150, Legendario = 150, Mitico = 600, Secreto = 5000 },
	MonedasNivel = 25,       -- monedas al subir: MonedasNivel * nivel^1.6
	MaxNivel = 200,

	-- 🔥 COMBO DE ENTRENAMIENTO: clics seguidos (menos de VentanaCombo s entre ellos) suben el combo
	VentanaCombo = 1.25,
	ComboMax = 60,
	ComboBonusMax = 1.0,     -- a combo máximo entrenas x2 (1 + 1.0)
	ComboHitos = { 10, 25, 45, 60 },

	-- 🌠 EVENTOS GLOBALES: cada Intervalo s empieza uno durante Duracion s, para todo el servidor
	EventoIntervalo = 180,   -- 2 min de evento + 3 min de pausa = un evento NUEVO cada 5 minutos (antes 600: cada 12 min)
	EventoDuracion = 120,    -- dura 2 minutos
	Eventos = {
		{ id = "HoraDorada",  nombre = "✨ HORA DORADA", desc = "x2 suerte en los lanzamientos", suerte = 2, entreno = 1,
			color = Color3.fromRGB(255, 200, 60) },
		{ id = "Meteoritos",  nombre = "☄️ LLUVIA DE METEORITOS", desc = "x2 entrenamiento y x1,5 suerte", suerte = 1.5, entreno = 2,
			color = Color3.fromRGB(150, 110, 255) },
		{ id = "Fiebre",      nombre = "🔥 FIEBRE DEL GIMNASIO", desc = "x3 entrenamiento", suerte = 1, entreno = 3,
			color = Color3.fromRGB(255, 90, 60) },
	},

	-- 🎡 RULETA DE LA SUERTE (lobby): una tirada gratis cada RuletaEspera segundos (15 min)
	RuletaEspera = 900,      -- 15 minutos entre tiradas (también en Studio)
	RuletaGiro = 6.5,        -- lo que tarda en girar la rueda
	-- Premios (8 sectores, en orden de la rueda). peso = probabilidad relativa.
	-- tipo: "monedas" (cantidad = segundos de tus ganancias actuales, mínimo minimo), "suerte"/"entreno" (boost x2 durante seg),
	--       "stats" (cantidad = clics de entrenamiento gratis en las 3 stats), "mascota" (una mascota de tu bioma con suerte x3)
	Premios = {
		{ nombre = "Monedas",     icono = "💰", tipo = "monedas", cantidad = 60,  minimo = 50,   peso = 26, color = Color3.fromRGB(255, 200, 50) },
		{ nombre = "x2 Suerte",   icono = "🍀", tipo = "suerte",  seg = 300,                       peso = 14, color = Color3.fromRGB(60, 210, 110) },
		{ nombre = "Stats",       icono = "💪", tipo = "stats",   cantidad = 40,                   peso = 18, color = Color3.fromRGB(255, 100, 80) },
		{ nombre = "x2 Entreno",  icono = "⚡", tipo = "entreno", seg = 300,                       peso = 14, color = Color3.fromRGB(40, 190, 255) },
		{ nombre = "Monedas x5",  icono = "💎", tipo = "monedas", cantidad = 300, minimo = 250,  peso = 8,  color = Color3.fromRGB(80, 230, 255) },
		{ nombre = "Mascota",     icono = "🥚", tipo = "mascota",                                   peso = 8,  color = Color3.fromRGB(255, 120, 200) },
		{ nombre = "Stats x5",    icono = "🏋️", tipo = "stats",   cantidad = 200,                  peso = 7,  color = Color3.fromRGB(180, 110, 255) },
		{ nombre = "¡JACKPOT!",   icono = "👑", tipo = "monedas", cantidad = 1500, minimo = 1000, peso = 2,  color = Color3.fromRGB(255, 70, 90) },
	},
}
table.insert(Config.Progresion.Eventos, { id = "Festival", nombre = "🎉 FESTIVAL DE CRIATURAS", desc = "x2 monedas y huevos de evento por el lobby",
	suerte = 1.25, entreno = 1, monedas = 2, color = Color3.fromRGB(255, 140, 60) })

-- ===================== 🌠 EVENTOS TEMÁTICOS =====================
-- Cada evento tiene su anuncio animado, su ambiente (color del cielo y partículas) y su HUEVO EXCLUSIVO
-- con criaturas que solo salen ahí (Config.EventBiomes). Lo lleva ServerScriptService/EventosTematicos + StarterPlayerScripts/EventosCliente.
--   huevo: estilo 3D de HuevosModelo · bioma: criaturas exclusivas · lema: frase del anuncio
--   Meteoritos: caen meteoritos por el lobby; los normales dejan fragmentos de monedas y unos pocos traen un huevo dentro.
--   HoraDorada: llueven monedas doradas por el lobby y aparecen huevos solares en rayos de sol.
--   Fiebre: huevos de llama en la Zona de Entrenamiento (¡a entrenar!) y fuego en el gimnasio.
--   Festival: huevos de fiesta por el lobby (FichasEvento) y fuegos artificiales.
Config.EventosTema = {
	Meteoritos = { huevo = "Meteorito", huevoNombre = "☄️ Huevo Meteorito", bioma = "Crater", lema = "¡Caen huevos del cielo con criaturas de otro mundo!",
		color = Color3.fromRGB(150, 110, 255), color2 = Color3.fromRGB(255, 150, 60), icono = "☄️",
		cadaMeteoro = { 1.2, 2.6 }, huevosPorEvento = 4, maxHuevos = 2, fragmentoSeg = 25, fragmentoMin = 40 },
	HoraDorada = { huevo = "Solar", huevoNombre = "🌞 Huevo Solar", bioma = "Tesoro", lema = "¡Llueve oro! Coge las monedas y busca los huevos solares",
		color = Color3.fromRGB(255, 205, 60), color2 = Color3.fromRGB(255, 245, 190), icono = "✨",
		monedasLobby = 10, monedaSeg = 8, monedaMin = 25, huevosPorEvento = 3, maxHuevos = 2 },
	Fiebre = { huevo = "Llama", huevoNombre = "🔥 Huevo de Llama", bioma = "Gimnasio", lema = "¡A entrenar! Huevos de llama en la Zona de Entrenamiento",
		color = Color3.fromRGB(255, 90, 50), color2 = Color3.fromRGB(255, 210, 60), icono = "🔥",
		huevosPorEvento = 4, maxHuevos = 2 },
	Festival = { huevo = "Evento", huevoNombre = "🎉 Huevo de Evento", lema = "¡Fiesta en el lobby! Coge los huevos de colores",
		color = Color3.fromRGB(255, 140, 60), color2 = Color3.fromRGB(255, 90, 170), icono = "🎉" },
}
-- Huevo exclusivo de evento: suerte y variantes (las criaturas salen de su bioma de evento)
Config.HuevoExclusivo = { suerte = 1, variantes = 3 }

-- Criaturas EXCLUSIVAS de evento. No están en el pasillo: solo salen de los huevos del evento.
-- Tienen los mismos campos que los biomas (unlock/reqAltura no se usan). dinero: multiplicador de monedas/s.
Config.EventBiomes = {
	{ id = "Crater", nombre = "Cráter Estelar", icon = "☄️", unlock = 0, reqAltura = 1, dinero = 25, evento = "Meteoritos",
		color = Color3.fromRGB(150, 110, 255),
		pets = {
			{ name = "Cometín",        rarity = "Raro",      weight = 70, mult = 3.0,  icon = "☄️" },
			{ name = "Lobo Meteoro",   rarity = "SuperRaro", weight = 25, mult = 5.0,  icon = "🌠" },
			{ name = "Dragón Estelar", rarity = "Mitico",    weight = 5,  mult = 9.0,  icon = "🌌" },
		},
	},
	{ id = "Tesoro", nombre = "Tesoro del Sol", icon = "🌞", unlock = 0, reqAltura = 1, dinero = 25, evento = "HoraDorada",
		color = Color3.fromRGB(255, 205, 60),
		pets = {
			{ name = "Gato de la Fortuna", rarity = "SuperRaro", weight = 85, mult = 5.0, icon = "🐱" },
			{ name = "Grifo Dorado",       rarity = "Mitico",    weight = 15, mult = 9.0, icon = "🦅" },
		},
	},
	{ id = "Gimnasio", nombre = "Gimnasio de Fuego", icon = "🔥", unlock = 0, reqAltura = 1, dinero = 25, evento = "Fiebre",
		color = Color3.fromRGB(255, 90, 50),
		pets = {
			{ name = "Toro Forzudo", rarity = "SuperRaro", weight = 85, mult = 5.0, icon = "🐂" },
			{ name = "Oso Campeón",  rarity = "Mitico",    weight = 15, mult = 9.0, icon = "🐻" },
		},
	},
}

-- ===================== 🛒 TIENDA (fase 3) =====================
-- Precios en monedas: se escalan con lo que ganas (precio = max(minimo, ingreso/s × segIngreso)), así nunca se quedan baratos.
Config.Tienda = {
	Boosts = {
		{ id = "Suerte",  attr = "BoostSuerte",  nombre = "🍀 x2 Suerte",  desc = "Mejores criaturas al lanzar", seg = 600, minimo = 400, segIngreso = 240, color = Color3.fromRGB(70, 210, 110) },
		{ id = "Entreno", attr = "BoostEntreno", nombre = "⚡ x2 Entreno", desc = "Ganas el doble de stats",     seg = 600, minimo = 300, segIngreso = 180, color = Color3.fromRGB(255, 200, 60) },
		{ id = "Monedas", attr = "BoostMonedas", nombre = "💰 x2 Monedas", desc = "Granja y lanzamientos x2",    seg = 600, minimo = 500, segIngreso = 300, color = Color3.fromRGB(255, 170, 40) },
	},
	MaxBoostSeg = 3600, -- como mucho se acumula 1 hora
	-- 🍖 COMIDA: da XP a cada criatura equipada (suben de nivel y evolucionan antes). Precio = max(minimo, ingreso/s × segIngreso).
	Comida = {
		{ id = "Manzana",      nombre = "Manzana",          icono = "🍎", desc = "+40 XP a cada criatura equipada",   xp = 40,   minimo = 120,   segIngreso = 30,   color = Color3.fromRGB(255, 90, 90) },
		{ id = "Zanahoria",    nombre = "Zanahoria Dorada", icono = "🥕", desc = "+120 XP a cada criatura equipada",  xp = 120,  minimo = 400,   segIngreso = 90,   color = Color3.fromRGB(255, 170, 50) },
		{ id = "Pescado",      nombre = "Pescado Fresco",   icono = "🐟", desc = "+300 XP a cada criatura equipada",  xp = 300,  minimo = 1200,  segIngreso = 220,  color = Color3.fromRGB(90, 190, 255) },
		{ id = "Filete",       nombre = "Filete Jugoso",    icono = "🍖", desc = "+800 XP a cada criatura equipada",  xp = 800,  minimo = 4000,  segIngreso = 600,  color = Color3.fromRGB(230, 110, 80) },
		{ id = "Pastel",       nombre = "Pastel Mágico",    icono = "🎂", desc = "+2.000 XP a cada criatura equipada", xp = 2000, minimo = 15000, segIngreso = 1500, color = Color3.fromRGB(255, 140, 220) },
		{ id = "FrutaEstelar", nombre = "Fruta Estelar",    icono = "🌟", desc = "+6.000 XP a cada criatura equipada", xp = 6000, minimo = 60000, segIngreso = 4500, color = Color3.fromRGB(190, 130, 255) },
	},
	-- Huevos exclusivos: tiran de tu mejor zona desbloqueada con más suerte y mejores variantes.
	-- suerte: multiplica la suerte; variantes: multiplica el peso de Gold/Diamante/Shiny; minRareza: tier mínimo garantizado.
	Huevos = {
		{ id = "Brillante", nombre = "✨ Huevo Brillante", desc = "x3 suerte · variantes x2",            suerte = 3,  variantes = 2, minRareza = 0, minimo = 800,   segIngreso = 400,  color = Color3.fromRGB(120, 220, 255) },
		{ id = "Dorado",    nombre = "🥇 Huevo Dorado",    desc = "x8 suerte · variantes x4 · Raro+",     suerte = 8,  variantes = 4, minRareza = 1, minimo = 4000,  segIngreso = 1500, color = Color3.fromRGB(255, 205, 50) },
		{ id = "Cosmico",   nombre = "🌌 Huevo Cósmico",   desc = "x20 suerte · variantes x8 · Súper Raro+", suerte = 20, variantes = 8, minRareza = 3, minimo = 25000, segIngreso = 6000, color = Color3.fromRGB(170, 90, 255) },
	},
	-- ALPHA 1.4: cuántos huevos se pueden abrir o regalar de una vez, y si hay que estar junto a la incubadora para comprarlos.
	Cantidades = { 1, 3, 10, 50 },
	HuevosSoloEnIncubadora = false, -- true = como antes: solo se compran al lado de la incubadora
	-- Huevo de evento: solo durante un evento. Se abre gratis con fichas (se recogen en el lobby) o pagando monedas.
	HuevoEvento = { nombre = "🎉 Huevo de Evento", desc = "Siempre variante Festiva 🎉 · x5 suerte", suerte = 5, minimo = 1500, segIngreso = 600,
		color = Color3.fromRGB(255, 140, 60) },
	FichasLobby = 6,      -- huevos de evento que aparecen a la vez por el lobby durante un evento
	FichasCada = 25,      -- segundos entre oleadas
	-- Productos de Robux (Developer Products). id = 0 → desactivado fuera de Studio (en Studio se regala para probar).
	-- Para activarlos: crea el producto en el Creator Hub (Monetización > Developer Products) y pon aquí su id.
	Robux = {
		{ key = "Monedas",  id = 3745940445, robux = 49,  nombre = "💰 Saco de monedas", desc = "30 min de lo que ganas (mín. 5.000)", tipo = "monedas", seg = 1800, minimo = 5000 },
		{ key = "Suerte",   id = 3745940558, robux = 99,  nombre = "🍀 x2 Suerte 1 h",   desc = "Una hora de suerte doble",            tipo = "boost", boost = "Suerte", seg = 3600 },
		{ key = "Monedas2", id = 3745940563, robux = 99,  nombre = "💰 x2 Monedas 1 h",  desc = "Una hora de monedas dobles",          tipo = "boost", boost = "Monedas", seg = 3600 },
		{ key = "Cosmico",  id = 3745940570, robux = 149, nombre = "🌌 Huevo Cósmico",   desc = "Un huevo Cósmico sin gastar monedas",  tipo = "huevo", huevo = "Cosmico" },
	},
	Trade = { MaxPorLado = 4, Espera = 3, Distancia = 0 }, -- Distancia 0 = desde cualquier sitio del servidor
}

-- ===== Criaturas nuevas (ReplicatedStorage.CriaturasNuevas): se añaden a cada zona =====
do
	local ok, Nuevas = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("CriaturasNuevas", 5)) end)
	if ok and type(Nuevas) == "table" then
		local PESO = { Comun = { 420, 300 }, Raro = { 70, 45 }, SuperRaro = { 9, 6 }, Mitico = { 1 }, Secreto = { 0.12 } }
		local SUBE = { Comun = { 1.03, 1.06 }, Raro = { 1.04, 1.08 }, SuperRaro = { 1.08, 1.15 }, Mitico = { 1.2 } }
		local porZona = {}
		for _, b in ipairs(Config.Biomes) do
			porZona[b.id] = b
		end
		local cuenta = {}
		for _, s in ipairs(Nuevas) do
			local b = porZona[s.z]
			if b and Config.Rarities[s.r] then
				local key = s.z .. "|" .. s.r
				cuenta[key] = (cuenta[key] or 0) + 1
				local n = cuenta[key]
				local base, mitico = nil, 1
				if b.mults then
					base, mitico = b.mults[s.r], b.mults.Mitico or 1
				end
				for _, p in ipairs(b.pets) do
					if p.rarity == s.r and not p.nuevo then
						base = math.max(base or 0, p.mult)
					end
					if p.rarity == "Mitico" and not p.nuevo then
						mitico = math.max(mitico, p.mult)
					end
				end
				local mult
				if s.r == "Secreto" then
					mult = mitico * 1.8
				else
					local sube = SUBE[s.r] or { 1.05 }
					mult = (base or mitico) * (sube[math.min(n, #sube)] or 1.05)
				end
				mult = math.floor(mult * 100 + 0.5) / 100
				local pesos = PESO[s.r] or { 1 }
				table.insert(b.pets, { name = s.n, rarity = s.r, weight = pesos[math.min(n, #pesos)], mult = mult, icon = s.i, nuevo = true })
			end
		end
		-- Orden por rareza (estable): la última es siempre la más rara
		for _, b in ipairs(Config.Biomes) do
			local idx = {}
			for i, p in ipairs(b.pets) do
				idx[p] = i
			end
			table.sort(b.pets, function(x, y)
				local tx, ty = Config.Rarities[x.rarity].tier, Config.Rarities[y.rarity].tier
				if tx ~= ty then
					return tx < ty
				end
				return idx[x] < idx[y]
			end)
		end
	else
		warn("[Config] No se pudieron cargar las criaturas nuevas:", Nuevas)
	end
end

-- =====================================================================
-- 🏡 DECORACIÓN DE LA GRANJA (fase I): se compra con monedas en Tienda+ > Granja, una vez cada una, y se guarda
-- en data.DecoGranja = { [id] = true }. Es solo decorado: no cambia ingresos ni aforo. PetFarms la coloca en tu
-- parcela (cada id tiene su sitio fijo) y desaparece cuando te vas del servidor, como tus criaturas.
-- =====================================================================
Config.DecoGranja = {
	{ id = "Flores", nombre = "Jardineras", icono = "🌷", precio = 400, color = Color3.fromRGB(255, 120, 170),
		desc = "Dos jardineras de flores en la entrada" },
	{ id = "Bancos", nombre = "Bancos", icono = "🪑", precio = 1200, color = Color3.fromRGB(200, 140, 90),
		desc = "Para sentarte a ver a tus criaturas" },
	{ id = "Farolas", nombre = "Farolas", icono = "🏮", precio = 2500, color = Color3.fromRGB(255, 210, 110),
		desc = "Cuatro farolas que se encienden de noche" },
	{ id = "Arco", nombre = "Arco de flores", icono = "🌸", precio = 6000, color = Color3.fromRGB(255, 150, 200),
		desc = "Un arco florido en la entrada" },
	{ id = "Arboles", nombre = "Árboles", icono = "🌳", precio = 10000, color = Color3.fromRGB(90, 200, 90),
		desc = "Tres árboles frondosos" },
	{ id = "Estanque", nombre = "Estanque", icono = "🐸", precio = 30000, color = Color3.fromRGB(80, 170, 255),
		desc = "Un estanque con nenúfares" },
	{ id = "Fuente", nombre = "Fuente", icono = "⛲", precio = 120000, color = Color3.fromRGB(120, 210, 255),
		desc = "Fuente de mármol en el centro" },
	{ id = "Estatua", nombre = "Trofeo dorado", icono = "🏆", precio = 600000, color = Color3.fromRGB(255, 200, 60),
		desc = "Un trofeo gigante de oro: ¡presume!" },
}

return Config
