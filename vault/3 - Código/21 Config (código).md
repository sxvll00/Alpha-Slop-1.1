---
tags: [juego-lanzamiento, código]
tipo: ModuleScript
ubicacion: ReplicatedStorage
---
# 21 Config (código)
↑ [[00 Índice]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `ModuleScript` |
| **Dónde va** | `ReplicatedStorage` |
| **Nombre exacto** | `Config` |

Todos los números de balance: stats, cooldowns, rebirth, rarezas, biomas y mascotas, suerte. **Para balancear, toca solo este archivo.** Incluye la configuración de zonas, objetos lanzables, fusión, leaderboard y gamepasses.

Relacionado: [[04 Fórmulas]] · [[10 Biomas (índice)]] · [[05 Suerte y rarezas]]

## Código (copia todo el bloque)
```lua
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
	Plots = 4,
	BaseCapacity = 10,
	CapacityPerLevel = 5,
	MaxLevel = 0,          -- 0 = mejoras desactivadas de momento
	UpgradeCosts = {},     -- p.ej. { 50000, 500000, 5000000 }
	AutoPlace = true,      -- las mascotas nuevas entran solas en la granja si hay hueco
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

return Config
```
