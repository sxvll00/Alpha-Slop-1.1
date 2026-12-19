-- LocalScript: StarterPlayerScripts/BiomasCliente  (ALPHA 1.3)
-- Cambia cómo se ve el mapa según el bioma que elige ESTE jugador en la ventana "Biomas" (atributo local BiomaVisual).
--   · Repinta muralla, muros del pasillo, copas, setos y lo que hoy es nieve, y el color del terreno.
--   · Esconde los adornos de invierno del lobby y pone los del bioma en los mismos sitios.
-- Todo son cambios locales: no se replican, no chocan y no tocan parcelas, casas, decoración comprada ni posiciones.
-- Se hace por tandas para que no haya tirones. La Tundra es el mapa original y lo deja todo como estaba.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local BV = require(ReplicatedStorage:WaitForChild("BiomasVisuales"))
local jugador = Players.LocalPlayer

local POR_TANDA = 350 -- piezas repintadas por fotograma
local PAPEL = {}
for papel, nombres in pairs({
	oscuro = { "FondoMuralla", "CoronaTorre", "ZocaloMuro", "ZocaloPasillo", "BasaPasillo" },
	medio = { "PilastraMuro", "DintelNicho", "ArcoNicho", "ContrafuertePasillo", "DintelPasillo", "PilastraPasillo" },
	claro = { "CornisaTorre", "MensulaTorre", "CornisaMuro", "ImpostaMuro", "MarcoVentana", "AlmenaHielo", "ImpostaPasillo", "CornisaPasillo",
		"CapitelPasillo", "BloqueHieloSuelto" },
	remate = { "NieveMuro", "NieveAlmena", "BultoNieve", "GotaNieve", "MontonNieve", "MontonEsquina", "RemateMuro", "NieveTecho", "NieveFarola" },
	hoja = { "Copa", "Arbusto", "HojaArco", "Seto", "SetoParque", "SetoMurete", "NieveCopa", "NieveSeto" },
	acento = { "VentanaTorre" },
	oculto = { "Carambano", "LazoFarola" },
	cristal = { "CristalHielo", "CristalEsquina" },
}) do
	for _, n in ipairs(nombres) do
		PAPEL[n] = papel
	end
end

local map = workspace:WaitForChild("Map", 120)
local ancla = map and map:WaitForChild("PuntosBioma", 120)
if not ancla then
	return
end
local esperados = ancla:GetAttribute("PuntosMuralla") or 0
local t0 = os.clock()
while #ancla:GetChildren() < esperados and os.clock() - t0 < 20 do
	task.wait(0.2)
end
task.wait(1)

-- ===================== CATÁLOGO DE PIEZAS (una sola vez) =====================
-- Rectángulos de las parcelas: lo que cae dentro es del jugador que la tiene y no se toca
local rects = {}
local granjas = map:FindFirstChild("Granjas")
for _, pc in ipairs(granjas and granjas:GetChildren() or {}) do
	if pc:IsA("Model") and pc.Name:find("^Parcela%d") then
		local cf, s = pc:GetBoundingBox()
		table.insert(rects, { cf.X - s.X / 2 - 1, cf.X + s.X / 2 + 1, cf.Z - s.Z / 2 - 1, cf.Z + s.Z / 2 + 1 })
	end
end
local function enParcela(p)
	for _, r in ipairs(rects) do
		if p.X > r[1] and p.X < r[2] and p.Z > r[3] and p.Z < r[4] then
			return true
		end
	end
	return false
end

local piezas = {} -- { pieza, papel, color, material, variación }
local apagables = {} -- luces, partículas y rótulos de los adornos escondidos: { objeto, Enabled }
local pinos = {} -- sitio de cada pino del lobby
local function apuntar(p, papel)
	local q = p.Position
	local var = ((math.floor(q.X * 3.7) + math.floor(q.Y * 5.3) + math.floor(q.Z * 2.9)) % 7 - 3) * 0.022
	table.insert(piezas, { p, papel, p.Color, p.Material, var })
end
local function esconder(raiz)
	for _, d in ipairs(raiz:GetDescendants()) do
		if d:IsA("BasePart") then
			apuntar(d, "oculto")
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("Beam") then
			table.insert(apagables, { d, d.Enabled })
		end
	end
end
local function catalogar()
	local nav = map:FindFirstChild("Navidad")
	local muralla = nav and nav:FindFirstChild("MurallasHielo")
	local deco = nav and nav:FindFirstChild("DecoNavidadLobby")
	local nieves = nav and nav:FindFirstChild("NieveSobreCosas")
	for _, d in ipairs(muralla and muralla:GetChildren() or {}) do
		if d:IsA("BasePart") then
			if d.Name == "BloqueHielo" or d.Name == "BloqueTorre" then
				apuntar(d, d.Material == Enum.Material.Ice and "claro" or "oscuro")
			elseif PAPEL[d.Name] then
				apuntar(d, PAPEL[d.Name])
			elseif d.Transparency < 1 then
				apuntar(d, "oculto") -- cables y bombillas de las guirnaldas, copos...
			end
		else
			esconder(d)
		end
	end
	if deco then
		for _, d in ipairs(deco:GetChildren()) do
			if d:IsA("Model") and d.Name:find("Pino") then
				local cf, s = d:GetBoundingBox()
				if not enParcela(cf.Position) then
					table.insert(pinos, CFrame.new(cf.X, cf.Y - s.Y / 2, cf.Z) * CFrame.Angles(0, (cf.X * 7 + cf.Z * 3) % 6.28, 0))
				end
			end
		end
		esconder(deco)
	end
	for _, d in ipairs(nieves and nieves:GetChildren() or {}) do
		if d:IsA("BasePart") and PAPEL[d.Name] and not enParcela(d.Position) then
			apuntar(d, PAPEL[d.Name])
		end
	end
	-- muros del pasillo: losa oscura y cuadros claro/medio
	local pas = map:FindFirstChild("Pasillo")
	local muros, relieve = pas and pas:FindFirstChild("Muros"), pas and pas:FindFirstChild("Relieve")
	for _, d in ipairs(muros and muros:GetChildren() or {}) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			if d.Name == "RemateMuro" then
				apuntar(d, "remate")
			elseif d.Size.Y >= 59 then
				apuntar(d, "oscuro")
			else
				apuntar(d, d.Material == Enum.Material.Ice and "claro" or "medio")
			end
		end
	end
	for _, d in ipairs(relieve and relieve:GetChildren() or {}) do
		if PAPEL[d.Name] then
			apuntar(d, PAPEL[d.Name])
		end
	end
	-- copas y setos del lobby (nunca los de las parcelas)
	for _, top in ipairs(map:GetChildren()) do
		if top.Name ~= "Granjas" and top.Name ~= "Navidad" and top.Name ~= "Pasillo" then
			for _, d in ipairs(top:GetDescendants()) do
				if d:IsA("BasePart") and PAPEL[d.Name] == "hoja" and d.Transparency < 1 and not enParcela(d.Position) then
					apuntar(d, "hoja")
				end
			end
		end
	end
end
catalogar()

-- ===================== APLICAR =====================
local BLANCO, NEGRO = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local NIEVE = Enum.Material.Snow
local turno = 0
local adornos = nil
local nieveOriginal = workspace.Terrain:GetMaterialColor(NIEVE)

local function matiz(c, var)
	return var >= 0 and c:Lerp(BLANCO, var) or c:Lerp(NEGRO, -var)
end

local function pintar(q, b)
	local p, papel = q[1], q[2]
	if b.nieve then
		p.Color, p.Material, p.LocalTransparencyModifier = q[3], q[4], 0
		return
	end
	if papel == "oculto" or (papel == "cristal" and not b.cristales) then
		p.LocalTransparencyModifier = 1
		return
	end
	p.LocalTransparencyModifier = 0
	if papel == "hoja" then
		p.Color, p.Material = matiz(b.hoja, q[5] * 2), q[4] == NIEVE and Enum.Material.LeafyGrass or q[4]
	elseif papel == "acento" or papel == "cristal" then
		p.Color = b.acento
	else
		local s = b[papel]
		local color = s[1]
		if b.arcoiris and (papel == "oscuro" or papel == "medio") then -- franjas de arcoíris a lo largo del muro
			local u = p.Position
			color = Color3.fromHSV(((u.X + u.Z) / 160) % 1, papel == "oscuro" and 0.6 or 0.42, 1)
		end
		p.Color, p.Material = matiz(color, q[5]), s[2]
	end
end

local function poner(b, mio)
	local carpeta = Instance.new("Folder")
	carpeta.Name = "AdornosBioma" -- (creada en el cliente: solo la ve este jugador)
	carpeta.Parent = workspace
	adornos = carpeta
	local bajo = Lighting:GetAttribute("EfectosBajos") == true or Lighting:GetAttribute("CalidadVFX") == "LOW"
	local molde = { alto = BV.Maqueta(b.alto), medio = BV.Maqueta(b.medioP), pie = BV.Maqueta(b.pie) }
	local lista = {}
	for _, a in ipairs(ancla:GetChildren()) do
		if a:IsA("Attachment") then
			local n = a.Name
			local tipo = n == "Torre" and "alto" or (n == "Pie" or n == "PasilloPie") and "pie" or "medio"
			table.insert(lista, { tipo, a.WorldCFrame, n == "Torre" and 1.25 or n == "PasilloAlto" and 1.5 or 1 })
		end
	end
	for _, cf in ipairs(pinos) do
		table.insert(lista, { "medio", cf, 1.25 })
	end
	for i, l in ipairs(lista) do
		if turno ~= mio then
			break
		end
		if not bajo or i % 2 == 0 then -- con calidad baja, la mitad de adornos
			local m = molde[l[1]]:Clone()
			m:ScaleTo(l[3] * (0.88 + (i * 37 % 25) / 100))
			m:PivotTo(l[2])
			m.Parent = carpeta
		end
		if i % 14 == 0 then
			task.wait()
		end
	end
	for _, m in pairs(molde) do
		m:Destroy()
	end
end

local puesto = "Tundra"
local function aplicar(id)
	if id == puesto then
		return
	end
	puesto = id
	turno += 1
	local mio = turno
	local b = BV.Get(id)
	if adornos then
		adornos:Destroy()
		adornos = nil
	end
	workspace.Terrain:SetMaterialColor(NIEVE, b.nieve and nieveOriginal or b.suelo)
	for _, q in ipairs(apagables) do
		q[1].Enabled = b.nieve == true and q[2]
	end
	for i, q in ipairs(piezas) do
		if turno ~= mio then
			return -- ha elegido otro mientras tanto
		end
		if q[1].Parent then
			pintar(q, b)
		end
		if i % POR_TANDA == 0 then
			task.wait()
		end
	end
	if not b.nieve then
		poner(b, mio)
	end
end

local function mirar()
	task.spawn(aplicar, jugador:GetAttribute("BiomaVisual") or "Tundra")
end
jugador:GetAttributeChangedSignal("BiomaVisual"):Connect(mirar)
mirar()
