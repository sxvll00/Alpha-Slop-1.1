-- ModuleScript: ServerScriptService/RelieveMuros  (ALPHA 1.3)
-- 1) Relieve de los muros del pasillo SLOP (zonas 2 en adelante; la 1 la viste PasilloDojo) en tres capas:
--      fondo: el muro de cuadros de siempre · medio: zócalo, imposta, dintel, cornisa y pilastras · frente: contrafuertes
--    con basa, capitel y un emblema del color de la zona. Son tiras largas: unas 28 piezas por lado y zona.
-- 2) Puntos (Attachment dentro de Map.PuntosBioma) donde cada cliente pone la decoración del bioma que ha elegido.
-- Solo decorado: sin colisión, consultas ni toques. Sale como mucho 3,8 studs y la carrera corre a 28 del centro
-- (los muros están a 45), así que no estorba ni a la montura ni a la cámara.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local P = Config.Pasillo
local CX, MITAD = P.CentroX, P.Ancho / 2
local M = Enum.Material
local rgb = Color3.fromRGB

local RelieveMuros = {}

local OSCURO, MEDIO, CLARO = rgb(40, 78, 152), rgb(78, 132, 214), rgb(140, 192, 244)
local MODULO = 44 -- un contrafuerte cada 44 studs (5 por zona)

local function pieza(padre, nombre, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.Parent = padre
	return p
end

local function punto(ancla, tipo, cf)
	local a = Instance.new("Attachment")
	a.Name = tipo
	a.CFrame = ancla.CFrame:ToObjectSpace(cf)
	a.Parent = ancla
end

-- Puntos "Pie" (junto a la muralla, por dentro): solo donde no hay nada, para no meterse en parcelas, casas ni caminos
local function libre(cf, murallas)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { workspace.Terrain, murallas }
	for _, p in ipairs(workspace:GetPartBoundsInBox(cf * CFrame.new(0, 6, 0), Vector3.new(8, 11, 7), op)) do
		if p.Transparency < 1 or p.CanCollide then
			if not (p.Parent and p.Parent.Name == "Muros") then
				return false
			end
		end
	end
	return true
end

local function pasillo(pas, ancla)
	local f = Instance.new("Folder")
	f.Name = "Relieve" -- (no empieza por "Zona": la carrera no lo mira)
	local L = P.LargoZona
	for i = 2, #Config.Biomes do
		local zs = P.InicioZ - (i - 1) * L
		local zm = zs - L / 2
		local color = Config.Biomes[i].color
		for _, s in ipairs({ -1, 1 }) do
			local x0 = CX + s * MITAD
			-- saliente d hacia dentro; la pieza entra 1 stud en el muro para no dejar rendijas
			local function caja(nombre, d, alto, largo, y, z, col, mat)
				return pieza(f, nombre, Vector3.new(d + 1, alto, largo), CFrame.new(x0 - s * (d - 1) / 2, y, z), col, mat)
			end
			caja("ZocaloPasillo", 1.4, 5, L, 2.5, zm, OSCURO, M.Slate)
			caja("ImpostaPasillo", 0.9, 1.6, L, 24, zm, CLARO, M.Ice)
			caja("DintelPasillo", 1.2, 4, L, 45, zm, MEDIO, M.Slate)
			caja("CornisaPasillo", 2.4, 3, L, 57.5, zm, CLARO, M.Ice)
			for k = 0, L / MODULO - 1 do
				local z = zs - MODULO * (k + 0.5)
				caja("ContrafuertePasillo", 3, 50, 7, 25, z, MEDIO, M.Slate)
				caja("BasaPasillo", 3.8, 7, 9, 3.5, z, OSCURO, M.Slate)
				caja("CapitelPasillo", 3.8, 3, 9, 51.5, z, CLARO, M.Ice)
				caja("EmblemaZona", 3.3, 7, 3.6, 34, z, color, M.SmoothPlastic)
				if k > 0 then
					caja("PilastraPasillo", 1.7, 53, 3.4, 26.5, zs - MODULO * k, MEDIO, M.Slate)
				end
				-- decoración del bioma del jugador: encima del muro (uno sí y uno no, alternando lados)
				if (k + (s > 0 and 1 or 0)) % 2 == 0 then
					local alto = CFrame.lookAt(Vector3.new(CX + s * (MITAD + 2), P.AltoMuro + 3, z), Vector3.new(CX, P.AltoMuro + 3, z))
					punto(ancla, "PasilloAlto", alto)
				else
					local pie = CFrame.lookAt(Vector3.new(x0 - s * 4, 0.1, z - MODULO / 4), Vector3.new(CX, 0.1, z - MODULO / 4))
					if libre(pie, f) then -- sin meterse en la decoración que ya tiene la zona
						punto(ancla, "PasilloPie", pie)
					end
				end
			end
		end
	end
	f.Parent = pas
	return #f:GetChildren()
end

function RelieveMuros.Aplicar(map)
	if map:FindFirstChild("PuntosBioma") then
		return false
	end
	local ancla = Instance.new("Part")
	ancla.Name = "PuntosBioma"
	ancla.Anchored, ancla.CanCollide, ancla.CanQuery, ancla.CanTouch, ancla.CastShadow = true, false, false, false, false
	ancla.Transparency = 1
	ancla.Size = Vector3.one
	ancla.CFrame = CFrame.new(0, -20, 0)
	local pas = map:FindFirstChild("Pasillo")
	local n = pas and pasillo(pas, ancla) or 0
	-- los puntos de la muralla los calcula Navidad al construirla
	local nav = map:FindFirstChild("Navidad")
	local murallas = nav and nav:FindFirstChild("MurallasHielo")
	local ok, Navidad = pcall(require, script.Parent:WaitForChild("Navidad"))
	local usados = 0
	if ok and murallas then
		for _, q in ipairs(Navidad.PuntosBioma or {}) do
			if q[1] ~= "Pie" or libre(q[2], murallas) then
				punto(ancla, q[1], q[2])
				usados += 1
			end
		end
	end
	ancla:SetAttribute("PiezasPasillo", n)
	ancla:SetAttribute("PuntosMuralla", usados)
	ancla.Parent = map
	return true
end

return RelieveMuros
