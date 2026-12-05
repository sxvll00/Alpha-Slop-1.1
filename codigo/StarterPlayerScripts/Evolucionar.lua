-- ModuleScript: StarterPlayer/StarterPlayerScripts/Evolucionar  (hijo al lado de ClientUI)
-- Animación de evolución, al estilo de los juegos de criaturas:
--   1. Sale la mascota actual girando sobre rayos de luz.
--   2. Se vuelve una silueta blanca y alterna con la silueta de la nueva fase, cada vez más rápido.
--   3. Destello, temblor y confeti: aparece la nueva fase a color, celebrando, con su nombre y multiplicador.
-- Evolucionar.Play(result) espera hasta que el jugador cierra (toque tras 1,5 s o 8 s).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local M3D = ReplicatedStorage:WaitForChild("Mascotas3D")
local PetAnimator = require(M3D:WaitForChild("PetAnimator"))
local Modelos = require(M3D:WaitForChild("Modelos"))

local Evolucionar = {}
local FONT = Enum.Font.FredokaOne
local WHITE = Color3.new(1, 1, 1)
local CONFETTI = {
	Color3.fromRGB(255, 90, 122), Color3.fromRGB(255, 196, 60), Color3.fromRGB(94, 224, 122),
	Color3.fromRGB(75, 184, 255), Color3.fromRGB(157, 107, 255), Color3.fromRGB(255, 255, 255),
}

local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function label(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = FONT, TextColor3 = WHITE, TextScaled = true,
		TextStrokeTransparency = 0.2, TextStrokeColor3 = Color3.fromRGB(20, 20, 30) }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end

local function tween(inst, t, props, style, dir)
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function sound(id, volume, speed)
	local s = make("Sound", { SoundId = id, Volume = volume or 0.5, PlaybackSpeed = speed or 1 }, SoundService)
	SoundService:PlayLocalSound(s)
	task.delay(4, function() s:Destroy() end)
end

-- Visor 3D con una mascota centrada. Devuelve vf, model, rig, center, radius
-- silhouette = true: todas las piezas planas y claras (para el parpadeo de evolución)
local function petViewport(gui, name, stage, silhouette)
	local vf = make("ViewportFrame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(0.55, 0.55), BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 170, 185),
		LightDirection = Vector3.new(-0.4, -1, -0.6), ZIndex = 5 }, gui)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, vf)
	local world = make("WorldModel", {}, vf)
	local cam = make("Camera", { FieldOfView = 30 }, vf)
	vf.CurrentCamera = cam
	local tpl = Modelos.Get(name, stage)
	if not tpl then
		return vf
	end
	local pet = tpl:Clone()
	for _, d in ipairs(pet:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
	if silhouette then
		for _, d in ipairs(pet:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Color = WHITE
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0
			end
		end
		vf.Ambient = WHITE
		vf.LightColor = Color3.new(0, 0, 0)
	end
	pet:PivotTo(CFrame.new())
	pet.Parent = world
	local cf, size = pet:GetBoundingBox()
	local rig = PetAnimator.Setup(pet)
	return vf, pet, rig, cf.Position, math.max(size.X, size.Y, size.Z), cam
end

-- Confeti 2D que cae desde el centro
local function confetti(gui, n)
	for _ = 1, n do
		local c = CONFETTI[math.random(#CONFETTI)]
		local sz = math.random(8, 16)
		local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
			Size = UDim2.fromOffset(sz, sz * 0.6), BackgroundColor3 = c, BorderSizePixel = 0, Rotation = math.random(0, 360), ZIndex = 25 }, gui)
		local ang = math.random() * math.pi * 2
		local dist = 0.25 + math.random() * 0.35
		local tx, ty = 0.5 + math.cos(ang) * dist, 0.42 + math.sin(ang) * dist * 0.8
		local t = 0.7 + math.random() * 0.5
		tween(f, t, { Position = UDim2.fromScale(tx, ty), Rotation = f.Rotation + math.random(-360, 360) }, Enum.EasingStyle.Quart)
		task.delay(t, function()
			if f.Parent then
				tween(f, 1.6, { Position = UDim2.fromScale(tx + (math.random() - 0.5) * 0.08, ty + 0.5), BackgroundTransparency = 1,
					Rotation = f.Rotation + math.random(-200, 200) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
		task.delay(t + 1.7, function() f:Destroy() end)
	end
end

function Evolucionar.Play(result)
	local name, stage = result.name, result.stage
	local pet = Formulas.FindPet(name)
	local rarity = pet and Config.Rarities[pet.rarity]
	local color = (rarity and rarity.color) or WHITE
	local glow = stage >= 3 and Color3.fromRGB(255, 214, 90) or Color3.fromRGB(120, 220, 255)

	local gui = make("ScreenGui", { Name = "EvolucionGui", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 65 },
		Players.LocalPlayer:WaitForChild("PlayerGui"))
	local bg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 8, 18), BackgroundTransparency = 1 }, gui)
	tween(bg, 0.35, { BackgroundTransparency = 0.15 })

	-- Rayos (16 barras) del color de la fase
	local rays = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(1.1, 1.1), BackgroundTransparency = 1 }, gui)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, rays)
	for i = 0, 15 do
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.035, 1),
			Rotation = i * 11.25, BackgroundColor3 = glow, BackgroundTransparency = 1, BorderSizePixel = 0 }, rays)
	end
	local top = label({ Text = "¿Qué está pasando?", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.07),
		Size = UDim2.fromScale(0.7, 0.07), TextTransparency = 1, ZIndex = 10 }, gui)
	tween(top, 0.4, { TextTransparency = 0 })

	local vfOld, _, rigOld, cOld, rOld, camOld = petViewport(gui, name, stage - 1)
	local vfNew, _, rigNew, cNew, rNew, camNew = petViewport(gui, name, stage)
	local sOld, _, _, scOld, _, scamOld = petViewport(gui, name, stage - 1, true)
	local sNew, _, _, scNew, _, scamNew = petViewport(gui, name, stage, true)
	vfNew.Visible, sOld.Visible, sNew.Visible = false, false, false
	local R = math.max(rOld or 1, rNew or 1)
	local function aim(cam, center, ang)
		if cam and center then
			cam.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(ang), 0.28, -math.cos(ang)).Unit * R * 2.3, center)
		end
	end

	-- 1. La mascota actual gira un momento
	local t0 = os.clock()
	while os.clock() - t0 < 1.1 do
		local dt = RunService.RenderStepped:Wait()
		aim(camOld, cOld, (os.clock() - t0) * 1.2)
		if rigOld then PetAnimator.Step(rigOld, dt, 0) end
	end
	top.Text = (result.from or name) .. " está evolucionando..."

	-- 2. Siluetas que alternan, cada vez más rápido (blanco brillante)
	vfOld.Visible = false
	sOld.Visible = true
	sOld.ImageColor3, sNew.ImageColor3 = Color3.new(0, 0, 0), Color3.new(0, 0, 0)
	local halo = make("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1, Image = "rbxasset://textures/particles/sparkles_main.dds", ImageColor3 = glow, ImageTransparency = 1, ZIndex = 4 }, gui)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, halo)
	tween(halo, 0.5, { ImageTransparency = 0.2 })
	for _, r in ipairs(rays:GetChildren()) do
		if r:IsA("Frame") then tween(r, 0.8, { BackgroundTransparency = 0.6 }) end
	end
	local dur, t1, showNew, nextSwap, gap = 2.8, os.clock(), false, os.clock() + 0.45, 0.45
	local spin = 0
	while os.clock() - t1 < dur do
		local dt = RunService.RenderStepped:Wait()
		local p = (os.clock() - t1) / dur
		spin += dt * (1 + p * 6)
		rays.Rotation += dt * (20 + p * 160)
		halo.Rotation -= dt * 90
		halo.Size = UDim2.fromScale(0.5 + p * 0.35, 0.5 + p * 0.35)
		if os.clock() >= nextSwap then
			showNew = not showNew
			sOld.Visible, sNew.Visible = not showNew, showNew
			gap = math.max(0.05, gap * 0.8)
			nextSwap = os.clock() + gap
			sound("rbxasset://sounds/electronicpingshort.wav", 0.18, 0.8 + p * 1.2)
		end
		-- silueta: negra que se va iluminando hasta blanco brillante
		local tint = Color3.new(0, 0, 0):Lerp(glow:Lerp(WHITE, 0.7), math.clamp(p * 1.5, 0, 1))
		sOld.ImageColor3, sNew.ImageColor3 = tint, tint
		aim(scamOld, scOld, spin)
		aim(scamNew, scNew, spin)
	end

	-- 3. ¡Destello! Aparece la nueva fase
	local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0, ZIndex = 40 }, gui)
	tween(flash, 0.9, { BackgroundTransparency = 1 })
	sound("rbxasset://sounds/electronicpingshort.wav", 0.6, 0.55)
	vfOld:Destroy()
	sOld:Destroy()
	sNew:Destroy()
	vfNew.Visible = true
	halo.ImageTransparency = 0.4
	confetti(gui, 70)
	-- Temblor de pantalla corto
	task.spawn(function()
		local s0 = os.clock()
		while os.clock() - s0 < 0.45 and vfNew.Parent do
			local k = 1 - (os.clock() - s0) / 0.45
			vfNew.Position = UDim2.new(0.5, math.random(-10, 10) * k, 0.44, math.random(-10, 10) * k)
			RunService.RenderStepped:Wait()
		end
		if vfNew.Parent then vfNew.Position = UDim2.fromScale(0.5, 0.44) end
	end)
	-- "Pop" de tamaño
	local pop = make("UIScale", { Scale = 0.6 }, vfNew)
	tween(pop, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	if rigNew then PetAnimator.Celebrate(rigNew) end

	top.Text = "¡" .. (result.from or name) .. " evolucionó!"
	top.TextColor3 = glow
	local info = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromScale(0.6, 0.24),
		BackgroundTransparency = 1, ZIndex = 10 }, gui)
	make("UISizeConstraint", { MaxSize = Vector2.new(640, 240) }, info)
	local stars = string.rep("★", stage) .. string.rep("☆", Config.Evolution.MaxStage - stage)
	label({ Text = stars .. "  FASE " .. stage, TextColor3 = glow, Size = UDim2.fromScale(1, 0.2), ZIndex = 10 }, info)
	local nameL = label({ Text = result.to or name, Size = UDim2.fromScale(1, 0.34), Position = UDim2.fromScale(0, 0.2), ZIndex = 10 }, info)
	local nameScale = make("UIScale", { Scale = 0.3 }, nameL)
	tween(nameScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	local mult = result.mult and string.format("x%.2f", result.mult) or ""
	label({ Text = "Multiplicador " .. mult .. "  ·  " .. (rarity and rarity.label or ""), Font = Enum.Font.GothamBold,
		TextColor3 = color:Lerp(WHITE, 0.4), Size = UDim2.fromScale(1, 0.15), Position = UDim2.fromScale(0, 0.58), ZIndex = 10 }, info)
	local hint = label({ Text = "Toca para continuar", Font = Enum.Font.GothamBold, TextTransparency = 1, TextStrokeTransparency = 1,
		Size = UDim2.fromScale(1, 0.12), Position = UDim2.fromScale(0, 0.84), ZIndex = 10 }, info)
	task.delay(1.5, function()
		if hint.Parent then tween(hint, 0.4, { TextTransparency = 0.25, TextStrokeTransparency = 0.6 }) end
	end)
	task.delay(0.6, function()
		if gui.Parent then confetti(gui, 40) end
	end)

	-- 4. Bucle final: gira y celebra; se cierra con un toque (tras 1,5 s) o a los 8 s
	local closed, opened = false, os.clock()
	local btn = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 50 }, gui)
	btn.Activated:Connect(function()
		if os.clock() - opened > 1.5 then closed = true end
	end)
	local celebrateAt = os.clock() + 2.2
	while not closed and os.clock() - opened < 8 do
		local dt = RunService.RenderStepped:Wait()
		rays.Rotation += dt * 22
		halo.Rotation -= dt * 30
		spin += dt * 0.7
		aim(camNew, cNew, spin)
		if rigNew then
			PetAnimator.Step(rigNew, dt, 0)
			if os.clock() > celebrateAt then
				PetAnimator.Celebrate(rigNew)
				celebrateAt = os.clock() + 2.6
			end
		end
	end
	tween(bg, 0.25, { BackgroundTransparency = 1 })
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("TextLabel") then
			tween(d, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("ViewportFrame") or d:IsA("ImageLabel") then
			tween(d, 0.25, { ImageTransparency = 1 })
		elseif d:IsA("Frame") and d ~= bg then
			tween(d, 0.25, { BackgroundTransparency = 1 })
		end
	end
	task.wait(0.27)
	gui:Destroy()
end

return Evolucionar
