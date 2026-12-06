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
	-- Mascotas de los huevos de la tienda (devuelve el huevo en lugar del bioma)
	for _, egg in pairs(Config.Eggs or {}) do
		for _, pet in ipairs(egg.pets) do
			if pet.name == name then
				return pet, egg
			end
		end
	end
	return nil
end

-- Abre un huevo de la tienda: elige una mascota por peso. Devuelve la mascota y su probabilidad (0-1).
function Formulas.RollEgg(egg, rng: Random)
	local total = 0
	for _, pet in ipairs(egg.pets) do
		total += pet.weight
	end
	local roll = rng:NextNumber() * total
	for _, pet in ipairs(egg.pets) do
		roll -= pet.weight
		if roll <= 0 then
			return pet, pet.weight / total
		end
	end
	local last = egg.pets[#egg.pets]
	return last, last.weight / total
end

-- Probabilidad (0-1) de cada mascota de un huevo, en el mismo orden que egg.pets.
function Formulas.EggChances(egg)
	local total = 0
	for _, pet in ipairs(egg.pets) do
		total += pet.weight
	end
	local list = {}
	for i, pet in ipairs(egg.pets) do
		list[i] = pet.weight / total
	end
	return list
end

-- ===================== EVOLUCIÓN =====================
-- Mascota guardada: { id, name, stage = 1..3, lvl = 1..MaxLevel, xp = XP dentro del nivel }.
-- Los datos viejos con golden = true cuentan como fase 2.
function Formulas.Stage(owned): number
	return owned.stage or (owned.golden and 2) or 1
end

function Formulas.Level(owned): number
	return owned.lvl or 1
end

-- XP que hace falta para pasar del nivel lvl al siguiente.
function Formulas.XPToNext(lvl: number): number
	local E = Config.Evolution
	return E.XPBase + E.XPStep * lvl
end

-- Nivel máximo de una fase: no puede pasar del nivel de evolución sin evolucionar.
function Formulas.LevelCap(stage: number): number
	local E = Config.Evolution
	return E.EvolveAt[stage] or E.MaxLevel
end

-- Suma XP a una mascota guardada (la modifica). Devuelve cuántos niveles subió.
function Formulas.AddXP(owned, amount: number): number
	local stage = Formulas.Stage(owned)
	local cap = Formulas.LevelCap(stage)
	local lvl = owned.lvl or 1
	if lvl >= cap then
		owned.lvl = cap
		owned.xp = 0
		return 0
	end
	local xp = (owned.xp or 0) + amount
	local ups = 0
	while lvl < cap and xp >= Formulas.XPToNext(lvl) do
		xp -= Formulas.XPToNext(lvl)
		lvl += 1
		ups += 1
	end
	if lvl >= cap then
		xp = 0
	end
	owned.lvl, owned.xp = lvl, xp
	return ups
end

-- ¿Puede evolucionar ya? (nivel suficiente y no está en la última fase)
function Formulas.CanEvolve(owned): boolean
	local stage = Formulas.Stage(owned)
	local need = Config.Evolution.EvolveAt[stage]
	return need ~= nil and Formulas.Level(owned) >= need
end

-- Nombre que se enseña: "Zorro" (fase 1), "Zorro Bravo" (2), "Kitsune" (3).
function Formulas.StageName(name: string, stage: number): string
	local names = Config.Evolution.Names[name]
	if stage > 1 and names and names[stage - 1] then
		return names[stage - 1]
	end
	return name
end

function Formulas.DisplayName(owned): string
	return Formulas.StageName(owned.name, Formulas.Stage(owned))
end

-- Multiplicador real de una mascota guardada.
function Formulas.OwnedPetMult(owned): number
	local pet = Formulas.FindPet(owned.name)
	if not pet then
		return 1
	end
	local E = Config.Evolution
	local stage = Formulas.Stage(owned)
	-- La fase y el nivel multiplican el BONUS (mult - 1), no el total: así un Común evolucionado
	-- mejora mucho pero no adelanta a un Legendario (la rareza sigue mandando).
	return 1 + (pet.mult - 1) * E.StageMult[stage] * (1 + E.LevelBonus * (Formulas.Level(owned) - 1))
end

-- Monedas que da vender una mascota guardada.
function Formulas.SellValue(owned): number
	local pet, biome = Formulas.FindPet(owned.name)
	if not pet then
		return 0
	end
	local _, biomeIndex = Formulas.GetBiome(biome.id)
	biomeIndex = biome.sellBiome or biomeIndex
	local tier = Config.Rarities[pet.rarity].tier
	local value = (Config.Sell.Base[tier] or 1) * Config.Sell.BiomeGrowth ^ ((biomeIndex or 1) - 1)
	value *= Config.Evolution.SellMult[Formulas.Stage(owned)] or 1
	return math.floor(value)
end

-- Monedas que cuesta evolucionar (nil si ya está en la última fase).
function Formulas.EvolveCost(owned): number?
	local stage = Formulas.Stage(owned)
	local k = Config.Evolution.CostMult[stage]
	if not k then
		return nil
	end
	local base = Formulas.SellValue({ name = owned.name, stage = 1 })
	return math.max(25, math.floor(base * k * (stage == 1 and 1 or 3)))
end

-- XP que da comerse este duplicado.
function Formulas.FeedXP(food): number
	local pet = Formulas.FindPet(food.name)
	local tier = pet and Config.Rarities[pet.rarity].tier or 0
	return Config.Evolution.XPPerFeed * (tier + 1) * Formulas.Stage(food)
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

-- ¿En la zona de qué stat está esta posición? Devuelve "Fuerza"/"Agilidad"/"Dureza", el nombre de la zona y el
-- multiplicador de la zona (1 en la granja; Config.Mundos[x].trainMult en las islas), o nil.
-- Mira las zonas de la granja y las de cada isla de bioma (Config.Mundos).
function Formulas.ZoneAt(position: Vector3)
	for stat, zone in pairs(Config.Zones) do
		local d = position - zone.center
		if math.abs(d.X) <= zone.size.X / 2 and math.abs(d.Z) <= zone.size.Z / 2 then
			return stat, zone.name, 1
		end
	end
	for _, mundo in pairs(Config.Mundos or {}) do
		local rel = position - mundo.origin
		if math.abs(rel.X) <= mundo.radius and math.abs(rel.Z) <= mundo.radius then
			for stat, zone in pairs(mundo.zones) do
				local d = rel - zone.offset
				if math.abs(d.X) <= zone.size / 2 and math.abs(d.Z) <= zone.size / 2 then
					return stat, zone.name, mundo.trainMult or 1
				end
			end
		end
	end
	return nil
end

-- ¿En qué isla de bioma está esta posición? Devuelve el id ("Desierto"...) o nil (granja u otro sitio).
function Formulas.MundoAt(position: Vector3)
	for id, mundo in pairs(Config.Mundos or {}) do
		local rel = position - mundo.origin
		if Vector2.new(rel.X, rel.Z).Magnitude <= mundo.radius + 60 then
			return id
		end
	end
	return nil
end

-- ¿En qué zona de la granja está esta posición? Devuelve la clave de Config.Map.Areas ("Lobby", "Mercado",
-- "Entrenamiento", "Granjas") o nil. Lo usa la música ambiental.
function Formulas.AreaAt(position: Vector3)
	for key, area in pairs(Config.Map.Areas) do
		local d = position - area.center
		if math.abs(d.X) <= area.size.X / 2 and math.abs(d.Z) <= area.size.Z / 2 then
			return key
		end
	end
	return nil
end

-- Mayúsculas que respetan tildes y eñes (string.upper deja "Común" como "COMúN")
local ACCENTS = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü" }
function Formulas.Upper(s: string): string
	s = string.upper(s)
	for lower, upper in pairs(ACCENTS) do
		s = string.gsub(s, lower, upper)
	end
	return s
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
