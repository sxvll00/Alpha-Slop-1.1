-- LocalScript: StarterPlayer/StarterPlayerScripts/FichaMascota
-- Al TOCAR (clic o toque) cualquier criatura del mundo (granjas, tu corral o las que te siguen) sale su ficha:
-- la criatura en mini girando en 3D sobre un pedestal, su nombre, rareza y variante, y sus stats en fichas de colores.
-- Los modelos llevan los datos como atributos (Especie, Variante, Fase, Nivel, Ingreso, Mult, UnoEntre, Dueno).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local M3D = ReplicatedStorage:WaitForChild("Mascotas3D")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local FONT, BODY = Enum.Font.FredokaOne, Enum.Font.GothamBold
local INK = Color3.fromRGB(28, 22, 48)
local WHITE = Color3.new(1, 1, 1)
local FOLDERS = { "CriaturasGranjaLocales", "MascotasLocales", "MisCriaturas" }

local function mk(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do
		i[k] = v
	end
	i.Parent = parent
	return i
end
local function tween(o, t, goal, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end
local function label(props, parent)
	local l = mk("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = FONT, TextColor3 = WHITE }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end
local function commas(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (out:gsub("^%.", ""))
end

local gui = mk("ScreenGui", { Name = "FichaMascota", ResetOnSpawn = false, DisplayOrder = 30, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

local PrioridadUI = require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI"))
PrioridadUI.VigilarFuncion("FichaMascota", function()
	return #gui:GetChildren() > 0 -- la ficha se crea al abrirla y se borra al cerrarla
end)
local current = nil -- { root, model, highlight }

local function close()
	local c = current
	current = nil
	if not c then
		return
	end
	if c.highlight then
		c.highlight:Destroy()
	end
	tween(c.scale, 0.18, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.2, function()
		c.root:Destroy()
	end)
end

-- Ficha de colores con icono, título y valor
local function statTile(parent, order, icon, title, value, color)
	local t = mk("Frame", { BackgroundColor3 = WHITE, LayoutOrder = order, ZIndex = 5 }, parent)
	mk("UICorner", { CornerRadius = UDim.new(0, 14) }, t)
	mk("UIStroke", { Color = INK, Thickness = 2.5 }, t)
	mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, color:Lerp(WHITE, 0.65)) }, t)
	local b = mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = color, ZIndex = 6 }, t)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
	mk("UIStroke", { Color = INK, Thickness = 2 }, b)
	label({ Text = icon, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), ZIndex = 7 }, b)
	label({ Text = title, Font = BODY, TextColor3 = Color3.fromRGB(105, 100, 130), TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -52, 0, 11), Position = UDim2.fromOffset(46, 7), ZIndex = 6 }, t)
	label({ Text = value, TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -52, 0, 20),
		Position = UDim2.fromOffset(46, 19), ZIndex = 6 }, t)
end

local function open(model)
	local name = model:GetAttribute("Especie") or model.Name
	local pet, biome = Formulas.FindPet(name)
	if not pet then
		return
	end
	close()
	local rarity = Config.Rarities[pet.rarity] or Config.Rarities.Comun
	local variant = Formulas.GetVariant(model:GetAttribute("Variante"))
	local special = variant.id ~= "Normal"
	local accent = special and variant.color or rarity.color
	local stage = math.clamp(model:GetAttribute("Fase") or 1, 1, 3)
	local owned = { name = name, variant = variant.id, stage = stage, lvl = model:GetAttribute("Nivel") or 1 }
	local income = model:GetAttribute("Ingreso")
	if not income then
		local ok, v = pcall(Formulas.PetIncome, owned)
		income = ok and v or 0
	end
	local mult = model:GetAttribute("Mult")
	if not mult then
		local ok, v = pcall(Formulas.OwnedPetMult, owned)
		mult = ok and v or pet.mult
	end
	local oneIn = model:GetAttribute("UnoEntre") or Formulas.OneIn(name, variant.id)
	local diff, diffColor = Formulas.Difficulty(oneIn)
	local shown = model:GetAttribute("Nombre") or Formulas.StageName(name, stage)

	-- Brillo del color de su rareza en la criatura del mundo
	local hl = mk("Highlight", { FillColor = accent, OutlineColor = WHITE, FillTransparency = 0.6, DepthMode = Enum.HighlightDepthMode.Occluded },
		model)
	tween(hl, 0.8, { FillTransparency = 1 })

	-- ===== Tarjeta =====
	local root = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.7, 0.52), Size = UDim2.fromOffset(300, 430),
		BackgroundTransparency = 1, ZIndex = 2 }, gui)
	local scale = mk("UIScale", { Scale = 0 }, root)
	local fit = math.clamp(camera.ViewportSize.Y / 800, 0.6, 1.1)
	tween(scale, 0.35, { Scale = fit }, Enum.EasingStyle.Back)
	local card = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(30, 26, 56), ZIndex = 2 }, root)
	mk("UICorner", { CornerRadius = UDim.new(0, 26) }, card)
	mk("UIStroke", { Color = INK, Thickness = 4 }, card)
	mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(52, 44, 92), Color3.fromRGB(22, 18, 40)) }, card)

	-- Escenario de la criatura: fondo del color de su rareza con rayos que giran y un pedestal
	local stageF = mk("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, 210), BackgroundColor3 = WHITE, ZIndex = 3,
		ClipsDescendants = true }, card)
	mk("UICorner", { CornerRadius = UDim.new(0, 20) }, stageF)
	mk("UIStroke", { Color = INK, Thickness = 3 }, stageF)
	mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(accent:Lerp(WHITE, 0.45), accent:Lerp(Color3.new(0, 0, 0), 0.35)) }, stageF)
	-- rayos de luz que giran detrás de la criatura
	local rayHolder = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1, ZIndex = 3 }, stageF)
	for i = 1, 10 do
		local r = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 300),
			Rotation = i * 36, BackgroundColor3 = WHITE, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 3 }, rayHolder)
		mk("UIGradient", { Transparency = NumberSequence.new(0.2, 1) }, r)
	end
	local pedestal = mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.88), Size = UDim2.fromOffset(150, 34),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, ZIndex = 4 }, stageF)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, pedestal)
	-- La criatura en mini, girando y botando
	local okVP, vf, _vm, vcam, center, rad = pcall(function()
		local template = require(M3D.Modelos).Get(name, stage)
		return require(M3D.PetVisuals).Viewport(template, { Size = UDim2.fromScale(1, 1), ZIndex = 5, Ambient = Color3.fromRGB(200, 200, 215) },
			variant.id)
	end)
	if okVP and vf then
		vf.BackgroundTransparency = 1
		vf.Parent = stageF
	end
	-- Cinta de rareza arriba a la izquierda y variante a la derecha
	local function pill(text, color, anchorX, posX)
		local p = mk("Frame", { AnchorPoint = Vector2.new(anchorX, 0), Position = UDim2.new(posX, anchorX == 0 and 10 or -10, 0, 10),
			Size = UDim2.fromOffset(110, 26), BackgroundColor3 = color, ZIndex = 6 }, stageF)
		mk("UICorner", { CornerRadius = UDim.new(1, 0) }, p)
		mk("UIStroke", { Color = INK, Thickness = 2.5 }, p)
		label({ Text = text, Size = UDim2.new(1, -14, 0.7, 0), Position = UDim2.new(0, 7, 0.15, 0), ZIndex = 7 }, p).TextStrokeTransparency = 0.4
		return p
	end
	pill("⭐ " .. string.upper(rarity.label), rarity.color, 0, 0)
	if special then
		pill("✨ " .. string.upper(variant.label), variant.color, 1, 1)
	end
	-- Botón cerrar
	local x = mk("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = Color3.fromRGB(255, 90, 100), Text = "✕", Font = FONT, TextScaled = true, TextColor3 = WHITE, AutoButtonColor = true,
		ZIndex = 9 }, card)
	mk("UICorner", { CornerRadius = UDim.new(1, 0) }, x)
	mk("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, x)
	x.Activated:Connect(close)

	-- Nombre grande con borde + fase en estrellas
	local nameL = label({ Text = shown, Position = UDim2.fromOffset(14, 228), Size = UDim2.new(1, -28, 0, 36), ZIndex = 4 }, card)
	mk("UIStroke", { Color = INK, Thickness = 3 }, nameL)
	mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, accent:Lerp(WHITE, 0.4)) }, nameL)
	local stars = string.rep("★", stage) .. string.rep("☆", 3 - stage)
	local sub = (biome and ((biome.icon or "") .. " " .. (biome.nombre or biome.id)) or "Evento") .. "   ·   Fase " .. stars
	if model:GetAttribute("Dueno") then
		sub ..= "   ·   de " .. model:GetAttribute("Dueno")
	end
	label({ Text = sub, Font = BODY, TextColor3 = Color3.fromRGB(205, 200, 235), Position = UDim2.fromOffset(14, 264), Size = UDim2.new(1, -28, 0, 15),
		ZIndex = 4 }, card)

	-- Stats en una cuadrícula 2x2
	local grid = mk("Frame", { Position = UDim2.fromOffset(12, 288), Size = UDim2.new(1, -24, 0, 130), BackgroundTransparency = 1, ZIndex = 4 }, card)
	mk("UIGridLayout", { CellSize = UDim2.new(0.5, -5, 0, 60), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	statTile(grid, 1, "💰", "MONEDAS", "+" .. Formulas.Abbrev(income) .. "/s", Color3.fromRGB(90, 220, 120))
	statTile(grid, 2, "💪", "POTENCIA", "x" .. string.format("%.2f", mult), Color3.fromRGB(110, 170, 255))
	statTile(grid, 3, "🏅", "NIVEL", tostring(model:GetAttribute("Nivel") or 1), Color3.fromRGB(255, 200, 60))
	statTile(grid, 4, "🎲", diff and string.upper(diff) or "PROBABILIDAD", "1 entre " .. commas(oneIn), diffColor or Color3.fromRGB(255, 120, 200))

	-- Animación: rayos girando, criatura girando y botando
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not root.Parent then
			conn:Disconnect()
			return
		end
		local t = os.clock() - t0
		rayHolder.Rotation = t * 25
		if okVP and vcam and center and rad then
			local a = t * 1.1
			local dir = Vector3.new(math.sin(a), 0.28, -math.cos(a)).Unit
			local bob = math.abs(math.sin(t * 3.2)) * rad * 0.12
			vcam.CFrame = CFrame.lookAt(center + dir * rad * 2.2 - Vector3.new(0, bob, 0), center - Vector3.new(0, bob, 0))
		end
		-- cerrar si la criatura desaparece o te alejas mucho
		if not model.Parent then
			close()
		end
	end)
	current = { root = root, scale = scale, highlight = hl, model = model }
end

-- ===== Detección del toque =====
local function creatureAt(pos)
	local ray = camera:ScreenPointToRay(pos.X, pos.Y)
	local list = {}
	for _, n in ipairs(FOLDERS) do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(list, f)
		end
	end
	if #list == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	if not hit then
		-- Las piezas de las criaturas no siempre se pueden tocar con un rayo: buscamos la que está bajo el dedo en pantalla
		local best, bestD = nil, math.huge
		for _, f in ipairs(list) do
			for _, m in ipairs(f:GetChildren()) do
				if m:IsA("Model") then
					local cf, size = m:GetBoundingBox()
					local sp, on = camera:WorldToScreenPoint(cf.Position)
					if on and (cf.Position - camera.CFrame.Position).Magnitude < 150 then
						local edge = camera:WorldToScreenPoint(cf.Position + camera.CFrame.RightVector * size.Magnitude * 0.45)
						local radius = math.max(30, (Vector2.new(edge.X, edge.Y) - Vector2.new(sp.X, sp.Y)).Magnitude)
						local d = (Vector2.new(sp.X, sp.Y) - pos).Magnitude
						if d < radius and d < bestD then
							best, bestD = m, d
						end
					end
				end
			end
		end
		return best
	end
	local inst = hit.Instance
	while inst and inst.Parent and not table.find(list, inst.Parent) do
		inst = inst.Parent
	end
	return inst and inst:IsA("Model") and inst or nil
end

local downAt, downPos = 0, nil
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		downAt, downPos = os.clock(), Vector2.new(input.Position.X, input.Position.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if not downPos then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local pos = Vector2.new(input.Position.X, input.Position.Y)
	local startPos = downPos
	downPos = nil
	-- solo toques cortos (no al arrastrar la cámara)
	if os.clock() - downAt > 0.35 or (pos - startPos).Magnitude > 12 then
		return
	end
	-- ignorar mientras entrenas en un aparato o en cinemáticas
	if player:GetAttribute("Activity") or game:GetService("Lighting"):GetAttribute("Cinematica") then
		return
	end
	local m = creatureAt(pos)
	if m then
		open(m)
	end
end)