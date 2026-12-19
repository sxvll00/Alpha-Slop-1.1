-- ModuleScript: ReplicatedStorage/PrioridadUI  (ALPHA 1.3)
-- Orden entre interfaces, por jugador (se ejecuta en cada cliente: lo que hace uno no afecta a los demás).
--   1) Carrera, cinemáticas, apertura de huevos  2) Tienda, menús y ventanas  3) Celebraciones propias  4) Anuncios
-- Los anuncios se encolan y salen de uno en uno cuando no hay nada de lo anterior. La cola es corta y lo que caduca
-- se tira, así que nunca se acumulan.
--   PrioridadUI.Vigilar(clave, frame)        una ventana: mientras se vea, los anuncios esperan
--   PrioridadUI.VigilarFuncion(clave, fn)    lo mismo con una función que devuelve true si está abierta
--   PrioridadUI.Bloquear(clave, true|false)  una acción importante en marcha
--   PrioridadUI.Encolar({ clave, prioridad, vale = fn, mostrar = fn(seguir) })
--       mostrar espera lo que dure y devuelve true si se pudo leer; seguir() pasa a false si el jugador abre algo.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")

local PrioridadUI = {}
local player = Players.LocalPlayer
local MAX_COLA = 4
local CALMA = 0.8 -- segundos seguidos sin nada abierto antes de enseñar un anuncio

local ventanas, funciones, bloqueos = {}, {}, {}
local cola, orden = {}, 0
local activo, mostrando = false, false

function PrioridadUI.Vigilar(clave, frame)
	ventanas[clave] = frame
end
function PrioridadUI.VigilarFuncion(clave, fn)
	funciones[clave] = fn
end
function PrioridadUI.Bloquear(clave, on)
	bloqueos[clave] = on and true or nil
end

-- ¿Hay algo con más prioridad que un anuncio? Devuelve también qué es (para depurar).
function PrioridadUI.Ocupado()
	if Lighting:GetAttribute("Cinematica") then
		return true, "Carrera"
	elseif Lighting:GetAttribute("PantallaInicio") then
		return true, "PantallaInicio"
	elseif workspace:FindFirstChild("EscenaHuevo") then
		return true, "Huevo"
	elseif player:GetAttribute("VentanaAbierta") then
		return true, "Ventana " .. tostring(player:GetAttribute("VentanaAbierta"))
	elseif GuiService.MenuIsOpen then
		return true, "MenuRoblox"
	end
	local clave = next(bloqueos)
	if clave then
		return true, clave
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if pg then
		local main = pg:FindFirstChild("MainUI")
		if (main and not main.Enabled) or pg:FindFirstChild("EvolucionGui") or pg:FindFirstChild("CuentaAtrasCarrera") then
			return true, "Escena"
		end
	end
	for k, f in pairs(ventanas) do
		if f and f.Parent and f.Visible then
			local sg = f:FindFirstAncestorWhichIsA("ScreenGui")
			if not sg or sg.Enabled then
				return true, k
			end
		end
	end
	for k, fn in pairs(funciones) do
		local ok, abierta = pcall(fn)
		if ok and abierta then
			return true, k
		end
	end
	return false
end

function PrioridadUI.Mostrando()
	return mostrando
end
function PrioridadUI.Pendientes()
	return #cola
end

function PrioridadUI.Quitar(clave)
	for i = #cola, 1, -1 do
		if cola[i].clave == clave then
			table.remove(cola, i)
		end
	end
end

local function seguir()
	return not PrioridadUI.Ocupado()
end

local function bombear()
	if activo then
		return
	end
	activo = true
	task.spawn(function()
		local calma = 0
		while #cola > 0 do
			for i = #cola, 1, -1 do -- fuera lo que ya no interesa
				local it = cola[i]
				if it.vale then
					local ok, v = pcall(it.vale)
					if not (ok and v) then
						table.remove(cola, i)
					end
				end
			end
			if PrioridadUI.Ocupado() then
				calma = 0
			else
				calma += 0.2
			end
			if calma >= CALMA and cola[1] then
				local it = table.remove(cola, 1)
				mostrando = true
				local ok, leido = pcall(it.mostrar, seguir)
				mostrando = false
				if not ok then
					warn("[PrioridadUI] " .. tostring(it.clave) .. ": " .. tostring(leido))
				elseif not leido and not it.repetido then
					it.repetido = true -- no dio tiempo a leerlo: una segunda oportunidad al cerrar el menú
					table.insert(cola, 1, it)
				end
				calma = 0
			end
			task.wait(0.2)
		end
		activo = false
	end)
end

function PrioridadUI.Encolar(item)
	PrioridadUI.Quitar(item.clave) -- uno de cada tipo: el nuevo sustituye al viejo
	orden += 1
	item.orden = orden
	item.prioridad = item.prioridad or 1
	table.insert(cola, item)
	table.sort(cola, function(a, b)
		if a.prioridad ~= b.prioridad then
			return a.prioridad > b.prioridad
		end
		return a.orden < b.orden
	end)
	while #cola > MAX_COLA do
		table.remove(cola)
	end
	bombear()
end

return PrioridadUI
