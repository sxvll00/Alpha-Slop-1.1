-- ModuleScript: StarterPlayer/StarterPlayerScripts/ThrowCinematic  (hijo al lado de ClientUI)
-- Cinemática de lanzamiento estilo "gacha":
--   1. Escena aparte: acantilado flotante de noche frente a un agujero hacia el vacío.
--   2. Una copia de tu personaje coge impulso y lanza el objeto, que cae en el agujero.
--   3. Oscuridad... y el agujero se ilumina y parpadea con el COLOR DE LA RAREZA.
--   4. Sale el anuncio de la mascota: estrellas, rareza, multiplicador y probabilidad que tenía.
-- Todo ocurre solo en tu pantalla (cliente). El resultado ya lo decidió el servidor antes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local M3D = ReplicatedStorage:WaitForChild("Mascotas3D")
local PetVisuals = require(M3D:WaitForChild("PetVisuals"))
local PetAnimator = require(M3D:WaitForChild("PetAnimator"))
local PetModels = ReplicatedStorage:WaitForChild("ModelosMascotas")
local ThrowModels = ReplicatedStorage:WaitForChild("ModelosLanzables")

local player = Players.LocalPlayer
local Cinematic = {}

-- =====================================================================
-- AJUSTES
-- =====================================================================
local ORIGIN = Vector3.new(0, 900, 4000) -- dónde se construye la escena (lejos del mapa)
local PIT_OFFSET = Vector3.new(0, -6, -46) -- centro del agujero respecto al acantilado
local PIT_RADIUS = 18

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WHITE = rgb(255, 255, 255)
local OUTLINE = rgb(10, 10, 25)
local GOLD = rgb(255, 204, 51)
local TITLE = Enum.Font.FredokaOne
local BODY = Enum.Font.GothamBold

-- Parpadeos según rareza: las mejores hacen más suspense.
local BLINKS = { [0] = 1, [1] = 2, [2] = 2, [3] = 3, [4] = 3, [5] = 4 }

-- =====================================================================
-- HELPERS
-- =====================================================================
local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function tween(inst, time, props, style, dir)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local skipping = false
-- Espera que se corta si el jugador pulsa "Saltar".
local function wait(t)
	local start = os.clock()
	while os.clock() - start < t do
		if skipping then
			return false
		end
		task.wait()
	end
	return true
end

local function rarityColor(rarityKey)
	if rarityKey == "Secreto" then
		return rgb(255, 255, 255)
	end
	return Config.Rarities[rarityKey].color
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 80, 80)), ColorSequenceKeypoint.new(0.25, rgb(255, 220, 60)),
	ColorSequenceKeypoint.new(0.5, rgb(80, 255, 140)), ColorSequenceKeypoint.new(0.75, rgb(80, 160, 255)),
	ColorSequenceKeypoint.new(1, rgb(200, 80, 255)),
})

local function thousands(n)
	local str = tostring(n)
	local out = str:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return out
end

-- 0.004 -> "1 entre 250  (0,40%)"
local function formatChance(p)
	if not p or p <= 0 then
		return "?"
	end
	local oneIn = math.max(1, math.floor(1 / p + 0.5))
	local pct = p * 100
	local pctText
	if pct >= 10 then
		pctText = string.format("%.0f", pct)
	elseif pct >= 0.1 then
		pctText = string.format("%.2f", pct)
	else
		pctText = string.format("%.4f", pct)
	end
	pctText = pctText:gsub("%.", ",")
	return "1 entre " .. thousands(oneIn) .. "  (" .. pctText .. "%)"
end

-- =====================================================================
-- ESCENARIO (se construye una vez y se reutiliza)
-- =====================================================================
local scene = nil

local function buildScene()
	local folder = make("Folder", { Name = "EscenaLanzamiento" }, workspace)
	local rock = rgb(60, 58, 72)

	-- Acantilado donde está el personaje
	make("Part", { Name = "Acantilado", Anchored = true, Size = Vector3.new(26, 40, 26), Material = Enum.Material.Slate,
		Color = rock, CFrame = CFrame.new(ORIGIN - Vector3.new(0, 20, 0)) }, folder)
	-- Rocas flotantes de decoración
	local rng = Random.new(7)
	for i = 1, 14 do
		local s = rng:NextNumber(4, 14)
		make("Part", { Anchored = true, CanCollide = false, Size = Vector3.new(s, s * 0.7, s), Material = Enum.Material.Slate,
			Color = rock:Lerp(rgb(30, 30, 45), rng:NextNumber()),
			CFrame = CFrame.new(ORIGIN + Vector3.new(rng:NextNumber(-120, 120), rng:NextNumber(-60, 30), rng:NextNumber(-150, 20)))
				* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)) }, folder)
	end

	-- El agujero: anillo de roca + disco negro (el vacío) + disco de luz (apagado)
	local pitCenter = ORIGIN + PIT_OFFSET
	local vertical = CFrame.Angles(0, 0, math.rad(90)) -- los cilindros de Roblox van en el eje X
	make("Part", { Name = "Borde", Anchored = true, Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate,
		Color = rock, Size = Vector3.new(6, PIT_RADIUS * 2 + 10, PIT_RADIUS * 2 + 10),
		CFrame = CFrame.new(pitCenter - Vector3.new(0, 3, 0)) * vertical }, folder)
	make("Part", { Name = "Vacio", Anchored = true, CanCollide = false, Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic, Color = rgb(0, 0, 0), Size = Vector3.new(0.4, PIT_RADIUS * 2, PIT_RADIUS * 2),
		CFrame = CFrame.new(pitCenter + Vector3.new(0, 0.1, 0)) * vertical }, folder)
	-- Anillo mágico alrededor del agujero para que se vea en la oscuridad
	make("Part", { Name = "AnilloMagico", Anchored = true, CanCollide = false, Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon, Color = rgb(130, 90, 255), Transparency = 0.2,
		Size = Vector3.new(0.2, PIT_RADIUS * 2 + 2, PIT_RADIUS * 2 + 2),
		CFrame = CFrame.new(pitCenter + Vector3.new(0, 0.05, 0)) * vertical }, folder)
	-- Luz suave de "luna" sobre el acantilado para ver al personaje
	local moon = make("Part", { Name = "Luna", Anchored = true, CanCollide = false, Transparency = 1, Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(ORIGIN + Vector3.new(6, 16, 6)) }, folder)
	make("PointLight", { Range = 40, Brightness = 2.5, Color = rgb(170, 180, 255) }, moon)
	local glow = make("Part", { Name = "Brillo", Anchored = true, CanCollide = false, Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon, Color = WHITE, Transparency = 1, Size = Vector3.new(0.4, PIT_RADIUS * 2 - 2, PIT_RADIUS * 2 - 2),
		CFrame = CFrame.new(pitCenter + Vector3.new(0, 0.3, 0)) * vertical }, folder)
	local light = make("PointLight", { Range = 60, Brightness = 0, Color = WHITE, Shadows = false }, glow)
	-- Columna de luz que sube del agujero al final
	local beam = make("Part", { Name = "Columna", Anchored = true, CanCollide = false, Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon, Color = WHITE, Transparency = 1, Size = Vector3.new(160, 10, 10),
		CFrame = CFrame.new(pitCenter + Vector3.new(0, 80, 0)) * vertical }, folder)
	-- Partículas que salen del agujero
	local att = make("Attachment", {}, glow)
	local particles = make("ParticleEmitter", { Enabled = false, Rate = 60, Lifetime = NumberRange.new(1.2, 2),
		Speed = NumberRange.new(20, 45), SpreadAngle = Vector2.new(25, 25), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		EmissionDirection = Enum.NormalId.Right }, att) -- "Right" del cilindro = hacia arriba

	scene = {
		folder = folder, glow = glow, light = light, beam = beam, particles = particles,
		pitCenter = pitCenter, standPos = ORIGIN + Vector3.new(0, 3, -8),
	}
end

-- =====================================================================
-- COPIA DEL PERSONAJE + ANIMACIÓN DE LANZAR (sin assets: mueve el hombro)
-- =====================================================================
local function makeDummy()
	local character = player.Character
	if not character then
		return nil
	end
	local old = character.Archivable
	character.Archivable = true
	local dummy = character:Clone()
	character.Archivable = old
	if not dummy then
		return nil
	end
	for _, d in ipairs(dummy:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.PlatformStand = true
	end
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = true
	end
	dummy.Name = "LanzadorCinematica"
	-- mirando hacia el agujero
	dummy:PivotTo(CFrame.lookAt(scene.standPos, Vector3.new(scene.pitCenter.X, scene.standPos.Y, scene.pitCenter.Z)))
	dummy.Parent = scene.folder
	return dummy
end

-- Devuelve el motor del hombro derecho y una función ángulo -> rotación.
-- R15 ("RightShoulder") gira en el eje X; R6 ("Right Shoulder") en el eje Z. Ángulo positivo = brazo hacia delante.
local function findShoulder(dummy)
	for _, d in ipairs(dummy:GetDescendants()) do
		if d:IsA("Motor6D") and d.Name == "RightShoulder" then
			return d, function(a)
				return CFrame.Angles(a, 0, 0)
			end
		elseif d:IsA("Motor6D") and d.Name == "Right Shoulder" then
			return d, function(a)
				return CFrame.Angles(0, 0, a)
			end
		end
	end
	return nil, nil
end

local function findHand(dummy)
	return dummy:FindFirstChild("RightHand") or dummy:FindFirstChild("Right Arm") or dummy:FindFirstChild("HumanoidRootPart")
end

-- =====================================================================
-- ANUNCIO DE LA MASCOTA
-- =====================================================================
local function showReveal(gui, result)
	local pet = Formulas.FindPet(result.pet.name)
	local rarity = Config.Rarities[result.pet.rarity]
	local color = rarityColor(result.pet.rarity)
	local isSecret = result.pet.rarity == "Secreto"

	local overlay = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50 }, gui)
	tween(overlay, 0.25, { BackgroundTransparency = 0.35 })

	-- "Rayos" detrás de la tarjeta: un cuadrado enorme con degradado que gira
	local rays = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromOffset(700, 700), BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, ZIndex = 51 }, overlay)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, rays)
	local raysGrad = make("UIGradient", {
		Color = isSecret and RAINBOW or ColorSequence.new(color, color),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.15, 1), NumberSequenceKeypoint.new(0.3, 0.2),
			NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(0.75, 1),
			NumberSequenceKeypoint.new(1, 0.2),
		}),
	}, rays)

	local card = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromOffset(460, 440), BackgroundColor3 = WHITE, ZIndex = 52 }, overlay)
	make("UICorner", { CornerRadius = UDim.new(0, 26) }, card)
	make("UIStroke", { Color = OUTLINE, Thickness = 5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	make("UIGradient", { Rotation = 90,
		Color = isSecret and RAINBOW or ColorSequence.new(color:Lerp(WHITE, 0.25), color:Lerp(rgb(20, 20, 40), 0.55)) }, card)
	local pop = make("UIScale", { Scale = 0.2 }, card)

	-- Escala según pantalla
	local camera = workspace.CurrentCamera
	local screenScale = math.clamp(math.min(camera.ViewportSize.X / 1280, camera.ViewportSize.Y / 720), 0.55, 1.25)
	make("UIScale", { Scale = screenScale }, rays)

	local function label(props)
		local l = make("TextLabel", { BackgroundTransparency = 1, TextColor3 = WHITE, Font = TITLE, TextScaled = true,
			TextStrokeTransparency = 0, TextStrokeColor3 = OUTLINE, ZIndex = 53 }, card)
		for k, v in pairs(props) do
			l[k] = v
		end
		return l
	end

	label({ Text = rarity.tier >= 3 and "✨ ¡INCREÍBLE! ✨" or "¡NUEVA MASCOTA!", Size = UDim2.new(1, -30, 0, 34),
		Position = UDim2.fromOffset(15, 14) })
	label({ Text = string.rep("★", rarity.tier + 1), TextColor3 = GOLD, Size = UDim2.new(1, -30, 0, 30), Position = UDim2.fromOffset(15, 50) })
	local petIcon = pet and pet.icon or "❔"
	local petTpl = PetModels:FindFirstChild(result.pet.name)
	if petTpl then
		-- Mascota 3D animada que gira en la tarjeta
		local vf, m, cam, center, r = PetVisuals.Viewport(petTpl, { Size = UDim2.fromOffset(150, 150),
			Position = UDim2.new(0.5, -75, 0, 76), ZIndex = 53 }, result.golden)
		vf.Parent = card
		local rig = PetAnimator.Setup(m)
		PetAnimator.Celebrate(rig)
		task.spawn(function()
			local t0 = os.clock()
			while vf.Parent do
				local dt = task.wait()
				local a = (os.clock() - t0) * 0.8
				cam.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(a), 0.3, -math.cos(a)).Unit * r * 2.2, center)
				PetAnimator.Step(rig, dt, 0)
			end
		end)
	elseif string.find(petIcon, "rbxassetid://", 1, true) then
		make("ImageLabel", { BackgroundTransparency = 1, Image = petIcon, Size = UDim2.fromOffset(130, 130),
			Position = UDim2.new(0.5, -65, 0, 86), ZIndex = 53 }, card)
	else
		label({ Text = petIcon, TextStrokeTransparency = 1, Size = UDim2.fromOffset(130, 130), Position = UDim2.new(0.5, -65, 0, 86) })
	end
	label({ Text = result.pet.name, Size = UDim2.new(1, -30, 0, 46), Position = UDim2.fromOffset(15, 222) })

	-- Píldora con la rareza en su color
	local pill = make("Frame", { Size = UDim2.fromOffset(200, 36), Position = UDim2.new(0.5, -100, 0, 274),
		BackgroundColor3 = isSecret and rgb(30, 30, 30) or color, ZIndex = 53 }, card)
	make("UICorner", { CornerRadius = UDim.new(0, 18) }, pill)
	make("UIStroke", { Color = WHITE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, pill)
	make("TextLabel", { BackgroundTransparency = 1, Text = Formulas.Upper(rarity.label), TextColor3 = WHITE, Font = TITLE,
		TextScaled = true, TextStrokeTransparency = 0, TextStrokeColor3 = OUTLINE, Size = UDim2.new(1, -16, 0.8, 0),
		Position = UDim2.new(0, 8, 0.1, 0), ZIndex = 54 }, pill)

	label({ Text = "🎲 Probabilidad: " .. formatChance(result.chance or 0), Size = UDim2.new(1, -40, 0, 28),
		Position = UDim2.fromOffset(20, 322) })
	local extra = string.format("💪 x%s entreno  ·  📏 %s m  ·  💰 +%s", tostring(result.pet.mult),
		Formulas.Abbrev(result.height), Formulas.Abbrev(result.coins))
	if result.newRecord then
		extra ..= "  ·  <font color='#FFD700'>¡RÉCORD!</font>"
	end
	label({ Text = extra, Font = BODY, RichText = true, Size = UDim2.new(1, -40, 0, 22), Position = UDim2.fromOffset(20, 358) })
	local fullMsg = nil
	if result.sold then
		fullMsg = string.format("🎒 Inventario lleno: se ha vendido por %s monedas", Formulas.Abbrev(result.sold.coins))
	elseif result.replaced then
		fullMsg = string.format("🎒 Inventario lleno: sustituye a tu %s (vendido por %s)", result.replaced.name,
			Formulas.Abbrev(result.replaced.coins))
	end
	if fullMsg then
		label({ Text = fullMsg, Font = BODY, TextColor3 = rgb(255, 170, 110), TextScaled = true,
			Size = UDim2.new(1, -40, 0, 18), Position = UDim2.fromOffset(20, 384) })
	end
	label({ Text = "Toca para continuar", Font = BODY, TextColor3 = rgb(220, 220, 235), Size = UDim2.new(1, -40, 0, 16),
		Position = UDim2.new(0, 20, 1, -26) })

	-- Entrada con rebote + rayos girando
	tween(pop, 0.45, { Scale = screenScale }, Enum.EasingStyle.Back)
	local spinning = true
	task.spawn(function()
		while spinning do
			raysGrad.Rotation = (raysGrad.Rotation + 1) % 360
			task.wait()
		end
	end)

	-- Se cierra al tocar, o solo a los 6 segundos
	local closed = false
	overlay.Activated:Connect(function()
		closed = true
	end)
	local start = os.clock()
	while not closed and os.clock() - start < 6 do
		task.wait()
	end
	spinning = false
	tween(pop, 0.15, { Scale = 0 })
	tween(overlay, 0.2, { BackgroundTransparency = 1 })
	task.wait(0.2)
	overlay:Destroy()
end

-- =====================================================================
-- CINEMÁTICA COMPLETA
-- =====================================================================
function Cinematic.Play(result, mainGui)
	if not scene then
		buildScene()
	end
	skipping = false

	local camera = workspace.CurrentCamera
	local rarity = Config.Rarities[result.pet.rarity]
	local color = rarityColor(result.pet.rarity)
	local throwable = Formulas.GetThrowable(result.throwable)

	-- Guardar y cambiar ambiente (noche, niebla morada)
	local savedLighting = {
		ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient, FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor,
	}
	local savedFov = camera.FieldOfView
	Lighting:SetAttribute("Cinematica", true) -- el script Ambiente se pausa y pone cielo nocturno
	Lighting.ClockTime = 0
	Lighting.Brightness = 2
	Lighting.Ambient = rgb(100, 95, 150)
	Lighting.OutdoorAmbient = rgb(110, 100, 160)
	Lighting.FogColor = rgb(25, 18, 50)
	Lighting.FogEnd = 900

	if mainGui then
		mainGui.Enabled = false
	end
	local gui = make("ScreenGui", { Name = "Cinematica", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10 },
		player:WaitForChild("PlayerGui"))
	local skipBtn = make("TextButton", { Text = "⏩ Saltar", Font = TITLE, TextScaled = true, TextColor3 = WHITE,
		TextStrokeTransparency = 0, TextStrokeColor3 = OUTLINE, BackgroundColor3 = rgb(30, 30, 50), BackgroundTransparency = 0.2,
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -20), Size = UDim2.fromOffset(150, 48) }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, skipBtn)
	make("UIStroke", { Color = WHITE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, skipBtn)
	skipBtn.Activated:Connect(function()
		skipping = true
	end)
	-- Fundido de entrada
	local fade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0, ZIndex = 40 }, gui)

	local dummy = makeDummy()
	local shoulder, armRot = nil, nil
	if dummy then
		shoulder, armRot = findShoulder(dummy)
	end
	local shoulderC0 = shoulder and shoulder.C0
	local hand = dummy and findHand(dummy)

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60
	local pit = scene.pitCenter
	local stand = scene.standPos

	-- PLANO 1: por encima del hombro, mirando al agujero
	-- PLANO 1: de lado, se ve al personaje entero y el agujero al fondo
	local focus = stand:Lerp(pit, 0.3)
	camera.CFrame = CFrame.lookAt(stand + Vector3.new(12, 3, 8), focus)
	tween(fade, 0.4, { BackgroundTransparency = 1 })
	tween(camera, 1.6, { CFrame = CFrame.lookAt(stand + Vector3.new(9, 3.5, 5), focus) }, Enum.EasingStyle.Sine)

	-- El objeto en la mano
	local obj = make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 2.1, 1.8), Anchored = true, CanCollide = false,
		Color = throwable.color, Material = Enum.Material.SmoothPlastic,
		Position = hand and hand.Position or stand + Vector3.new(1.5, 1, 0) }, scene.folder)
	local a0 = make("Attachment", { Position = Vector3.new(0, 0.6, 0) }, obj)
	local a1 = make("Attachment", { Position = Vector3.new(0, -0.6, 0) }, obj)
	make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.35, LightEmission = 1,
		Color = ColorSequence.new(WHITE), Transparency = NumberSequence.new(0.2, 1) }, obj)
	-- Modelo 3D del objeto (Huevo, Caja, Cofre...) pegado a la bola invisible que sigue la trayectoria
	local throwTpl = ThrowModels:FindFirstChild(throwable.id)
	if throwTpl then
		obj.Transparency = 1
		local vis = throwTpl:Clone()
		vis:PivotTo(obj.CFrame)
		for _, p in ipairs(vis:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = false
			end
		end
		make("WeldConstraint", { Part0 = obj, Part1 = vis.PrimaryPart }, obj)
		vis.Parent = obj
	end

	local ok = true
	-- Coger impulso (brazo atrás)
	if shoulder then
		-- brazo arriba y hacia atrás (por encima de la cabeza)
		tween(shoulder, 0.5, { C0 = shoulderC0 * armRot(math.rad(-160)) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	local follow = true
	task.spawn(function()
		while follow and hand and obj.Parent do
			obj.Position = hand.Position
			task.wait()
		end
	end)
	ok = wait(0.7)

	-- LANZAR: brazo adelante y el objeto vuela en arco hasta el agujero
	follow = false
	if ok then
		if shoulder then
			tween(shoulder, 0.18, { C0 = shoulderC0 * armRot(math.rad(70)) }, Enum.EasingStyle.Quad)
		end
		local from = obj.Position
		local apex = (from + pit) / 2 + Vector3.new(0, 22, 0)
		local flight = 1.1
		-- PLANO 2: la cámara sube y mira al agujero desde arriba
		tween(camera, flight + 0.3, { CFrame = CFrame.lookAt(pit + Vector3.new(14, 46, 30), pit) }, Enum.EasingStyle.Sine)
		local t0 = os.clock()
		while os.clock() - t0 < flight and not skipping do
			local t = (os.clock() - t0) / flight
			-- curva de Bézier: mano → punto alto → agujero
			local p = from:Lerp(apex, t):Lerp(apex:Lerp(pit, t), t)
			obj.Position = p
			task.wait()
		end
		obj.Position = pit
		-- Cae dentro del vacío: se hunde y desaparece
		tween(obj, 0.45, { Position = pit - Vector3.new(0, 14, 0), Size = Vector3.new(0.2, 0.2, 0.2) }, Enum.EasingStyle.Quad,
			Enum.EasingDirection.In)
		ok = wait(0.5)
	end
	obj:Destroy()

	-- SILENCIO + PARPADEOS: el agujero se ilumina con el color de la rareza
	if ok then
		tween(camera, 3, { CFrame = CFrame.lookAt(pit + Vector3.new(10, 34, 22), pit) }, Enum.EasingStyle.Sine)
		ok = wait(0.5)
	end
	scene.glow.Color = color
	scene.light.Color = color
	local blinks = BLINKS[rarity.tier] or 2
	for i = 1, blinks do
		if not ok then
			break
		end
		-- El primer destello es blanco (suspense); los siguientes ya del color de la rareza
		local c = (i == 1 and blinks > 1) and WHITE or color
		scene.glow.Color = c
		scene.light.Color = c
		tween(scene.glow, 0.12, { Transparency = 0 })
		tween(scene.light, 0.12, { Brightness = 6 + rarity.tier * 2 })
		ok = wait(0.22)
		tween(scene.glow, 0.25, { Transparency = 0.85 })
		tween(scene.light, 0.25, { Brightness = 0.5 })
		ok = ok and wait(0.35)
	end

	-- EXPLOSIÓN DE LUZ final: columna + partículas del color de la rareza
	scene.glow.Color = color
	scene.light.Color = color
	scene.beam.Color = color
	scene.particles.Color = result.pet.rarity == "Secreto" and RAINBOW or ColorSequence.new(color)
	scene.glow.Transparency = 0
	scene.light.Brightness = 10 + rarity.tier * 3
	scene.beam.Transparency = 0.9
	scene.beam.Size = Vector3.new(160, 6, 6)
	tween(scene.beam, 0.4, { Transparency = 0.35, Size = Vector3.new(160, 14 + rarity.tier * 4, 14 + rarity.tier * 4) },
		Enum.EasingStyle.Back)
	scene.particles.Enabled = true
	if ok then
		ok = wait(0.9)
	end

	-- ANUNCIO
	skipBtn.Visible = false
	showReveal(gui, result)

	-- LIMPIEZA: volver a la normalidad
	scene.particles.Enabled = false
	scene.glow.Transparency = 1
	scene.light.Brightness = 0
	scene.beam.Transparency = 1
	if dummy then
		dummy:Destroy()
	end
	for k, v in pairs(savedLighting) do
		Lighting[k] = v
	end
	Lighting:SetAttribute("Cinematica", nil) -- Ambiente vuelve a poner la hora y el tiempo reales
	camera.FieldOfView = savedFov
	camera.CameraType = Enum.CameraType.Custom
	gui:Destroy()
	if mainGui then
		mainGui.Enabled = true
	end
end

return Cinematic
