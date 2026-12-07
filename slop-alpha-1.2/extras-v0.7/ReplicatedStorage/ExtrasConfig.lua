-- ModuleScript: ReplicatedStorage/ExtrasConfig  (extras v0.7 para Slop ALPHA 1.2)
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
