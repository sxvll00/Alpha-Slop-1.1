-- LocalScript: StarterPlayerScripts/PasilloDojoFX
-- Animaciones y efectos del pasillo: todo es local (no gasta red) y se para cuando la cámara está lejos.
-- Un solo bucle mueve todo. Cada pieza lleva su propia fase y velocidad para que nada vaya sincronizado.

local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local P = Config.Pasillo
local Z0, Z1 = P.InicioZ, P.InicioZ - P.LargoZona
local CX = P.CentroX

local map = workspace:WaitForChild("Map", 60)
local pas = map and map:WaitForChild("Pasillo", 60)
local dojo = pas and pas:WaitForChild("Dojo", 60)
if not dojo then
	return
end
while not dojo:GetAttribute("Listo") do
	dojo:GetAttributeChangedSignal("Listo"):Wait()
end
for _ = 1, 120 do -- las piezas van llegando del servidor: se espera a tenerlas todas
	if #dojo:GetDescendants() >= (dojo:GetAttribute("Total") or 0) and dojo:FindFirstChild("Luces") then
		break
	end
	task.wait(0.25)
end
if not dojo:FindFirstChild("Luces") then
	return
end

local rgb = Color3.fromRGB
local VIOLETA, AZUL, APAGADO = rgb(142, 108, 196), rgb(112, 142, 204), rgb(58, 46, 84)
local movil = game:GetService("UserInputService").TouchEnabled
local CANTIDAD = movil and 0.5 or 1
local rng = Random.new()

local partes, bases, pasos = {}, {}, {} -- piezas que se mueven: CFrame base relativo al pivote y función de movimiento
local brillos, faroles = {}, {}
local destinos = {}

local function mover(modelo, f)
	local pivote = modelo:GetPivot()
	for _, p in modelo:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(partes, p)
			table.insert(bases, { pivote, pivote:ToObjectSpace(p.CFrame) })
			table.insert(pasos, f)
		end
	end
end

local function energia(modelo)
	local r = {}
	for _, p in modelo:GetChildren() do
		if p:IsA("BasePart") and p.Name == "energia" then
			table.insert(r, p)
		end
	end
	return r
end

for _, m in dojo:GetDescendants() do
	local tipo = m:IsA("Model") and m:GetAttribute("Anim")
	if tipo then
		local fase, vel = rng:NextNumber(0, 100), rng:NextNumber(0.8, 1.25)
		local z = m:GetPivot().Position.Z
		if tipo == "pergamino" then
			mover(m, function(t)
				return CFrame.Angles(math.rad(math.noise(t * 0.22 * vel, fase) * 5 - 1.5), 0, math.rad(math.noise(t * 0.17 * vel, fase + 9) * 2.5))
			end)
		elseif tipo == "talisman" then
			mover(m, function(t)
				return CFrame.new(0, math.sin(t * 0.7 * vel + fase) * 0.16, 0.35 + math.noise(t * 0.3, fase) * 0.25)
					* CFrame.Angles(0, math.rad(math.noise(t * 0.25 * vel, fase) * 22), math.rad(math.noise(t * 0.3 * vel, fase + 5) * 12))
			end)
		elseif tipo == "farol" then
			mover(m, function(t)
				return CFrame.Angles(math.rad(math.noise(t * 0.28 * vel, fase) * 5), 0, math.rad(math.noise(t * 0.24 * vel, fase + 7) * 5))
			end)
		elseif tipo == "cadena" then
			mover(m, function(t)
				return CFrame.Angles(math.rad(math.noise(t * 0.2 * vel, fase) * 4), 0, math.rad(math.noise(t * 0.2 * vel, fase + 3) * 4))
			end)
		elseif tipo == "sello" then
			local giro = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(2.5, 5)
			mover(m, function(t)
				return CFrame.Angles(0, 0, math.rad(t * giro))
			end)
		end
		for _, p in energia(m) do
			table.insert(brillos, { p = p, tipo = tipo, fase = fase, vel = vel, z = z })
		end
	end
end
for _, l in dojo.Luces:GetChildren() do
	local pl = l:FindFirstChildOfClass("PointLight")
	if pl then
		table.insert(faroles, { l = pl, b = pl.Brightness, fase = rng:NextNumber(0, 100), calida = l:GetAttribute("Calida") })
	end
end

-- ---------- partículas ----------
local fx = Instance.new("Folder")
fx.Name = "DojoFX"
fx.Parent = workspace
local emisores = {}

local function zona(cf, size, props)
	local p = Instance.new("Part")
	p.Name = "ZonaFX"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size, p.CFrame = size, cf
	p.Parent = fx
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		e[k] = v
	end
	e.Rate *= CANTIDAD
	e.Enabled = false
	e.Parent = p
	table.insert(emisores, e)
	return e
end

local CHISPA, HUMO = "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/smoke_main.dds"
local function aparecer(maximo)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, maximo), NumberSequenceKeypoint.new(0.7, maximo), NumberSequenceKeypoint.new(1, 1) })
end
local zc, largo = (Z0 + Z1) / 2, Z0 - Z1
for _, s in { -1, 1 } do
	-- motas de energía que suben despacio junto a los muros (el centro queda limpio)
	zona(CFrame.new(CX + s * 37, 3, zc), Vector3.new(10, 4, largo), { Texture = CHISPA, Rate = 9, Lifetime = NumberRange.new(6, 10), Speed = NumberRange.new(0.6, 1.8),
		SpreadAngle = Vector2.new(35, 35), Drag = 0.1, RotSpeed = NumberRange.new(-30, 30), Size = NumberSequence.new(0.22, 0.4), Color = ColorSequence.new(VIOLETA, AZUL),
		Transparency = aparecer(0.35), LightEmission = 0.7 })
	-- humo muy bajo y casi transparente
	zona(CFrame.new(CX + s * 36, 0.6, zc), Vector3.new(14, 0.5, largo), { Texture = HUMO, Rate = 3, Lifetime = NumberRange.new(8, 12), Speed = NumberRange.new(0.3, 0.8),
		SpreadAngle = Vector2.new(80, 80), RotSpeed = NumberRange.new(-8, 8), Size = NumberSequence.new(5, 10), Color = ColorSequence.new(rgb(86, 78, 112)),
		Transparency = aparecer(0.9), LightInfluence = 1 })
end
-- transición: estelas que corren hacia la carrera por los lados y por arriba
for _, c in { { -36, 14, 6, 24 }, { 36, 14, 6, 24 }, { 0, 37, 60, 4 } } do
	zona(CFrame.new(CX + c[1], c[2], -294), Vector3.new(c[3], c[4], 2), { Texture = CHISPA, Rate = 10, Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(18, 30),
		EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(3, 3), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = NumberSequence.new(0.5, 0.15), Squash = NumberSequence.new(1.6), Color = ColorSequence.new(AZUL, VIOLETA), Transparency = aparecer(0.3), LightEmission = 0.8 })
end
-- fragmentos alrededor de los cristales y los sellos
for _, m in dojo:GetDescendants() do
	if m:IsA("Model") and (m.Name == "Cristal" or m.Name == "Sello") then
		local sello = m.Name == "Sello"
		zona(CFrame.new(m:GetPivot().Position + Vector3.new(0, 0.6, 0)), sello and Vector3.new(14, 0.4, 14) or Vector3.new(4, 2, 4), { Texture = CHISPA, Rate = sello and 5 or 4,
			Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(0.6, 1.6), SpreadAngle = Vector2.new(20, 20), Size = NumberSequence.new(0.3, 0),
			Color = ColorSequence.new(VIOLETA), Transparency = aparecer(0.25), LightEmission = 0.8 })
	end
end

-- ---------- descargas violetas ----------
local puntos = {}
for _, m in dojo:GetDescendants() do
	if m:IsA("Model") and (m.Name == "Cristal" or m.Name == "MarcoEnergia") then
		table.insert(puntos, m)
	end
end
local rayos = {}
for i = 1, 5 do
	local r = Instance.new("Part")
	r.Name = "Descarga"
	r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch, r.CastShadow = true, false, false, false, false
	r.Material, r.Color, r.Transparency = Enum.Material.Neon, rgb(156, 112, 240), 1
	r.Parent = fx
	rayos[i] = r
end
local function descarga()
	if #puntos == 0 then
		return
	end
	local m = puntos[rng:NextInteger(1, #puntos)]
	local a
	if m.Name == "Cristal" then
		a = m:GetPivot().Position + Vector3.new(0, 4, 0)
	else
		a = m:GetPivot().Position + Vector3.new((rng:NextNumber() < 0.5 and -1 or 1) * 40.5, rng:NextNumber(6, 28), 0)
	end
	local dir = Vector3.new(a.X > CX and 0.15 or -0.15, rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit
	for _, r in rayos do
		local b = a + (dir + rng:NextUnitVector() * 0.7).Unit * rng:NextNumber(0.9, 1.8)
		r.Size = Vector3.new(0.09, 0.09, (b - a).Magnitude)
		r.CFrame = CFrame.lookAt((a + b) / 2, b)
		r.Transparency = 0.1
		a = b
	end
	task.spawn(function()
		for k = 1, 5 do
			task.wait(0.035)
			for _, r in rayos do
				r.Transparency = k == 2 and 0.7 or math.min(1, 0.1 + k * 0.18)
			end
		end
	end)
end

-- ---------- cámara despejada al montar ----------
-- La puerta del lobby (Remodelacion.GranPuerta) queda entre la cámara y la montura en la presentación y la cuenta
-- atrás: mientras dura, se vuelve casi transparente solo en esta pantalla. No se modifica la puerta.
local Lighting = game:GetService("Lighting")
local despejada = false
local function despejar(si)
	if si == despejada then
		return
	end
	despejada = si
	local remo = map:FindFirstChild("Remodelacion")
	local puerta = remo and remo:FindFirstChild("GranPuerta")
	if puerta then
		for _, d in puerta:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = si and 0.9 or 0
			end
		end
	end
end

-- ---------- bucle ----------
local camera = workspace.CurrentCamera
local activo, acumulado, proxima = false, 0, 2
RunService.Heartbeat:Connect(function(dt)
	camera = workspace.CurrentCamera
	local c = camera.CFrame.Position
	despejar(Lighting:GetAttribute("Cinematica") == true and c.Z > Z0 and c.Z < Z0 + 60 and math.abs(c.X - CX) < 45)
	local cerca = c.Z < Z0 + 130 and c.Z > Z1 - 60 and math.abs(c.X - CX) < 140
	if cerca ~= activo then
		activo = cerca
		for _, e in emisores do
			e.Enabled = cerca
		end
	end
	if not cerca then
		return
	end
	acumulado += dt
	if acumulado < (movil and 1 / 20 or 1 / 40) then
		return
	end
	local paso = acumulado
	acumulado = 0
	local t = os.clock()
	for i, f in pasos do
		destinos[i] = bases[i][1] * f(t) * bases[i][2]
	end
	if #partes > 0 then
		workspace:BulkMoveTo(partes, destinos, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, b in brillos do
		local k
		if b.tipo == "marco" then -- la luz recorre los marcos hacia la carrera
			k = 0.45 + 0.55 * math.max(0, math.sin(t * 2.1 + b.z * 0.11)) ^ 2
		elseif b.tipo == "conducto" then -- pulso que viaja por las líneas de los muros
			k = 0.35 + 0.65 * math.max(0, math.sin(t * 1.1 + b.z * 0.035)) ^ 6
		else
			k = 0.6 + 0.28 * math.sin(t * 0.9 * b.vel + b.fase) + 0.12 * math.noise(t * 0.8, b.fase)
		end
		local avance = math.clamp((Z0 - b.z) / (Z0 - Z1), 0, 1)
		b.p.Color = APAGADO:Lerp(VIOLETA:Lerp(AZUL, avance * 0.55), math.clamp(k, 0, 1))
	end
	for _, f in faroles do
		f.l.Brightness = f.b * (f.calida and 1 + math.noise(t * 1.7, f.fase) * 0.28 or 1 + math.sin(t * 0.6 + f.fase) * 0.12)
	end
	proxima -= paso
	if proxima <= 0 then
		proxima = rng:NextNumber(1.6, 5)
		descarga()
	end
end)
