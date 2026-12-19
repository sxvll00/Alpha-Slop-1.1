-- Modelos: devuelve la plantilla 3D de una mascota en cualquier fase.
--   Modelos.Get("Zorro", 1) → ReplicatedStorage.ModelosMascotas.Zorro (ya construido en el place)
--   Modelos.Get("Zorro", 3) → se construye la primera vez en ESTE equipo con la receta y se guarda en caché.
-- Así el place no carga con 74 modelos más y solo se generan las fases que alguien tiene de verdad.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Library = ReplicatedStorage:WaitForChild("ModelosMascotas")
local Generar = require(script.Parent.Generar)

local Modelos = {}
local catalog
local cache = Instance.new("Folder")
cache.Name = "ModelosEvolucion"
local building = {}

function Modelos.Get(name, stage)
	stage = stage or 1
	if stage <= 1 then
		return Library:FindFirstChild(name)
	end
	local key = name .. "#" .. stage
	local found = cache:FindFirstChild(key)
	if found then
		return found
	end
	while building[key] do
		task.wait()
	end
	found = cache:FindFirstChild(key)
	if found then
		return found
	end
	catalog = catalog or Generar.Catalog()
	local def = catalog[name]
	if not def then
		return Library:FindFirstChild(name)
	end
	building[key] = true
	local ok, model = pcall(Generar.Build, name, def, stage)
	building[key] = nil
	if not ok then
		warn("[Modelos] no se pudo construir " .. key .. ": " .. tostring(model))
		return Library:FindFirstChild(name)
	end
	model.Name = key
	model:SetAttribute("Especie", name)
	model.Parent = cache
	return model
end

return Modelos
