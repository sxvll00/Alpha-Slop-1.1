-- ModuleScript: ServerScriptService/PasilloDojo
-- Viste el primer tramo del pasillo de la carrera (entrada, preparación, pasillo principal y transición) con el
-- kit modelado en Blender (ServerStorage.PasilloKit). Se aplica DESPUÉS de Pasillo.Build y Navidad.Build.
-- Solo cambia lo visual. No toca: ZonaLanzamiento, BarreraInvisible, los muros, el suelo que pisa la montura,
-- el Marcador, el público, ni las zonas 2 a 23. Si falta el kit, no hace nada y se queda el pasillo de siempre.
-- Los modelos van en Pasillo.Dojo (el nombre no empieza por "Zona": CarreraMontura no choca con ellos).

local ServerStorage = game:GetService("ServerStorage")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local Datos = require(script:WaitForChild("Distribucion"))

local PasilloDojo = {}

local P = Config.Pasillo
local CX = P.CentroX
local Z0, Z1 = P.InicioZ, P.InicioZ - P.LargoZona
local FIN_GRADAS = -290 -- las gradas acaban aquí para dejar sitio a la transición

local rgb = Color3.fromRGB
local CARBON, MADERA, GRANATE, HIERRO = rgb(38, 36, 42), rgb(66, 44, 32), rgb(96, 26, 32), rgb(58, 58, 66)
local VIOLETA = rgb(118, 74, 196)
-- La luz del mapa es muy azul: este tinte cálido devuelve a la piedra y la madera su color
local GIRO = CFrame.Angles(0, math.pi, 0) -- Roblox importa cada malla de Blender girada media vuelta sobre su centro
local TINTE = { piedra = rgb(255, 228, 204), hormigon = rgb(255, 230, 208), metal = rgb(255, 232, 212), madera = rgb(228, 222, 212), yeso = rgb(255, 236, 216) }
local BRILLO = { luz = rgb(196, 118, 58), energia = rgb(142, 108, 196) }

local function esconder(p)
	p.Transparency = 1
	p.CastShadow = false
	for _, d in p:GetDescendants() do
		if d:IsA("SurfaceGui") or d:IsA("Light") or d:IsA("ParticleEmitter") then
			d.Enabled = false
		end
	end
end

local function pintar(p, color, material)
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
end

-- ---------- lo que había ----------
local function retirarAnterior(pas)
	-- Zona 1: se queda el suelo (invisible, sigue siendo lo que se pisa); fuera el decorado y la puerta de bloques
	local z1 = pas:FindFirstChild("Zona1_" .. Config.Biomes[1].id)
	if z1 then
		for _, d in z1:GetChildren() do
			if d.Name == "Suelo" and d:IsA("BasePart") then
				d.Transparency = 1
				d.CastShadow = false
			else
				d:Destroy()
			end
		end
	end
	-- El degradado de la zona 2 entraba 18 studs en la zona 1
	local z2 = Config.Biomes[2] and pas:FindFirstChild("Zona2_" .. Config.Biomes[2].id)
	if z2 then
		for _, d in z2:GetChildren() do
			if d.Name == "Transicion" and d.Position.Z > Z1 then
				d.Transparency = 1
			end
		end
	end
	local entrada = pas:FindFirstChild("Entrada")
	if entrada then
		for _, d in entrada:GetDescendants() do
			if d:IsA("BasePart") then
				if d.Name == "BordeDespegue" then
					d.Color = VIOLETA
					d.Transparency = 0.35
					for _, e in d:GetDescendants() do
						if e:IsA("ParticleEmitter") then
							e.Color = ColorSequence.new(rgb(176, 140, 255), rgb(96, 60, 190))
							e.Rate, e.LightEmission = 12, 0.6
						elseif e:IsA("TextLabel") then
							e.Font = Enum.Font.GothamBold
							e.Text = "PISA PARA MONTAR"
						end
					end
				elseif d.Name ~= "ZonaLanzamiento" and d.Name ~= "BarreraInvisible" then
					esconder(d)
					d.CanCollide = false
				end
			end
		end
	end
end

local ESCONDER = { Cubierta = true, RemateCubierta = true, PilarCubierta = true, Banderola = true, Bordillo = true, TorreFocos = true,
	PanelFocos = true, FocoTorre = true, BanderaCuadros = true, CableMarcador = true, Mensula = true, Tirante = true }
local PINTURA = {
	Viga = { HIERRO, Enum.Material.Metal }, Pasamanos = { HIERRO, Enum.Material.Metal }, Escalon = { rgb(72, 70, 76), Enum.Material.Concrete },
	Pancarta = { GRANATE, Enum.Material.Fabric }, MarcoMarcador = { MADERA, Enum.Material.Wood }, Foco = { rgb(255, 214, 160), Enum.Material.Neon },
}

local function vestirEstadio(pas)
	local e = pas:FindFirstChild("Estadio")
	if not e then
		return
	end
	local arco = e:FindFirstChild("ArcoSalida") -- lo sustituye la puerta
	if arco then
		arco:Destroy()
	end
	for _, d in e:GetDescendants() do
		if d:IsA("BasePart") and d.Parent then
			local grada = d:FindFirstAncestor("GradaIzquierda") or d:FindFirstAncestor("GradaDerecha")
			if ESCONDER[d.Name] then
				d:Destroy()
			elseif grada and d.Size.Z < 100 and d.Position.Z < FIN_GRADAS then
				d:Destroy()
			else
				if grada and d.Size.Z > 100 then -- piezas largas: se recortan por el fondo
					local ini = d.Position.Z + d.Size.Z / 2
					d.Size = Vector3.new(d.Size.X, d.Size.Y, ini - FIN_GRADAS)
					d.Position = Vector3.new(d.Position.X, d.Position.Y, (ini + FIN_GRADAS) / 2)
				end
				if d:FindFirstAncestor("Publico") then -- el público, algo más apagado para que no compita con el jugador
					d.Color = d.Color:Lerp(rgb(62, 56, 66), 0.45)
				elseif PINTURA[d.Name] then
					pintar(d, PINTURA[d.Name][1], PINTURA[d.Name][2])
				elseif d.Name == "Asientos" then
					pintar(d, d.Color.G > 0.5 and CARBON or GRANATE, Enum.Material.Fabric)
				elseif d.Name == "Barandilla" then
					d.Color, d.Transparency = rgb(120, 120, 150), 0.7
				end
				local foco = d:FindFirstChildOfClass("SpotLight")
				if foco then
					foco.Color, foco.Brightness = rgb(255, 206, 150), 0.9
				end
			end
		end
	end
end

-- ---------- lo nuevo ----------
local function colocar(kit, carpetas, raiz)
	for i, c in ipairs(Datos.Piezas) do
		local modelo = kit:FindFirstChild(c.p)
		if modelo then
			local s = c.s or 1
			local cf = CFrame.new(CX + c.x, c.y, c.z) * CFrame.Angles(0, math.rad(c.ry), 0) * CFrame.Angles(math.rad(c.rx or 0), 0, 0)
			local m = Instance.new("Model")
			m.Name = c.p
			for _, malla in modelo:GetChildren() do
				local k = malla:Clone()
				k.Size = malla.Size * s
				k.CFrame = cf * CFrame.new(malla:GetAttribute("Centro") * s) * GIRO
				if BRILLO[k.Name] then
					k.Color = BRILLO[k.Name]
				elseif TINTE[k.Name] then
					local sa = k:FindFirstChildOfClass("SurfaceAppearance")
					if sa then
						sa.Color = TINTE[k.Name]
					end
				end
				k.Parent = m
			end
			m.WorldPivot = cf
			local categoria = Datos.Categoria[c.p] or "Decoracion"
			if Datos.Animacion[c.p] then
				m:SetAttribute("Anim", Datos.Animacion[c.p])
			end
			local f = carpetas[categoria]
			if not f then
				f = Instance.new("Folder")
				f.Name = categoria
				f.Parent = raiz
				carpetas[categoria] = f
			end
			m.Parent = f
		end
		if i % 150 == 0 then
			task.wait()
		end
	end
end

local function luces(raiz)
	local f = Instance.new("Folder")
	f.Name = "Luces"
	f.Parent = raiz
	for _, l in ipairs(Datos.Luces) do
		local p = Instance.new("Part")
		p.Name = "Luz"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.one
		p.Position = Vector3.new(CX + l.x, l.y, l.z)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Shadows = rgb(l.r, l.g, l.b), l.alcance, l.brillo, false
		pl.Parent = p
		p:SetAttribute("Calida", l.r > l.b)
		p.Parent = f
	end
end

-- Cajas invisibles sencillas solo en el lado del lobby, que es por donde se anda
local function colisiones(raiz)
	local f = Instance.new("Folder")
	f.Name = "Colisiones"
	f.Parent = raiz
	for _, c in ipairs(Datos.Colisiones) do
		local p = Instance.new("Part")
		p.Name = "Colision"
		p.Anchored, p.CanTouch, p.CastShadow = true, false, false
		p.Transparency = 1
		p.Size = Vector3.new(c[4], c[5], c[6])
		p.Position = Vector3.new(CX + c[1], c[2] + c[5] / 2, c[3])
		p.Parent = f
	end
end

function PasilloDojo.Aplicar(map)
	local pas = map:FindFirstChild("Pasillo")
	local kit = ServerStorage:FindFirstChild("PasilloKit")
	if not pas or not kit or pas:FindFirstChild("Dojo") then
		return false
	end
	for _, n in Datos.Necesarias do
		if not kit:FindFirstChild(n) then
			warn("[PasilloDojo] Falta la pieza " .. n .. " en ServerStorage.PasilloKit: se deja el pasillo anterior")
			return false
		end
	end
	retirarAnterior(pas)
	vestirEstadio(pas)
	local raiz = Instance.new("Folder")
	raiz.Name = "Dojo"
	raiz.Parent = pas
	colocar(kit, {}, raiz)
	luces(raiz)
	colisiones(raiz)
	raiz:SetAttribute("Total", #raiz:GetDescendants())
	raiz:SetAttribute("Listo", true)
	return true
end

return PasilloDojo
