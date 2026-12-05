---
tags: [juego-lanzamiento, código]
tipo: ModuleScript
ubicacion: ReplicatedStorage
---
# 21 Config (código)
↑ [[00 Índice Lanzamiento]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `ModuleScript` |
| **Dónde va** | `ReplicatedStorage` |
| **Nombre exacto** | `Config` |

Todos los números de balance: stats, cooldowns, rebirth, rarezas, biomas y mascotas, suerte. **Para balancear, toca solo este archivo.**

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

Config.TrainCooldown = 0.25 -- segundos entre clics de entrenamiento (anti-autoclicker)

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
	Comun      = { tier = 0, color = Color3.fromRGB(200, 200, 200) },
	Raro       = { tier = 1, color = Color3.fromRGB(80, 160, 255) },
	Epico      = { tier = 2, color = Color3.fromRGB(170, 80, 255) },
	Legendario = { tier = 3, color = Color3.fromRGB(255, 180, 40) },
	Mitico     = { tier = 4, color = Color3.fromRGB(255, 60, 90) },
	Secreto    = { tier = 5, color = Color3.fromRGB(20, 20, 20) },
}

-- ===================== BIOMAS =====================
-- reqAltura: altura media necesaria para que el bioma "rinda" (suerte = 1 cuando alturaTotal == reqAltura).
-- unlock: altura máxima (récord) que necesitas haber alcanzado para desbloquear el bioma.
-- weight: peso base de cada mascota. mult: multiplicador de stats que da al equiparla.
Config.Biomes = {
	{
		id = "Pradera", unlock = 0, reqAltura = 50,
		pets = {
			{ name = "Conejo",        rarity = "Comun",      weight = 600, mult = 1.05 },
			{ name = "Pollito",       rarity = "Comun",      weight = 300, mult = 1.08 },
			{ name = "Zorro",         rarity = "Raro",       weight = 80,  mult = 1.15 },
			{ name = "Ciervo",        rarity = "Epico",      weight = 15,  mult = 1.30 },
			{ name = "Unicornio",     rarity = "Legendario", weight = 4,   mult = 1.60 },
			{ name = "Trébol Vivo",   rarity = "Mitico",     weight = 0.8, mult = 2.20 },
		},
	},
	{
		id = "Desierto", unlock = 300, reqAltura = 400,
		pets = {
			{ name = "Escorpión",     rarity = "Comun",      weight = 600, mult = 1.25 },
			{ name = "Camello",       rarity = "Comun",      weight = 300, mult = 1.30 },
			{ name = "Fénec",         rarity = "Raro",       weight = 80,  mult = 1.45 },
			{ name = "Esfinge",       rarity = "Epico",      weight = 15,  mult = 1.80 },
			{ name = "Escarabajo Sol",rarity = "Legendario", weight = 4,   mult = 2.50 },
			{ name = "Faraón Momia",  rarity = "Mitico",     weight = 0.8, mult = 3.50 },
		},
	},
	{
		id = "Tundra", unlock = 2500, reqAltura = 3000,
		pets = {
			{ name = "Pingüino",      rarity = "Comun",      weight = 600, mult = 1.8 },
			{ name = "Foca",          rarity = "Comun",      weight = 300, mult = 1.9 },
			{ name = "Lobo Ártico",   rarity = "Raro",       weight = 80,  mult = 2.3 },
			{ name = "Yeti",          rarity = "Epico",      weight = 15,  mult = 3.0 },
			{ name = "Fénix de Hielo",rarity = "Legendario", weight = 4,   mult = 4.5 },
			{ name = "Mamut Eterno",  rarity = "Mitico",     weight = 0.8, mult = 7.0 },
		},
	},
	{
		id = "Volcan", unlock = 20000, reqAltura = 25000,
		pets = {
			{ name = "Salamandra",    rarity = "Comun",      weight = 600, mult = 3 },
			{ name = "Golem de Lava", rarity = "Raro",       weight = 100, mult = 4 },
			{ name = "Dragón Rojo",   rarity = "Epico",      weight = 18,  mult = 6 },
			{ name = "Ifrit",         rarity = "Legendario", weight = 4,   mult = 10 },
			{ name = "Titán Magma",   rarity = "Mitico",     weight = 0.8, mult = 16 },
		},
	},
	{
		id = "Cosmos", unlock = 200000, reqAltura = 250000,
		pets = {
			{ name = "Alien",         rarity = "Comun",      weight = 600, mult = 6 },
			{ name = "Cometa",        rarity = "Raro",       weight = 100, mult = 9 },
			{ name = "Nebulosa",      rarity = "Epico",      weight = 18,  mult = 14 },
			{ name = "Agujero Negro", rarity = "Legendario", weight = 4,   mult = 25 },
			{ name = "Dios Estelar",  rarity = "Mitico",     weight = 0.8, mult = 45 },
			{ name = "???",           rarity = "Secreto",    weight = 0.002, mult = 100 },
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

return Config
```
