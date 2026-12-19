-- Generar: construye un modelo a partir del catálogo.  Generar.Build("Zorro") → Model
local PetBuilder = require(script.Parent.PetBuilder)
local A = require(script.Parent.PetArchetypes)
local Evolucion = require(script.Parent.Evolucion)
local Generar = {}

Generar.RarityScale = { Comun = 1, Raro = 1.1, Epico = 1.22, Legendario = 1.38, Mitico = 1.55, Secreto = 1.7, Quimera = 1.3 }

function Generar.Catalog()
	local all = {}
	for _, m in ipairs(script.Parent.Catalogo:GetChildren()) do
		if m:IsA("ModuleScript") then
			for name, def in pairs(require(m)) do
				def.name = name
				def.group = m.Name
				all[name] = def
			end
		end
	end
	return all
end

-- stage: 1, 2 o 3 (fase de evolución). Las fases 2 y 3 salen de la misma receta (ver Evolucion).
function Generar.Build(name, def, stage)
	def = def or Generar.Catalog()[name]
	assert(def, "No existe la mascota " .. tostring(name))
	stage = stage or 1
	local c = PetBuilder.new(name)
	if stage > 1 then
		local W = Evolucion.Wrap(A, stage)
		def.build(c, W, PetBuilder)
		Evolucion.Decorate(c, W.used, def, stage)
	else
		def.build(c, A, PetBuilder)
	end
	local stageScale = ({ 1, 1.16, 1.32 })[stage] or 1
	return c:finish({
		Rareza = def.rarity, Anim = def.anim, Grupo = def.group, Vuela = def.fly or false, Fase = stage,
		Scale = (def.scale or Generar.RarityScale[def.rarity] or 1) * stageScale,
	})
end

return Generar
