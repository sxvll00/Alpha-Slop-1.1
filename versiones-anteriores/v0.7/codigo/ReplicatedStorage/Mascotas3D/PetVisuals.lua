-- PetVisuals: variantes (Dorada, Arcoíris), efectos por rareza y miniaturas 3D (ViewportFrame).
local PetVisuals = {}

local GOLD = Color3.fromRGB(255, 196, 40)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

-- Variante Dorada (fusión de 5 iguales): la piel se vuelve oro, la cara y los efectos se quedan como están.
function PetVisuals.ApplyGolden(model)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local role = p:GetAttribute("Role")
			if role == nil or role == "detail" then
				local _, _, v = p.Color:ToHSV()
				p.Color = GOLD:Lerp(Color3.fromHSV(0.12, 0.75, math.clamp(v * 1.1, 0.45, 1)), 0.45)
				p.Material = Enum.Material.SmoothPlastic
				p.Reflectance = 0.18
			end
		end
	end
	model:SetAttribute("Variante", "Dorada")
	PetVisuals.AddParticles(model, ColorSequence.new(Color3.fromRGB(255, 230, 120)), 6)
end

-- Variante Arcoíris (idea de la nota 41: 5 doradas → Arcoíris). Los colores giran en PetVisuals.StepRainbow.
function PetVisuals.ApplyRainbow(model)
	local list = {}
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 and (p:GetAttribute("Role") == nil or p:GetAttribute("Role") == "detail") then
			local _, _, v = p.Color:ToHSV()
			table.insert(list, { p, p.Position.Y * 0.08 + p.Position.X * 0.03, math.clamp(v, 0.6, 1) })
			p.Material = Enum.Material.SmoothPlastic
		end
	end
	model:SetAttribute("Variante", "Arcoiris")
	PetVisuals.AddParticles(model, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 220, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 110, 255)) }), 8)
	return list
end

function PetVisuals.StepRainbow(list, t)
	for _, e in ipairs(list) do
		e[1].Color = Color3.fromHSV((t * 0.25 + e[2]) % 1, 0.7, e[3])
	end
end

function PetVisuals.AddParticles(model, color, rate)
	local root = model.PrimaryPart
	local a = Instance.new("Attachment")
	a.Name = "FX"
	a.Position = Vector3.new(0, model:GetExtentsSize().Y * 0.55, 0)
	a.Parent = root
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = SPARK
	pe.Color = color
	pe.Rate = rate
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Speed = NumberRange.new(0.5, 1.5)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	pe.LightEmission = 1
	pe.Parent = a
	return pe
end

-- Efectos según rareza: Épico brillitos, Legendario más brillo, Mítico luz, Secreto humo oscuro + luz magenta.
function PetVisuals.AddRarityFX(model, rarity, rarityColor)
	local c = rarityColor or Color3.new(1, 1, 1)
	if rarity == "Epico" then
		PetVisuals.AddParticles(model, ColorSequence.new(c), 2)
	elseif rarity == "Legendario" then
		PetVisuals.AddParticles(model, ColorSequence.new(c), 5)
	elseif rarity == "Mitico" or rarity == "Quimera" then
		PetVisuals.AddParticles(model, ColorSequence.new(c), 7)
		local l = Instance.new("PointLight")
		l.Color = c
		l.Range = 8
		l.Brightness = 1.2
		l.Parent = model.PrimaryPart
	elseif rarity == "Secreto" then
		local pe = PetVisuals.AddParticles(model, ColorSequence.new(Color3.fromRGB(255, 43, 214), Color3.fromRGB(0, 240, 255)), 10)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 43, 214)
		l.Range = 10
		l.Brightness = 1.6
		l.Parent = model.PrimaryPart
	end
end

-- Miniatura 3D: crea un ViewportFrame con la mascota mirando a cámara. spin = true para que gire.
function PetVisuals.Viewport(template, props, golden)
	local vf = Instance.new("ViewportFrame")
	vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(170, 170, 185)
	vf.LightColor = Color3.fromRGB(255, 255, 255)
	vf.LightDirection = Vector3.new(-0.4, -1, -0.6)
	for k, v in pairs(props or {}) do vf[k] = v end
	if not template then return vf end
	local m = template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") then d:Destroy() end
	end
	if golden then PetVisuals.ApplyGolden(m) ; for _, d in ipairs(m:GetDescendants()) do if d:IsA("ParticleEmitter") then d:Destroy() end end end
	m:PivotTo(CFrame.new())
	local world = Instance.new("WorldModel")
	world.Parent = vf
	m.Parent = world
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local cf, size = m:GetBoundingBox()
	local r = math.max(size.X, size.Y, size.Z)
	local center = cf.Position
	cam.CFrame = CFrame.lookAt(center + Vector3.new(-0.45, 0.3, -1).Unit * r * 2.2, center)
	cam.Parent = vf
	vf.CurrentCamera = cam
	return vf, m, cam, center, r
end

return PetVisuals
