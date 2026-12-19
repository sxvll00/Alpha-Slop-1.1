-- LocalScript: StarterPlayer/StarterPlayerScripts/Celebraciones
-- Animaciones de recompensa: subir de nivel, mascotas por rareza, récord, combo, rebirth, ruleta y eventos.
-- Cada celebración tiene INTRO (se oscurece la pantalla, bandas de cine, golpe de FOV), IMPACTO (destello,
-- onda expansiva 3D, columna de luz, ráfaga de chispas, sacudida) y SALIDA (el cartel se va con un barrido).
-- Cuanto más rara, más grande: tier 0 = aviso pequeño ... tier 5 = Secreto/Jackpot (arcoíris y todo a tope).
-- Ajustes del jugador (los pone HUDExtra): AjSacudida y AjDestellos (atributos del jugador).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Celebrar = Remotes:WaitForChild("Celebrar", math.huge)
local okAnime, AnimeFX = pcall(require, script.Parent:WaitForChild("AnimeFX", 5))
if not okAnime then
	AnimeFX = nil
end

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function tween(obj, time, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 70, 90)), ColorSequenceKeypoint.new(0.2, rgb(255, 180, 40)),
	ColorSequenceKeypoint.new(0.4, rgb(255, 240, 80)), ColorSequenceKeypoint.new(0.6, rgb(60, 220, 120)),
	ColorSequenceKeypoint.new(0.8, rgb(60, 160, 255)), ColorSequenceKeypoint.new(1, rgb(200, 90, 255)),
})

-- Cuánto de todo según el tier (0-5)
local TIERS = {
	[0] = { dur = 1.6, dim = 0, bars = 0, fov = 0, trauma = 0, burst = 0, rays = 0, ring = 0, pillar = false, stars = 0, scale = 0.7 },
	[1] = { dur = 2.2, dim = 0.15, bars = 0, fov = 3, trauma = 0.25, burst = 25, rays = 0, ring = 14, pillar = false, stars = 1, scale = 0.85 },
	[2] = { dur = 2.8, dim = 0.3, bars = 0.06, fov = 5, trauma = 0.4, burst = 45, rays = 8, ring = 20, pillar = true, stars = 2, scale = 1 },
	[3] = { dur = 3.4, dim = 0.45, bars = 0.09, fov = 8, trauma = 0.55, burst = 70, rays = 12, ring = 28, pillar = true, stars = 3, scale = 1.1 },
	[4] = { dur = 4.0, dim = 0.55, bars = 0.11, fov = 11, trauma = 0.7, burst = 100, rays = 16, ring = 36, pillar = true, stars = 4, scale = 1.2 },
	[5] = { dur = 4.8, dim = 0.65, bars = 0.13, fov = 14, trauma = 0.9, burst = 140, rays = 20, ring = 46, pillar = true, stars = 5, scale = 1.3 },
}

local function setting(name)
	return player:GetAttribute(name) ~= false
end

-- =====================================================================
-- SONIDO (sonidos incluidos con Roblox: no hace falta subir nada)
-- =====================================================================
local function sound(id, volume, speed)
	local s = make("Sound", { SoundId = id, Volume = volume or 0.5, PlaybackSpeed = speed or 1 }, workspace)
	s:Play()
	Debris:AddItem(s, 4)
end

-- =====================================================================
-- SACUDIDA DE CÁMARA POR TRAUMA (trauma² -> se nota mucho al principio y se apaga suave)
-- =====================================================================
local trauma = 0
RunService:BindToRenderStep("CelebracionSacudida", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if trauma <= 0 then
		return
	end
	trauma = math.max(0, trauma - dt * 1.1)
	if not setting("AjSacudida") then
		return
	end
	local cam = workspace.CurrentCamera
	local s = trauma * trauma
	local t = os.clock() * 22
	local yaw = math.rad(2.2) * s * math.noise(t, 1)
	local pitch = math.rad(2.2) * s * math.noise(t, 2)
	local roll = math.rad(3) * s * math.noise(t, 3)
	cam.CFrame = cam.CFrame * CFrame.Angles(pitch, yaw, roll)
end)
local function addTrauma(x)
	trauma = math.min(1, trauma + x)
end

-- =====================================================================
-- PANTALLA
-- =====================================================================
local gui = make("ScreenGui", { Name = "Celebraciones", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local dim = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(5, 5, 15), BackgroundTransparency = 1,
	BorderSizePixel = 0, ZIndex = 1 }, gui)
local barTop = make("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 2 }, gui)
local barBottom = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0),
	BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 2 }, gui)
local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1,
	BorderSizePixel = 0, ZIndex = 9 }, gui)

-- Rayos de sol detrás del cartel (barras finas rotadas que giran despacio)
local rays = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.27), Size = UDim2.fromOffset(10, 10),
	BackgroundTransparency = 1, ZIndex = 3 }, gui)
local rayBars = {}
for i = 1, 20 do
	local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(900, 26),
		Rotation = (i - 1) * 9, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3,
		Visible = false }, rays)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 0.55),
		NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(0.58, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, r)
	rayBars[i] = r
end

-- Cartel
local banner = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.27), Size = UDim2.fromOffset(620, 150),
	BackgroundTransparency = 1, Visible = false, ZIndex = 5 }, gui)
local bannerScale = make("UIScale", { Scale = 1 }, banner)
local title = make("TextLabel", { Size = UDim2.new(1, 0, 0.6, 0), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne,
	TextScaled = true, Text = "", TextColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, banner)
local titleStroke = make("UIStroke", { Thickness = 4, Color = rgb(10, 10, 25) }, title)
local titleGrad = make("UIGradient", { Rotation = 90 }, title)
local sub = make("TextLabel", { Position = UDim2.fromScale(0, 0.62), Size = UDim2.new(1, 0, 0.26, 0), BackgroundTransparency = 1,
	Font = Enum.Font.FredokaOne, TextScaled = true, Text = "", TextColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, banner)
make("UIStroke", { Thickness = 3, Color = rgb(10, 10, 25) }, sub)
local starsRow = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.new(0.5, 0, 0, 40),
	BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, Text = "", TextColor3 = rgb(255, 220, 80), ZIndex = 6 }, banner)
make("UIStroke", { Thickness = 2, Color = rgb(60, 40, 0) }, starsRow)

-- Aviso pequeño (tier 0 y celebraciones de otros jugadores)
local toast = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 160), Size = UDim2.fromOffset(420, 40),
	BackgroundColor3 = rgb(22, 24, 46), BackgroundTransparency = 0.15, Font = Enum.Font.FredokaOne, TextScaled = true, Text = "",
	TextColor3 = Color3.new(1, 1, 1), Visible = false, ZIndex = 7 }, gui)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, toast)
local toastStroke = make("UIStroke", { Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, toast)
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, toast)

local function updateScale()
	local cam = workspace.CurrentCamera
	if cam then
		local v = cam.ViewportSize
		bannerScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.25) * (bannerScale:GetAttribute("Tier") or 1)
	end
end

-- =====================================================================
-- EFECTOS 3D en el personaje
-- =====================================================================
local fxFolder = make("Folder", { Name = "Celebraciones_FX" }, workspace)

local function fxPart(props)
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, nil)
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = fxFolder
	return p
end

local function rootOf(plr)
	local c = plr and plr.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function world3D(root, cfg, color, rainbow)
	if not root then
		return
	end
	local base = root.Position - Vector3.new(0, 2.8, 0)
	-- Onda expansiva: un disco que crece y se desvanece (dos, la segunda un poco después)
	if cfg.ring > 0 then
		for k = 0, (cfg.ring >= 28 and 1 or 0) do
			task.delay(k * 0.18, function()
				local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 2, 2), Color = color, Transparency = 0.15,
					CFrame = CFrame.new(base + Vector3.new(0, 0.3 + k * 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
				tween(ring, 0.9, { Size = Vector3.new(0.08, cfg.ring * (1 - k * 0.3), cfg.ring * (1 - k * 0.3)), Transparency = 1 },
					Enum.EasingStyle.Quart)
				Debris:AddItem(ring, 1)
			end)
		end
	end
	-- Columna de luz hacia el cielo
	if cfg.pillar then
		local h = 30 + cfg.ring * 1.5
		local pillar = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 3.4, 3.4), Color = color, Transparency = 0.25,
			CFrame = CFrame.new(base) * CFrame.Angles(0, 0, math.rad(90)) })
		tween(pillar, 0.35, { Size = Vector3.new(h, 4.5, 4.5), CFrame = CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)) },
			Enum.EasingStyle.Back)
		task.delay(0.35, function()
			tween(pillar, cfg.dur * 0.55, { Size = Vector3.new(h, 0.2, 0.2), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		Debris:AddItem(pillar, cfg.dur)
	end
	-- Ráfaga de chispas + confeti + luz que se enciende y se apaga
	if cfg.burst > 0 then
		local holder = fxPart({ Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(root.Position) })
		local att = make("Attachment", {}, holder)
		local sparks = make("ParticleEmitter", { Texture = SPARK, Rate = 0, LightEmission = 1, LightInfluence = 0,
			Color = rainbow and RAINBOW or ColorSequence.new(color, Color3.new(1, 1, 1)), Lifetime = NumberRange.new(0.6, 1.3),
			Speed = NumberRange.new(14, 30), SpreadAngle = Vector2.new(180, 180), Drag = 3, Size = NumberSequence.new(1.1, 0),
			Acceleration = Vector3.new(0, -8, 0) }, att)
		sparks:Emit(cfg.burst)
		local confetti = make("ParticleEmitter", { Rate = 0, Lifetime = NumberRange.new(2, 3.2), Speed = NumberRange.new(18, 30),
			SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, -24, 0), Drag = 1.4, EmissionDirection = Enum.NormalId.Top,
			Color = rainbow and RAINBOW or ColorSequence.new(color, rgb(255, 255, 255)), Size = NumberSequence.new(0.35),
			RotSpeed = NumberRange.new(-300, 300), Rotation = NumberRange.new(0, 360) }, att)
		confetti:Emit(math.floor(cfg.burst * 0.7))
		local light = make("PointLight", { Color = color, Range = 8 + cfg.ring * 0.6, Brightness = 0 }, holder)
		tween(light, 0.12, { Brightness = 6 })
		task.delay(0.15, function()
			tween(light, cfg.dur * 0.6, { Brightness = 0 })
		end)
		Debris:AddItem(holder, 4)
	end
	-- Estrellas que orbitan alrededor del jugador
	for k = 1, cfg.stars * 2 do
		local star = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7, Color = rainbow and Color3.fromHSV(k / 10, 0.8, 1) or color })
		local a0 = k / (cfg.stars * 2) * math.pi * 2
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			local life = cfg.dur * 0.8
			if t > life or not root.Parent then
				conn:Disconnect()
				star:Destroy()
				return
			end
			local r = 3.2 + math.sin(t * 2) * 0.4
			local a = a0 + t * 4
			star.CFrame = CFrame.new(root.Position + Vector3.new(math.cos(a) * r, -1 + t * 2.2, math.sin(a) * r))
			star.Transparency = math.clamp((t / life) ^ 3, 0, 1)
		end)
	end
end

-- =====================================================================
-- UNA CELEBRACIÓN
-- =====================================================================
local function showToast(textValue, color, time)
	toast.Text = textValue
	toastStroke.Color = color
	toast.Visible = true
	toast.Position = UDim2.new(0.5, 0, 0, 132)
	toast.TextTransparency = 0
	toast.BackgroundTransparency = 0.15
	tween(toast, 0.35, { Position = UDim2.new(0.5, 0, 0, 160) }, Enum.EasingStyle.Back)
	task.delay(time or 1.8, function()
		tween(toast, 0.4, { TextTransparency = 1, BackgroundTransparency = 1 })
		task.wait(0.4)
		toast.Visible = false
	end)
end

local function play(info)
	local tier = math.clamp(math.floor(info.tier or 0), 0, 5)
	local cfg = TIERS[tier]
	local color = info.color or rgb(255, 220, 80)
	local rainbow = tier >= 5 or info.rareza == "Secreto"
	if info.rareza == "Secreto" then
		color = rgb(255, 255, 255)
	end

	-- Celebración de otro jugador: solo el efecto 3D en su sitio (y un aviso si es gorda)
	if info.tipo == "Otro" then
		local other = Players:GetPlayerByUserId(info.userId or 0)
		local root = rootOf(other)
		if root and rootOf(player) and (root.Position - rootOf(player).Position).Magnitude < 220 then
			world3D(root, TIERS[math.min(tier, 3)], color, rainbow)
		end
		return
	end

	-- Las de lanzamientos esperan a que acabe la cinemática (máximo 10 s)
	if info.esperaCinematica then
		local t0 = os.clock()
		task.wait(0.2)
		while Lighting:GetAttribute("Cinematica") and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
	end

	if tier == 0 then
		showToast((info.titulo or "") .. "  " .. (info.sub or ""), color, 1.6)
		return
	end

	local cam = workspace.CurrentCamera
	local baseFov = cam.FieldOfView
	local flashes = setting("AjDestellos")

	-- ===== INTRO: oscurecer, bandas de cine y el FOV se cierra un poco (anticipación) =====
	sound("rbxasset://sounds/swoosh.wav", 0.4 + tier * 0.06, 1.1 - tier * 0.04)
	if cfg.dim > 0 then
		tween(dim, 0.3, { BackgroundTransparency = 1 - cfg.dim })
	end
	if cfg.bars > 0 then
		tween(barTop, 0.35, { Size = UDim2.new(1, 0, cfg.bars, 0) }, Enum.EasingStyle.Quart)
		tween(barBottom, 0.35, { Size = UDim2.new(1, 0, cfg.bars, 0) }, Enum.EasingStyle.Quart)
	end
	if cfg.fov > 0 then
		tween(cam, 0.3, { FieldOfView = baseFov - cfg.fov * 0.5 }, Enum.EasingStyle.Sine)
	end
	task.wait(tier >= 3 and 0.45 or 0.25)

	-- ===== IMPACTO =====
	sound("rbxasset://sounds/electronicpingshort.wav", 0.6, 1.25 - tier * 0.08)
	if flashes then
		flash.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6)
		flash.BackgroundTransparency = 1 - math.min(0.25 + tier * 0.1, 0.7)
		tween(flash, 0.35, { BackgroundTransparency = 1 })
	end
	if cfg.fov > 0 then
		tween(cam, 0.18, { FieldOfView = baseFov + cfg.fov }, Enum.EasingStyle.Quad)
		task.delay(0.2, function()
			tween(cam, 0.9, { FieldOfView = baseFov }, Enum.EasingStyle.Elastic)
		end)
	end
	addTrauma(cfg.trauma)
	world3D(rootOf(player), cfg, color, rainbow)
	-- Toques anime: corte en diagonal al entrar, líneas de concentración mientras dura y, en las gordas, impact frame
	local animeLines
	if AnimeFX and tier >= 2 then
		local g = dim.Parent
		pcall(AnimeFX.Slash, g, color, 3)
		local okL, l = pcall(AnimeFX.SpeedLines, g, { color = color:Lerp(Color3.new(1, 1, 1), 0.5), intensity = 0.25 + tier * 0.15, inner = 0.45, z = 2 })
		if okL then
			animeLines = l
		end
		if tier >= 3 and flashes then
			pcall(AnimeFX.ImpactFrame, g, color, tier >= 4 and 6 or 4, 4)
		end
	end

	-- Cartel: entra pequeño, rebota (squash & stretch) y brilla con un barrido de luz
	title.Text = info.titulo or ""
	sub.Text = info.sub or ""
	starsRow.Text = string.rep("⭐", cfg.stars)
	titleGrad.Color = rainbow and RAINBOW or ColorSequence.new(Color3.new(1, 1, 1), color)
	titleGrad.Offset = Vector2.zero
	titleStroke.Color = rainbow and rgb(30, 0, 40) or color:Lerp(Color3.new(0, 0, 0), 0.7)
	sub.TextColor3 = rainbow and rgb(255, 240, 160) or color:Lerp(Color3.new(1, 1, 1), 0.55)
	bannerScale:SetAttribute("Tier", cfg.scale)
	updateScale()
	local finalScale = bannerScale.Scale
	bannerScale.Scale = finalScale * 0.2
	banner.Rotation = -6
	banner.Visible = true
	title.TextTransparency, sub.TextTransparency, starsRow.TextTransparency = 0, 1, 1
	tween(bannerScale, 0.45, { Scale = finalScale }, Enum.EasingStyle.Back)
	tween(banner, 0.5, { Rotation = 0 }, Enum.EasingStyle.Elastic)
	task.delay(0.25, function()
		tween(sub, 0.3, { TextTransparency = 0 })
		tween(starsRow, 0.3, { TextTransparency = 0 })
	end)

	-- Rayos girando detrás del cartel
	local n = cfg.rays
	for i, r in ipairs(rayBars) do
		r.Visible = i <= n
		r.BackgroundColor3 = rainbow and Color3.fromHSV(i / n, 0.6, 1) or color:Lerp(Color3.new(1, 1, 1), 0.3)
		r.Rotation = (i - 1) * (180 / math.max(n, 1))
		r.BackgroundTransparency = 1
		if i <= n then
			tween(r, 0.4, { BackgroundTransparency = 0.25 })
		end
	end

	-- Animación continua mientras dura: brillo que barre el título, rayos que giran, latido del cartel
	local t0 = os.clock()
	local hold = cfg.dur
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		titleGrad.Offset = Vector2.new(0, math.sin(t * 3) * 0.25)
		if rainbow then
			titleGrad.Rotation = (t * 120) % 360
		end
		rays.Rotation = t * 18
		local beat = 1 + 0.03 * math.max(0, math.sin(t * 6)) ^ 4
		if t > 0.45 then
			bannerScale.Scale = finalScale * beat
		end
	end)
	-- Las gordas tienen un segundo golpe (doble impacto)
	if tier >= 4 then
		task.delay(0.9, function()
			addTrauma(0.35)
			world3D(rootOf(player), TIERS[tier - 2], color, rainbow)
			sound("rbxasset://sounds/electronicpingshort.wav", 0.5, 1.5)
		end)
	end
	task.wait(hold)

	-- ===== SALIDA: el cartel sube y se desvanece, todo vuelve a la normalidad =====
	conn:Disconnect()
	if animeLines then
		pcall(animeLines.Fade, 0, 0.35)
		task.delay(0.4, function()
			pcall(animeLines.Destroy)
		end)
	end
	tween(banner, 0.35, { Position = UDim2.fromScale(0.5, 0.2) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween(bannerScale, 0.35, { Scale = finalScale * 0.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(title, 0.35, { TextTransparency = 1 })
	tween(sub, 0.3, { TextTransparency = 1 })
	tween(starsRow, 0.3, { TextTransparency = 1 })
	for _, r in ipairs(rayBars) do
		if r.Visible then
			tween(r, 0.3, { BackgroundTransparency = 1 })
		end
	end
	tween(dim, 0.45, { BackgroundTransparency = 1 })
	tween(barTop, 0.45, { Size = UDim2.new(1, 0, 0, 0) })
	tween(barBottom, 0.45, { Size = UDim2.new(1, 0, 0, 0) })
	task.wait(0.4)
	banner.Visible = false
	banner.Position = UDim2.fromScale(0.5, 0.27)
	for _, r in ipairs(rayBars) do
		r.Visible = false
	end
	if cam.FieldOfView ~= baseFov then
		cam.FieldOfView = baseFov
	end
end

-- =====================================================================
-- COLA: una detrás de otra (las de otros jugadores y los avisos pequeños no esperan)
-- =====================================================================
local PrioridadUI = require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI"))
local queue = {}
local busy = false
local function pump()
	if busy then
		return
	end
	busy = true
	PrioridadUI.Bloquear("Celebracion", true) -- una celebración tuya va antes que un anuncio
	task.spawn(function()
		while #queue > 0 do
			local info = table.remove(queue, 1)
			local ok, err = pcall(play, info)
			if not ok then
				warn("[Celebraciones]", err)
			end
		end
		busy = false
		PrioridadUI.Bloquear("Celebracion", false)
	end)
end

Celebrar.OnClientEvent:Connect(function(info)
	if typeof(info) ~= "table" then
		return
	end
	if info.tipo == "Otro" or (info.tier or 0) == 0 then
		task.spawn(play, info)
		return
	end
	-- Combos seguidos: si ya hay uno en cola, el nuevo lo sustituye (no se acumulan)
	if info.tipo == "Combo" then
		for i = #queue, 1, -1 do
			if queue[i].tipo == "Combo" then
				table.remove(queue, i)
			end
		end
	end
	table.insert(queue, info)
	-- Más de 4 en cola: las pequeñas pasan a ser avisos para no hacer esperar al jugador
	while #queue > 4 do
		local smallest, idx = 99, nil
		for i, q in ipairs(queue) do
			if (q.tier or 0) < smallest then
				smallest, idx = q.tier or 0, i
			end
		end
		local q = table.remove(queue, idx)
		task.spawn(showToast, (q.titulo or "") .. "  " .. (q.sub or ""), q.color or rgb(255, 220, 80), 1.6)
	end
	pump()
end)

workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	if not banner.Visible then
		updateScale()
	end
end)
