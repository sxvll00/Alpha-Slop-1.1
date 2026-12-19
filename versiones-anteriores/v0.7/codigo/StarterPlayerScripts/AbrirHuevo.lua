-- ModuleScript: StarterPlayer/StarterPlayerScripts/AbrirHuevo  (hijo al lado de ClientUI)
-- Animación de abrir un huevo de la tienda: el huevo cae, se tambalea 3 veces, destello
-- y sale la mascota en 3D, animada y girando, con su nombre, mezcla, multiplicador y probabilidad.
-- AbrirHuevo.Play(result) espera hasta que el jugador cierra la tarjeta (toque o 7 s).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local M3D = ReplicatedStorage:WaitForChild("Mascotas3D")
local PetVisuals = require(M3D:WaitForChild("PetVisuals"))
local PetAnimator = require(M3D:WaitForChild("PetAnimator"))
local PetModels = ReplicatedStorage:WaitForChild("ModelosMascotas")
local EggModels = ReplicatedStorage:WaitForChild("ModelosLanzables")

local AbrirHuevo = {}
local FONT = Enum.Font.FredokaOne
local WHITE = Color3.new(1, 1, 1)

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

function AbrirHuevo.ChanceText(p)
	local v = p * 100
	if v >= 10 then
		return string.format("%d%%", math.floor(v + 0.5))
	end
	return (string.gsub(string.format("%.1f%%", v), "%.", ","))
end

function AbrirHuevo.Play(result)
	local egg = Config.Eggs[result.egg]
	local rarity = Config.Rarities[result.pet.rarity]
	local color = rarity and rarity.color or WHITE

	local gui = make("ScreenGui", { Name = "AbrirHuevoGui", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 60 },
		Players.LocalPlayer:WaitForChild("PlayerGui"))
	local bg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 10, 20), BackgroundTransparency = 1 }, gui)
	tween(bg, 0.3, { BackgroundTransparency = 0.3 })

	-- Rayos de luz que giran detrás (8 barras)
	local rays = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1 }, gui)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, rays)
	for i = 0, 7 do
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.06, 1),
			Rotation = i * 22.5, BackgroundColor3 = color, BackgroundTransparency = 1, BorderSizePixel = 0 }, rays)
	end

	-- Visor 3D
	local vf = make("ViewportFrame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 170, 185),
		LightDirection = Vector3.new(-0.4, -1, -0.6) }, gui)
	make("UIAspectRatioConstraint", { AspectRatio = 1 }, vf)
	local world = make("WorldModel", {}, vf)
	local cam = make("Camera", { FieldOfView = 30 }, vf)
	vf.CurrentCamera = cam
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.6, -9), Vector3.new(0, 0, 0))

	-- 1. El huevo cae y rebota
	local eggModel = EggModels:FindFirstChild(egg and egg.label or "")
	eggModel = eggModel and eggModel:Clone()
	if eggModel then
		eggModel.Parent = world
		local t0 = os.clock()
		while os.clock() - t0 < 0.45 do
			local p = (os.clock() - t0) / 0.45
			local y = 4 * (1 - p) ^ 2 - math.sin(p * math.pi) * 0.3
			eggModel:PivotTo(CFrame.new(0, y, 0))
			RunService.RenderStepped:Wait()
		end
		eggModel:PivotTo(CFrame.new())
		-- 2. Tres tambaleos, cada vez más fuertes
		for i, ang in ipairs({ 10, 18, 30 }) do
			task.wait(0.22)
			local t1 = os.clock()
			local dur = 0.32 + i * 0.04
			while os.clock() - t1 < dur do
				local p = (os.clock() - t1) / dur
				eggModel:PivotTo(CFrame.Angles(0, 0, math.rad(math.sin(p * math.pi * 4) * ang * (1 - p * 0.5))))
				RunService.RenderStepped:Wait()
			end
			eggModel:PivotTo(CFrame.new())
		end
	end

	-- 3. Destello
	local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0, ZIndex = 20 }, gui)
	tween(flash, 0.6, { BackgroundTransparency = 1 })
	if eggModel then
		eggModel:Destroy()
	end
	for _, r in ipairs(rays:GetChildren()) do
		if r:IsA("Frame") then
			tween(r, 0.4, { BackgroundTransparency = 0.55 })
		end
	end

	-- 4. Sale la mascota
	local rig, center, radius
	local tpl = PetModels:FindFirstChild(result.pet.name)
	if tpl then
		local pet = tpl:Clone()
		for _, d in ipairs(pet:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then
				d:Destroy()
			end
		end
		pet:PivotTo(CFrame.new())
		pet.Parent = world
		local cf, size = pet:GetBoundingBox()
		center, radius = cf.Position, math.max(size.X, size.Y, size.Z)
		rig = PetAnimator.Setup(pet)
		PetAnimator.Celebrate(rig)
	end

	-- Textos
	local info = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(0.6, 0.26),
		BackgroundTransparency = 1 }, gui)
	make("UISizeConstraint", { MaxSize = Vector2.new(620, 260) }, info)
	label({ Text = "🧬 ¡" .. Formulas.Upper(rarity and rarity.label or "Nueva") .. "!", TextColor3 = color, Size = UDim2.fromScale(1, 0.2) }, info)
	label({ Text = result.pet.name, Size = UDim2.fromScale(1, 0.3), Position = UDim2.fromScale(0, 0.2) }, info)
	local line = (result.fusion and (result.fusion .. "  ·  ") or "") .. "x" .. tostring(result.pet.mult)
		.. "  ·  Probabilidad " .. AbrirHuevo.ChanceText(result.chance or 0)
	label({ Text = line, Font = Enum.Font.GothamBold, Size = UDim2.fromScale(1, 0.16), Position = UDim2.fromScale(0, 0.52) }, info)
	if result.sold then
		label({ Text = "🎒 Inventario lleno: se vendió por " .. Formulas.Abbrev(result.sold.coins) .. " 🪙", TextColor3 = Color3.fromRGB(255, 154, 90),
			Font = Enum.Font.GothamBold, Size = UDim2.fromScale(1, 0.13), Position = UDim2.fromScale(0, 0.7) }, info)
	elseif result.replaced then
		label({ Text = "🎒 Sustituye a " .. result.replaced.name .. " (+" .. Formulas.Abbrev(result.replaced.coins) .. " 🪙)",
			TextColor3 = Color3.fromRGB(255, 154, 90), Font = Enum.Font.GothamBold, Size = UDim2.fromScale(1, 0.13), Position = UDim2.fromScale(0, 0.7) }, info)
	end
	local hint = label({ Text = "Toca para continuar", Font = Enum.Font.GothamBold, TextTransparency = 1, TextStrokeTransparency = 1,
		Size = UDim2.fromScale(1, 0.1), Position = UDim2.fromScale(0, 0.88) }, info)
	task.delay(1.2, function()
		if hint.Parent then
			tween(hint, 0.4, { TextTransparency = 0.25, TextStrokeTransparency = 0.6 })
		end
	end)

	-- 5. Bucle: la mascota se anima y la cámara gira despacio; cierra con un toque (tras 1 s) o a los 7 s
	local closed = false
	local opened = os.clock()
	local btn = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 30 }, gui)
	btn.Activated:Connect(function()
		if os.clock() - opened > 1 then
			closed = true
		end
	end)
	while not closed and os.clock() - opened < 7 do
		local dt = RunService.RenderStepped:Wait()
		rays.Rotation += dt * 25
		if rig then
			local a = (os.clock() - opened) * 0.6
			cam.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(a), 0.3, -math.cos(a)).Unit * radius * 2.3, center)
			PetAnimator.Step(rig, dt, 0)
		end
	end
	tween(bg, 0.25, { BackgroundTransparency = 1 })
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("TextLabel") then
			tween(d, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("ViewportFrame") then
			tween(d, 0.25, { ImageTransparency = 1 })
		end
	end
	task.wait(0.27)
	gui:Destroy()
end

return AbrirHuevo
