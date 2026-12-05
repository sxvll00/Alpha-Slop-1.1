---
tags: [juego-lanzamiento, código]
tipo: ModuleScript
ubicacion: ReplicatedStorage
---
# 22 Formulas (código)
↑ [[00 Índice]] · [[20 Arquitectura del código]] · [[26 Cómo montarlo en Studio]]

| | |
|---|---|
| **Tipo** | `ModuleScript` |
| **Dónde va** | `ReplicatedStorage` |
| **Nombre exacto** | `Formulas` |

Funciones puras que usan el servidor y el cliente: altura, rotura, puntuación, suerte, cooldown, coste de rebirth, pesos y tirada de mascota, buscar bioma o mascota, abreviar números (1.23M).

Relacionado: [[04 Fórmulas]] · [[05 Suerte y rarezas]]

## Código (copia todo el bloque)
```lua
-- ModuleScript: ReplicatedStorage/Formulas
-- Fórmulas puras (sin estado). Las usa el servidor para calcular y el cliente para mostrar previsiones.

local Config = require(script.Parent:WaitForChild("Config"))

local Formulas = {}

-- Multiplicador de entrenamiento: rebirths + mascotas equipadas (se suman, no se multiplican,
-- para que los números no exploten demasiado rápido).
function Formulas.TrainMultiplier(rebirths: number, equippedMults: { number }): number
	local petBonus = 0
	for _, m in ipairs(equippedMults) do
		petBonus += (m - 1)
	end
	return (1 + rebirths * Config.Rebirth.MultPerRebirth) * (1 + petBonus)
end

-- Altura base del objeto (en studs "lógicos").
-- Fuerza es el motor principal; Agilidad da hasta x2 extra con rendimientos decrecientes.
function Formulas.Height(fuerza: number, agilidad: number): number
	local agiBonus = 1 + agilidad / (agilidad + 500)
	return 10 * (1 + fuerza) ^ 0.6 * agiBonus
end

-- Factor de rotura: cuánto "revienta" el objeto al caer. Lo sube la Dureza.
function Formulas.BreakFactor(dureza: number): number
	return 1 + math.sqrt(dureza) / 20
end

-- Puntuación del lanzamiento = altura * rotura. Es lo que decide la suerte.
function Formulas.ThrowScore(height: number, breakFactor: number): number
	return height * breakFactor
end

-- Suerte relativa al bioma: 1 = "nivel justo", >1 = sobrado, <1 = te falta poder.
function Formulas.Luck(score: number, biomeReq: number): number
	return math.clamp(math.sqrt(score / biomeReq), Config.Luck.MinLuck, Config.Luck.MaxLuck)
end

-- Tiempo entre lanzamientos (Agilidad lo reduce).
function Formulas.ThrowCooldown(agilidad: number): number
	local cd = Config.Throw.BaseCooldown / (1 + math.sqrt(agilidad) / 10)
	return math.max(Config.Throw.MinCooldown, cd)
end

function Formulas.RebirthCost(rebirths: number): number
	return math.floor(Config.Rebirth.BaseCost * Config.Rebirth.Growth ^ rebirths)
end

-- Pesos finales de cada mascota del bioma con una suerte dada.
function Formulas.PetWeights(biome, luck: number)
	local weights, total = {}, 0
	for i, pet in ipairs(biome.pets) do
		local tier = Config.Rarities[pet.rarity].tier
		local w = pet.weight * luck ^ (tier * Config.Luck.LuckPower)
		weights[i] = w
		total += w
	end
	return weights, total
end

-- Probabilidad (0-1) de cada mascota; útil para mostrar "1 en X" en la UI.
function Formulas.PetChances(biome, luck: number)
	local weights, total = Formulas.PetWeights(biome, luck)
	local chances = {}
	for i, w in ipairs(weights) do
		chances[i] = w / total
	end
	return chances
end

function Formulas.RollPet(biome, luck: number, rng: Random)
	local weights, total = Formulas.PetWeights(biome, luck)
	local roll = rng:NextNumber() * total
	for i, w in ipairs(weights) do
		roll -= w
		if roll <= 0 then
			return biome.pets[i]
		end
	end
	return biome.pets[#biome.pets]
end

function Formulas.GetBiome(id: string)
	for index, biome in ipairs(Config.Biomes) do
		if biome.id == id then
			return biome, index
		end
	end
	return nil
end

function Formulas.FindPet(name: string)
	for _, biome in ipairs(Config.Biomes) do
		for _, pet in ipairs(biome.pets) do
			if pet.name == name then
				return pet, biome
			end
		end
	end
	return nil
end

-- Multiplicador real de una mascota guardada ({ name, golden }).
function Formulas.OwnedPetMult(owned): number
	local pet = Formulas.FindPet(owned.name)
	if not pet then
		return 1
	end
	return owned.golden and pet.mult * Config.Fusion.GoldenMult or pet.mult
end

function Formulas.Coins(score: number): number
	return math.max(1, math.floor(math.sqrt(score) * Config.CoinMult))
end

function Formulas.GetThrowable(id: string)
	for index, t in ipairs(Config.Throwables) do
		if t.id == id then
			return t, index
		end
	end
	return Config.Throwables[1], 1
end

-- ¿En la zona de qué stat está esta posición? Devuelve "Fuerza"/"Agilidad"/"Dureza" o nil.
function Formulas.ZoneAt(position: Vector3)
	for stat, zone in pairs(Config.Zones) do
		local d = position - zone.center
		if math.abs(d.X) <= zone.size.X / 2 and math.abs(d.Z) <= zone.size.Z / 2 then
			return stat
		end
	end
	return nil
end

-- 1234567 -> "1.23M"
function Formulas.Abbrev(n: number): string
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

return Formulas
```
