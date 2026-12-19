-- LocalScript: StarterPlayer/StarterPlayerScripts/EventosCliente
-- Todo lo que se VE de los eventos temáticos (Config.EventosTema):
--   1. ANUNCIO animado propio de cada evento (meteoritos que cruzan la pantalla, sol con monedas, llamas, confeti).
--   2. AMBIENTE mientras dura: color del cielo, partículas alrededor de la cámara, fuego en el gimnasio, fuegos artificiales.
--   3. Efectos que manda el servidor (EventoFX): meteoritos que caen e impactan, rayos de sol, columnas de fuego, premios.
--   4. Decora los objetos recogibles (etiqueta EventoRecogible): huevos exclusivos 3D con haz de luz, fragmentos y monedas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local HuevosModelo = require(ReplicatedStorage:WaitForChild("HuevosModelo"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local EventoTema = Remotes:WaitForChild("EventoTema", 30)
local EventoFX = Remotes:WaitForChild("EventoFX", 30)
local PrioridadUI = require(ReplicatedStorage:WaitForChild("PrioridadUI"))

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(14, 10, 28)
local FONT = Enum.Font.FredokaOne
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function now()
	return workspace:GetServerTimeNow()
end
local function sound(id, vol, speed, parent)
	local s = make("Sound", { SoundId = id, Volume = vol or 0.5, PlaybackSpeed = speed or 1, RollOffMaxDistance = 220 }, parent or SoundService)
	if parent then
		s:Play()
	else
		SoundService:PlayLocalSound(s)
	end
	Debris:AddItem(s, 5)
end
local function eventDef(id)
	for _, e in ipairs(Config.Progresion.Eventos) do
		if e.id == id then
			return e
		end
	end
	return nil
end
local function setting(name)
	return player:GetAttribute(name) ~= false
end

local fx = make("Folder", { Name = "EventoFX_Local" }, workspace)
local function fxPart(props)
	local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = fx
	return p
end

-- =====================================================================
-- SACUDIDA DE CÁMARA (trauma)
-- =====================================================================
local trauma = 0
RunService:BindToRenderStep("EventoSacudida", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if trauma <= 0 then
		return
	end
	trauma = math.max(0, trauma - dt * 1.4)
	if not setting("AjSacudida") then
		return
	end
	local s = trauma * trauma
	local t = os.clock() * 24
	camera.CFrame *= CFrame.Angles(math.rad(2) * s * math.noise(t, 4), math.rad(2) * s * math.noise(t, 5), math.rad(2.5) * s * math.noise(t, 6))
end)
local function addTrauma(x)
	trauma = math.min(1, trauma + x)
end
local function shakeNear(pos, power, radius)
	local d = (camera.CFrame.Position - pos).Magnitude
	if d < radius then
		addTrauma(power * (1 - d / radius))
	end
end

-- =====================================================================
-- 1. ANUNCIO ANIMADO
-- =====================================================================
local gui = make("ScreenGui", { Name = "EventosTema", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 56,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

local function uiLabel(props, parent, strokeTh)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = WHITE }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	make("UIStroke", { Thickness = strokeTh or 3, Color = INK }, l)
	return l
end

-- ALPHA 1.3: el cartel ocupa menos y sale arriba, sin tapar al personaje ni los botones de abajo
local ESCALA, ALTURA = 0.72, 0.3
local function vpScale()
	local v = camera.ViewportSize
	return math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.3)
end

-- Intro de cada tema (dura ~0.9 s) y efecto continuo mientras se ve el cartel
local INTRO = {}

-- ☄️ Meteoritos que cruzan la pantalla y el último choca contra el título
INTRO.Meteoritos = function(root, tema)
	-- cielo estrellado
	for _ = 1, 45 do
		local s = math.random(2, 5)
		local st = make("Frame", { Size = UDim2.fromOffset(s, s), Position = UDim2.fromScale(math.random(), math.random() * 0.75), BackgroundColor3 = WHITE,
			BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2 }, root)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, st)
		tween(st, 0.4 + math.random() * 0.6, { BackgroundTransparency = 0.1 + math.random() * 0.5 })
		task.spawn(function()
			while st.Parent do
				tween(st, 0.5, { BackgroundTransparency = 0.2 + math.random() * 0.7 })
				task.wait(0.5 + math.random() * 0.5)
			end
		end)
	end
	local function streak(delay, y, big)
		task.delay(delay, function()
			if not root.Parent then
				return
			end
			local len = big and 0.45 or (0.18 + math.random() * 0.14)
			local f = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.new(len, 0, 0, big and 22 or 8), Position = UDim2.fromScale(1.35, y - 0.35),
				Rotation = -32, BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 4 }, root)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
			make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, tema.color), ColorSequenceKeypoint.new(0.75, tema.color2),
				ColorSequenceKeypoint.new(1, WHITE) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.7, 0.2),
				NumberSequenceKeypoint.new(1, 0) }) }, f)
			local head = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(big and 34 or 14, big and 34 or 14),
				Position = UDim2.fromScale(1, 0.5), BackgroundColor3 = rgb(255, 245, 220), BorderSizePixel = 0, ZIndex = 5 }, f)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, head)
			local dur = big and 0.55 or (0.5 + math.random() * 0.3)
			local target = big and UDim2.fromScale(0.62, ALTURA) or UDim2.fromScale(-0.2, y + 0.55)
			tween(f, dur, { Position = target }, big and Enum.EasingStyle.Quad or Enum.EasingStyle.Linear, Enum.EasingDirection.In)
			task.delay(dur, function()
				if big and root.Parent then
					-- ¡Impacto! onda y destello
					addTrauma(0.15)
					sound("rbxasset://sounds/electronicpingshort.wav", 0.5, 0.5)
					for k = 0, 1 do
						local ring = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, ALTURA), Size = UDim2.fromOffset(40, 40),
							BackgroundTransparency = 1, ZIndex = 6 }, root)
						make("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
						local rs = make("UIStroke", { Color = k == 0 and tema.color2 or tema.color, Thickness = 10 }, ring)
						tween(ring, 0.6 + k * 0.2, { Size = UDim2.fromOffset(600, 600) }, Enum.EasingStyle.Quart)
						tween(rs, 0.6 + k * 0.2, { Transparency = 1, Thickness = 1 })
						Debris:AddItem(ring, 1)
					end
				end
				f:Destroy()
			end)
		end)
	end
	for i = 1, 8 do
		streak((i - 1) * 0.09, 0.1 + math.random() * 0.6, false)
	end
	streak(0.35, 0.42, true)
	return 0.9
end

-- ✨ Sol que gira detrás y lluvia de monedas
INTRO.HoraDorada = function(root, tema)
	local sun = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, ALTURA), Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1, ZIndex = 2 }, root)
	for i = 1, 18 do
		local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1400, i % 2 == 0 and 40 or 22),
			Rotation = i * 10, BackgroundColor3 = i % 2 == 0 and tema.color or tema.color2, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2 }, sun)
		make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.4),
			NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(0.6, 0.4), NumberSequenceKeypoint.new(1, 1) }) }, r)
		tween(r, 0.5, { BackgroundTransparency = 0.35 })
	end
	local core = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, ALTURA), Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = tema.color2, BackgroundTransparency = 0.3, ZIndex = 2 }, root)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, core)
	tween(core, 0.6, { Size = UDim2.fromOffset(260, 260) }, Enum.EasingStyle.Back)
	task.spawn(function()
		while sun.Parent do
			sun.Rotation += 0.6
			RunService.RenderStepped:Wait()
		end
	end)
	-- monedas que caen girando
	task.spawn(function()
		for _ = 1, 40 do
			if not root.Parent then
				return
			end
			local s = math.random(26, 44)
			local c = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), Position = UDim2.fromScale(math.random(), -0.08),
				BackgroundColor3 = rgb(255, 205, 50), BorderSizePixel = 0, ZIndex = 7 }, root)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, c)
			make("UIStroke", { Color = rgb(200, 130, 20), Thickness = 3 }, c)
			uiLabel({ Text = "$", Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), TextColor3 = rgb(255, 245, 190), ZIndex = 8 }, c, 1)
			local dur = 1.4 + math.random() * 1.2
			tween(c, dur, { Position = UDim2.new(c.Position.X.Scale + (math.random() - 0.5) * 0.1, 0, 1.1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.spawn(function()
				local t0 = os.clock()
				while c.Parent and os.clock() - t0 < dur do
					c.Size = UDim2.fromOffset(math.abs(math.cos((os.clock() - t0) * 7)) * s + 3, s)
					RunService.RenderStepped:Wait()
				end
				c:Destroy()
			end)
			task.wait(0.05)
		end
	end)
	return 0.6
end

-- 🔥 Llamas que suben desde abajo y pantalla que late en rojo
INTRO.Fiebre = function(root, tema)
	local vig = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(255, 60, 20), BackgroundTransparency = 1, ZIndex = 2 }, root)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.35, 1),
		NumberSequenceKeypoint.new(0.65, 1), NumberSequenceKeypoint.new(1, 0.1) }) }, vig)
	tween(vig, 0.4, { BackgroundTransparency = 0.2 })
	local flames = {}
	for i = 1, 16 do
		local w = 0.07 + math.random() * 0.06
		local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromScale(w, 0), Position = UDim2.fromScale((i - 0.5) / 16, 1.05),
			BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 }, root)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
		make("UIGradient", { Rotation = -90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 60, 20)), ColorSequenceKeypoint.new(0.5, tema.color),
			ColorSequenceKeypoint.new(1, tema.color2) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.2),
			NumberSequenceKeypoint.new(1, 1) }) }, f)
		table.insert(flames, { f = f, h = 0.25 + math.random() * 0.25, ph = math.random() * 6, w = w })
	end
	task.spawn(function()
		local t0 = os.clock()
		while root.Parent do
			local t = os.clock() - t0
			local grow = math.min(1, t / 0.5)
			for _, fl in ipairs(flames) do
				local h = fl.h * grow * (0.75 + 0.25 * math.sin(t * 9 + fl.ph) + 0.1 * math.sin(t * 23 + fl.ph))
				fl.f.Size = UDim2.fromScale(fl.w * (0.9 + 0.1 * math.sin(t * 7 + fl.ph)), h)
			end
			vig.BackgroundTransparency = 0.25 + 0.15 * math.sin(t * 6)
			RunService.RenderStepped:Wait()
		end
	end)
	return 0.5
end

-- 🎉 Confeti
INTRO.Festival = function(root, tema)
	local cols = { rgb(255, 90, 122), rgb(255, 196, 60), rgb(94, 224, 122), rgb(75, 184, 255), rgb(157, 107, 255), WHITE }
	for _ = 1, 90 do
		local s = math.random(8, 16)
		local c = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s * 0.6), Position = UDim2.fromScale(math.random(), -0.05 - math.random() * 0.3),
			BackgroundColor3 = cols[math.random(#cols)], BorderSizePixel = 0, Rotation = math.random(0, 360), ZIndex = 7 }, root)
		local dur = 1.6 + math.random() * 1.6
		tween(c, dur, { Position = UDim2.new(c.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.1, 0), Rotation = c.Rotation + math.random(-540, 540) },
			Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		Debris:AddItem(c, dur + 0.1)
	end
	return 0.3
end

-- Lo llama PrioridadUI cuando no hay carrera, tienda ni menú abierto. seguir() devuelve false si el jugador abre algo
-- o empieza una carrera: entonces el cartel se va enseguida. Devuelve true si dio tiempo a leerlo.
local function announce(id, seguir)
	local ev, tema = eventDef(id), Config.EventosTema[id]
	if not (ev and tema) then
		return
	end
	local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	local dim = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(6, 4, 16), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1 }, root)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.6),
		NumberSequenceKeypoint.new(1, 1) }) }, dim)
	tween(dim, 0.5, { BackgroundTransparency = 0.55 }, Enum.EasingStyle.Sine)
	sound("rbxasset://sounds/swoosh.wav", 0.45, 0.8)

	local intro = INTRO[id]
	local wait0 = intro and intro(root, tema) or 0.4
	task.wait(wait0)

	-- Cartel (v2, presentación AAA): rayo de luz, tarjeta de cristal, título con brillo, datos en chips y chispas.
	local UIF = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
	local UIF_MED = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold)
	-- rayo de luz horizontal que se abre desde el centro
	local streak = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, ALTURA), Size = UDim2.new(0, 0, 0, 6),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 9 }, root)
	make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, tema.color), ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(1, tema.color) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1) }) }, streak)
	tween(streak, 0.45, { Size = UDim2.new(0.8, 0, 0, 6) }, Enum.EasingStyle.Quart)
	task.delay(0.35, function()
		tween(streak, 0.5, { Size = UDim2.new(0.8, 0, 0, 1), BackgroundTransparency = 0.6 })
	end)

	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, ALTURA), Size = UDim2.fromOffset(900, 330),
		BackgroundTransparency = 1, ZIndex = 10 }, root)
	local function escala()
		return vpScale() * ESCALA
	end
	local sc = make("UIScale", { Scale = escala() * 0.86 }, holder)
	tween(sc, 0.5, { Scale = escala() }, Enum.EasingStyle.Quint)
	-- tarjeta de cristal oscuro con borde de color
	local card = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.new(0.96, 0, 0, 250),
		BackgroundColor3 = INK, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10 }, holder)
	make("UICorner", { CornerRadius = UDim.new(0, 22) }, card)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(tema.color:Lerp(INK, 0.55), INK) }, card)
	local cardStroke = make("UIStroke", { Color = WHITE, Thickness = 3, Transparency = 1 }, card)
	make("UIGradient", { Rotation = 0, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, tema.color), ColorSequenceKeypoint.new(0.5, tema.color2),
		ColorSequenceKeypoint.new(1, tema.color) }) }, cardStroke)
	tween(card, 0.35, { BackgroundTransparency = 0.22 })
	tween(cardStroke, 0.35, { Transparency = 0 })
	-- etiqueta "¡EVENTO!"
	local tag = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -10), Size = UDim2.fromOffset(260, 46),
		BackgroundColor3 = tema.color, ZIndex = 13 }, holder)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, tag)
	make("UIStroke", { Color = WHITE, Thickness = 2.5 }, tag)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(tema.color2:Lerp(WHITE, 0.15), tema.color) }, tag)
	local tagText = uiLabel({ Text = tema.icono .. "  ¡EVENTO!  " .. tema.icono, Size = UDim2.fromScale(0.9, 0.7), Position = UDim2.fromScale(0.05, 0.15),
		ZIndex = 14, FontFace = UIF }, tag, 2)
	tween(tag, 0.4, { Position = UDim2.new(0.5, 0, 0, 52) }, Enum.EasingStyle.Back)
	-- título con degradado y brillo que lo recorre
	local title = uiLabel({ Text = ev.nombre, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UDim2.new(0.92, 0, 0, 112),
		ZIndex = 12 }, holder, 6)
	local grad = make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.45, tema.color2),
		ColorSequenceKeypoint.new(1, tema.color) }) }, title)
	local shine = make("TextLabel", { Text = ev.nombre, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UDim2.new(0.92, 0, 0, 112),
		BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = WHITE, ZIndex = 13 }, holder)
	local shineGrad = make("UIGradient", { Rotation = 15, Offset = Vector2.new(-1.2, 0), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.44, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(0.56, 1), NumberSequenceKeypoint.new(1, 1) }) }, shine)
	task.delay(0.3, function()
		tween(shineGrad, 0.8, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine)
	end)
	-- datos ordenados en chips: efecto y duración
	local chips = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 206), Size = UDim2.new(0.9, 0, 0, 44),
		BackgroundTransparency = 1, ZIndex = 12 }, holder)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12) }, chips)
	local function chip(txt, color)
		local c = make("Frame", { Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = INK, BackgroundTransparency = 1,
			ZIndex = 12 }, chips)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, c)
		local st = make("UIStroke", { Color = color, Thickness = 2, Transparency = 1 }, c)
		make("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, c)
		local l = make("TextLabel", { Size = UDim2.fromOffset(0, 26), Position = UDim2.fromOffset(0, 7), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1, Text = txt, FontFace = UIF, TextSize = 24, TextColor3 = color:Lerp(WHITE, 0.35), TextTransparency = 1, ZIndex = 13 }, c)
		return c, st, l
	end
	local chipParts = {}
	table.insert(chipParts, { chip(ev.desc or "", tema.color2) })
	local fin = ReplicatedStorage:GetAttribute("EventoFin")
	if fin and fin - now() > 1 then
		local left = math.max(0, math.floor(fin - now()))
		table.insert(chipParts, { chip(string.format("⏱ %d:%02d", left // 60, left % 60), WHITE) })
	end
	task.delay(0.3, function()
		for k, cp in ipairs(chipParts) do
			task.delay((k - 1) * 0.12, function()
				tween(cp[1], 0.3, { BackgroundTransparency = 0.25 })
				tween(cp[2], 0.3, { Transparency = 0 })
				tween(cp[3], 0.3, { TextTransparency = 0 })
			end)
		end
	end)
	local lema = make("TextLabel", { Text = tema.lema or "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 262), Size = UDim2.new(0.86, 0, 0, 30),
		BackgroundTransparency = 1, FontFace = UIF_MED, TextScaled = true, TextColor3 = Color3.fromRGB(235, 232, 245), TextTransparency = 1, ZIndex = 12 }, holder)
	make("UIStroke", { Color = INK, Thickness = 1.5, Transparency = 0.3 }, lema)
	task.delay(0.7, function()
		tween(lema, 0.4, { TextTransparency = 0 })
	end)
	-- chispas que salen disparadas del título (pocas: no saturan la pantalla)
	for k = 1, 22 do
		local a = math.rad(k * (360 / 22) + math.random(-8, 8))
		local s = math.random(5, 10)
		local p = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, ALTURA), Size = UDim2.fromOffset(s, s),
			BackgroundColor3 = k % 2 == 0 and tema.color2 or WHITE, BorderSizePixel = 0, ZIndex = 11 }, root)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, p)
		local d = math.random(220, 420) * escala()
		tween(p, 0.8 + math.random() * 0.4, { Position = UDim2.new(0.5, math.cos(a) * d, ALTURA, math.sin(a) * d * 0.55), BackgroundTransparency = 1,
			Size = UDim2.fromOffset(2, 2) }, Enum.EasingStyle.Quart)
		Debris:AddItem(p, 1.3)
	end
	addTrauma(0.1)
	sound("rbxasset://sounds/electronicpingshort.wav", 0.6, 0.7)
	task.delay(0.12, function()
		sound("rbxasset://sounds/electronicpingshort.wav", 0.5, 1.05)
	end)
	-- destello
	local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = tema.color2:Lerp(WHITE, 0.5), BackgroundTransparency = setting("AjDestellos") and 0.78 or 1,
		BorderSizePixel = 0, ZIndex = 19 }, root)
	tween(flash, 0.4, { BackgroundTransparency = 1 })

	-- mientras se ve: brillo del título, etiqueta que respira, latido suave y (en Fiebre) temblor de calor
	local tStart = os.clock()
	local lastShine = 0
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - tStart
		grad.Offset = Vector2.new(0, math.sin(t * 3) * 0.3)
		tag.Rotation = math.sin(t * 2) * 0.8
		if t > 0.45 then
			sc.Scale = escala() * (1 + 0.008 * math.sin(t * 2.4))
		end
		if t - lastShine > 1.6 then
			lastShine = t
			shineGrad.Offset = Vector2.new(-1.2, 0)
			tween(shineGrad, 0.8, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine)
		end
	end)
	local entero = true
	while os.clock() - tStart < 3.6 do
		if not seguir() then
			entero = os.clock() - tStart > 1.6
			break
		end
		task.wait(0.05)
	end
	local corte = os.clock() - tStart < 3.5 -- interrumpido: se va más rápido
	local ts = corte and 0.18 or 0.4
	conn:Disconnect()
	-- salida: la tarjeta se encoge y se desvanece, el rayo se cierra y vuelve la nitidez
	tween(sc, ts, { Scale = escala() * 0.92 }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	tween(streak, ts, { Size = UDim2.new(0, 0, 0, 1) })
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") then
			tween(d, ts, { TextTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, ts, { Transparency = 1 })
		elseif d:IsA("Frame") then
			tween(d, ts, { BackgroundTransparency = 1 })
		end
	end
	task.wait(ts + 0.05)
	root:Destroy()
	return entero
end

-- Aviso pequeño al acabar
local function endToast(id, seguir, finEn)
	local ev, tema = eventDef(id), Config.EventosTema[id]
	if not ev then
		return
	end
	local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), Size = UDim2.fromOffset(420, 46),
		BackgroundColor3 = INK, BackgroundTransparency = 0.1, ZIndex = 30 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, f)
	make("UIStroke", { Color = tema and tema.color or WHITE, Thickness = 3 }, f)
	make("UIScale", { Scale = vpScale() }, f)
	f.Size = UDim2.fromOffset(440, 70)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new((tema and tema.color or WHITE):Lerp(INK, 0.6), INK) }, f)
	uiLabel({ Text = "⏰ " .. ev.nombre .. " ha terminado", Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 5), ZIndex = 31 }, f, 2)
	-- cuánto falta para el siguiente (un evento nuevo cada EventoDuracion + EventoIntervalo)
	local P = Config.Progresion or {}
	local nextAt = finEn + (P.EventoIntervalo or 180)
	local nxt = uiLabel({ Text = "", Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 42), ZIndex = 31,
		TextColor3 = rgb(220, 215, 240) }, f, 1.5)
	task.spawn(function()
		while nxt.Parent do
			local s = math.max(0, math.floor(nextAt - now()))
			nxt.Text = string.format("Próximo evento en %d:%02d", s // 60, s % 60)
			task.wait(0.5)
		end
	end)
	-- brillo que recorre la tarjeta al entrar
	local sh = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 32 }, f)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, sh)
	local shg = make("UIGradient", { Rotation = 20, Offset = Vector2.new(-1.2, 0), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1) }) }, sh)
	tween(shg, 0.9, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine)
	Debris:AddItem(sh, 1)
	tween(f, 0.45, { Position = UDim2.new(0.5, 0, 0, 120) }, Enum.EasingStyle.Quint)
	local t0 = os.clock()
	while os.clock() - t0 < 3.6 and seguir() do
		task.wait(0.05)
	end
	tween(f, 0.25, { Position = UDim2.new(0.5, 0, 0, -90) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.3)
	f:Destroy()
	return true
end

-- =====================================================================
-- 2. AMBIENTE MIENTRAS DURA EL EVENTO
-- =====================================================================
local AMBIENTE = {
	Meteoritos = { tint = rgb(215, 200, 255), brightness = -0.06, saturation = 0.06, contrast = 0.08,
		particle = { tex = SPARK, color = ColorSequence.new(rgb(190, 160, 255), rgb(255, 200, 140)), rate = 30, speed = { 4, 8 }, acc = Vector3.new(-3, -10, 2), size = 0.35 } },
	HoraDorada = { tint = rgb(255, 238, 200), brightness = 0.02, saturation = 0.14, contrast = 0.05,
		particle = { tex = SPARK, color = ColorSequence.new(rgb(255, 220, 90), rgb(255, 250, 200)), rate = 40, speed = { 1, 3 }, acc = Vector3.new(0, -3, 0), size = 0.4 } },
	Fiebre = { tint = rgb(255, 222, 205), brightness = 0, saturation = 0.12, contrast = 0.12,
		particle = { tex = SPARK, color = ColorSequence.new(rgb(255, 210, 80), rgb(255, 80, 30)), rate = 30, speed = { 2, 5 }, acc = Vector3.new(0, 6, 0), size = 0.3 } },
	Festival = { tint = rgb(255, 245, 250), brightness = 0.02, saturation = 0.16, contrast = 0.05,
		particle = { tex = SPARK, color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 90, 122)), ColorSequenceKeypoint.new(0.5, rgb(75, 184, 255)),
			ColorSequenceKeypoint.new(1, rgb(255, 220, 80)) }), rate = 25, speed = { 1, 3 }, acc = Vector3.new(0, -4, 0), size = 0.45 } },
}

local amb = { cc = nil, holder = nil, extras = {}, id = nil }
local function clearAmbient()
	if amb.cc then
		local cc = amb.cc
		tween(cc, 2, { TintColor = WHITE, Brightness = 0, Saturation = 0, Contrast = 0 })
		Debris:AddItem(cc, 2.1)
	end
	if amb.holder then
		amb.holder:Destroy()
	end
	for _, e in ipairs(amb.extras) do
		if e.Parent then
			e:Destroy()
		end
	end
	amb = { cc = nil, holder = nil, extras = {}, id = nil }
end

local function groundAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { fx, player.Character }
	local hit = workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
	return hit and hit.Position or pos
end

-- Gimnasio en llamas: aros de fuego en las tres zonas de entrenamiento
local function fireZones()
	local list = {}
	for _, zone in pairs(Config.Zones) do
		local c = groundAt(zone.center + Vector3.new(0, 5, 0))
		local r = math.min(zone.size.X, zone.size.Z) * 0.42
		local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, r * 2, r * 2), Color = rgb(255, 110, 30), Transparency = 0.55,
			CFrame = CFrame.new(c + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2) })
		table.insert(list, ring)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			local p = fxPart({ Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(c + Vector3.new(math.cos(a) * r, 1, math.sin(a) * r)) })
			make("Fire", { Size = 5, Heat = 9, Color = rgb(255, 140, 40), SecondaryColor = rgb(255, 60, 20) }, p)
			if i % 3 == 0 then
				make("PointLight", { Color = rgb(255, 120, 40), Range = 16, Brightness = 1.5 }, p)
			end
			table.insert(list, p)
		end
	end
	return list
end

-- Fuegos artificiales sobre el lobby
local function firework()
	local spawnLoc = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local c = spawnLoc and spawnLoc.Position or Vector3.new(2.5, 1, -50)
	local from = c + Vector3.new(math.random(-50, 50), 0, math.random(-40, 40))
	local top = from + Vector3.new(math.random(-6, 6), math.random(45, 70), math.random(-6, 6))
	local col = Color3.fromHSV(math.random(), 0.75, 1)
	local rocket = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, Color = col, CFrame = CFrame.new(from) })
	local a0 = make("Attachment", { Position = Vector3.new(0, 0.3, 0) }, rocket)
	local a1 = make("Attachment", { Position = Vector3.new(0, -0.3, 0) }, rocket)
	make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.5, Color = ColorSequence.new(col, WHITE), LightEmission = 1,
		Transparency = NumberSequence.new(0, 1), FaceCamera = true }, rocket)
	tween(rocket, 1, { CFrame = CFrame.new(top) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.delay(1, function()
		rocket.Transparency = 1
		local e = make("ParticleEmitter", { Texture = SPARK, Rate = 0, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(col, WHITE),
			Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(22, 30), SpreadAngle = Vector2.new(180, 180), Drag = 2.5,
			Acceleration = Vector3.new(0, -8, 0), Size = NumberSequence.new(1.4, 0) }, rocket)
		e:Emit(80)
		local l = make("PointLight", { Color = col, Range = 60, Brightness = 4 }, rocket)
		tween(l, 1.2, { Brightness = 0 })
		sound("rbxasset://sounds/electronicpingshort.wav", 0.25, 0.4 + math.random() * 0.2, rocket)
		Debris:AddItem(rocket, 2)
	end)
end

local function applyAmbient(id)
	clearAmbient()
	local a = AMBIENTE[id]
	if not a then
		return
	end
	amb.id = id
	local cc = make("ColorCorrectionEffect", { Name = "EventoCC", TintColor = WHITE }, Lighting)
	tween(cc, 2.5, { TintColor = a.tint, Brightness = a.brightness, Saturation = a.saturation, Contrast = a.contrast })
	amb.cc = cc
	-- partículas alrededor de la cámara
	local holder = fxPart({ Name = "AmbienteEvento", Size = Vector3.new(80, 1, 80), Transparency = 1 })
	local pa = a.particle
	make("ParticleEmitter", { Texture = pa.tex, Rate = pa.rate, LightEmission = 0.9, LightInfluence = 0, Color = pa.color,
		Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(pa.speed[1], pa.speed[2]), SpreadAngle = Vector2.new(25, 25),
		Acceleration = pa.acc, Size = NumberSequence.new(pa.size, 0), EmissionDirection = pa.acc.Y > 0 and Enum.NormalId.Top or Enum.NormalId.Bottom }, holder)
	amb.holder = holder
	if id == "Fiebre" then
		amb.extras = fireZones()
	end
	local myAmb = amb
	task.spawn(function()
		local nextFw = 0
		while amb == myAmb and holder.Parent do
			local cp = camera.CFrame.Position
			local y = a.particle.acc.Y > 0 and cp.Y - 18 or cp.Y + 22
			holder.CFrame = CFrame.new(cp.X, y, cp.Z)
			if id == "Festival" and os.clock() > nextFw then
				nextFw = os.clock() + 1.2 + math.random() * 1.6
				task.spawn(firework)
			end
			task.wait(0.1)
		end
	end)
end

-- =====================================================================
-- 3. EFECTOS DEL SERVIDOR
-- =====================================================================
local function shockwave(pos, color, radius, time)
	local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2, 2), Color = color, Transparency = 0.1,
		CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2) })
	tween(ring, time or 0.7, { Size = Vector3.new(0.1, radius * 2, radius * 2), Transparency = 1 }, Enum.EasingStyle.Quart)
	Debris:AddItem(ring, (time or 0.7) + 0.1)
end

local function burst(pos, color, n, speed)
	local p = fxPart({ Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(pos) })
	local e = make("ParticleEmitter", { Texture = SPARK, Rate = 0, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(color, WHITE),
		Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new((speed or 20) * 0.5, speed or 20), SpreadAngle = Vector2.new(180, 180), Drag = 3,
		Acceleration = Vector3.new(0, -10, 0), Size = NumberSequence.new(1, 0) }, p)
	e:Emit(n or 30)
	Debris:AddItem(p, 1.6)
end

local function debris(pos, color, n)
	for _ = 1, n do
		local s = 0.4 + math.random() * 0.9
		local rock = fxPart({ Size = Vector3.new(s, s, s), Color = color, Material = Enum.Material.Slate, CFrame = CFrame.new(pos + Vector3.new(0, 1, 0)) })
		local dir = Vector3.new(math.random() - 0.5, 0.6 + math.random(), math.random() - 0.5).Unit * (14 + math.random() * 12)
		local spin = CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 1.2 and rock.Parent do
				local t = os.clock() - t0
				rock.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0) + dir * t + Vector3.new(0, -30 * t * t, 0)) * spin * CFrame.Angles(t * 7, t * 4, 0)
				rock.Transparency = math.max(0, (t - 0.8) / 0.4)
				task.wait()
			end
			rock:Destroy()
		end)
	end
end

-- ☄️ Meteorito: señal en el suelo, bola de fuego con estela e impacto con cráter
local function meteoro(m)
	local tema = Config.EventosTema.Meteoritos
	local pos, from = m.pos, m.from
	local left = m.t - (now() - (m.start or now()))
	if left <= 0.1 then
		return
	end
	local size = m.size or 3
	local outer = m.huevo and tema.color or tema.color2
	-- señal de aviso en el suelo
	local mark = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, size * 4, size * 4), Color = m.huevo and tema.color or rgb(255, 80, 50),
		Transparency = 0.6, CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2) })
	local markIn = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.16, 0.5, 0.5), Color = WHITE, Transparency = 0.4,
		CFrame = mark.CFrame })
	tween(markIn, left, { Size = Vector3.new(0.16, size * 4, size * 4), Transparency = 0.7 }, Enum.EasingStyle.Linear)
	-- la bola
	local core = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * size, Color = rgb(255, 245, 220), CFrame = CFrame.new(from) })
	local shell = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 1.5, Color = outer, Transparency = 0.45, CFrame = CFrame.new(from) })
	local a0 = make("Attachment", { Position = Vector3.new(0, size * 0.5, 0) }, core)
	local a1 = make("Attachment", { Position = Vector3.new(0, -size * 0.5, 0) }, core)
	make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.45, MinLength = 0, FaceCamera = true, LightEmission = 1,
		Color = ColorSequence.new(WHITE, outer), Transparency = NumberSequence.new(0.1, 1), WidthScale = NumberSequence.new(1, 0.2) }, core)
	make("ParticleEmitter", { Texture = FIRE, Rate = 60, LightEmission = 1, Color = ColorSequence.new(outer, rgb(255, 120, 40)),
		Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(1, 3), Size = NumberSequence.new(size * 1.1, 0),
		Transparency = NumberSequence.new(0.2, 1) }, core)
	make("ParticleEmitter", { Texture = SMOKE, Rate = 25, Color = ColorSequence.new(rgb(70, 60, 90)), Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(0.5, 1), Size = NumberSequence.new(size, size * 2.5), Transparency = NumberSequence.new(0.5, 1) }, core)
	local light = make("PointLight", { Color = outer, Range = size * 10, Brightness = 3 }, core)
	sound("rbxasset://sounds/Rocket whoosh 01.wav", m.huevo and 0.6 or 0.35, 0.8, core)
	local t0 = os.clock()
	while os.clock() - t0 < left do
		local a = (os.clock() - t0) / left
		local e = a * a * 0.45 + a * 0.55
		local p = from:Lerp(pos, e)
		core.CFrame = CFrame.lookAt(p, pos)
		shell.CFrame = core.CFrame
		mark.Transparency = 0.45 + 0.3 * math.sin(os.clock() * 14)
		RunService.RenderStepped:Wait()
	end
	core:Destroy()
	shell:Destroy()
	mark:Destroy()
	markIn:Destroy()
	-- ¡IMPACTO!
	shakeNear(pos, m.huevo and 0.9 or 0.45, m.huevo and 130 or 70)
	local sndPart = fxPart({ Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(pos) })
	sound("rbxasset://sounds/collide.wav", m.huevo and 1 or 0.6, 0.6, sndPart)
	Debris:AddItem(sndPart, 5)
	shockwave(pos, outer, size * (m.huevo and 9 or 6), 0.7)
	shockwave(pos, WHITE, size * (m.huevo and 5 or 3.5), 0.45)
	burst(pos + Vector3.new(0, 1, 0), outer, m.huevo and 70 or 30, m.huevo and 35 or 22)
	debris(pos, rgb(60, 48, 80), m.huevo and 12 or 6)
	local flashP = fxPart({ Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) })
	local fl = make("PointLight", { Color = outer, Range = size * 16, Brightness = 8 }, flashP)
	tween(fl, 1, { Brightness = 0 })
	Debris:AddItem(flashP, 1.1)
	-- cráter que se queda humeando un rato
	local crater = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, size * 3.2, size * 3.2), Color = rgb(30, 22, 40), Material = Enum.Material.Slate,
		CFrame = CFrame.new(pos + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2) })
	local glowRing = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.13, size * 1.6, size * 1.6), Color = rgb(255, 120, 40), Transparency = 0.2,
		CFrame = crater.CFrame })
	make("ParticleEmitter", { Texture = SMOKE, Rate = 6, Color = ColorSequence.new(rgb(80, 70, 100)), Lifetime = NumberRange.new(1.5, 2.5),
		Speed = NumberRange.new(1, 2), Size = NumberSequence.new(1, 4), Transparency = NumberSequence.new(0.5, 1), EmissionDirection = Enum.NormalId.Right }, crater)
	tween(glowRing, 6, { Transparency = 1 })
	task.delay(7, function()
		tween(crater, 2, { Transparency = 1 })
	end)
	Debris:AddItem(crater, 9.2)
	Debris:AddItem(glowRing, 6.1)
end

-- ✨ Rayo de sol que baja del cielo
local function rayoSol(m)
	local tema = Config.EventosTema.HoraDorada
	local h = 220
	local beam = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 0.5, 0.5), Color = tema.color2, Transparency = 0.2,
		CFrame = CFrame.new(m.pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2) })
	local outer = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 1, 1), Color = tema.color, Transparency = 0.6, CFrame = beam.CFrame })
	tween(beam, m.t, { Size = Vector3.new(h, 4, 4) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(outer, m.t, { Size = Vector3.new(h, 10, 10) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	sound("rbxasset://sounds/electronicpingshort.wav", 0.4, 0.5, beam)
	task.wait(m.t)
	shockwave(m.pos, tema.color, 18, 0.7)
	burst(m.pos + Vector3.new(0, 2, 0), tema.color, 50, 25)
	shakeNear(m.pos, 0.4, 80)
	tween(beam, 1.2, { Transparency = 1, Size = Vector3.new(h, 0.5, 0.5) })
	tween(outer, 1.2, { Transparency = 1 })
	Debris:AddItem(beam, 1.3)
	Debris:AddItem(outer, 1.3)
end

-- 🔥 Columna de fuego que sale del suelo
local function columnaFuego(m)
	local p = fxPart({ Size = Vector3.new(4, 1, 4), Transparency = 1, CFrame = CFrame.new(m.pos) })
	local e = make("ParticleEmitter", { Texture = FIRE, Rate = 120, LightEmission = 1, Color = ColorSequence.new(rgb(255, 220, 80), rgb(255, 60, 20)),
		Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(25, 40), SpreadAngle = Vector2.new(8, 8), Size = NumberSequence.new(4, 1),
		Transparency = NumberSequence.new(0.1, 1), EmissionDirection = Enum.NormalId.Top }, p)
	local l = make("PointLight", { Color = rgb(255, 120, 40), Range = 40, Brightness = 5 }, p)
	shakeNear(m.pos, 0.35, 70)
	task.wait(m.t)
	e.Rate = 0
	shockwave(m.pos, rgb(255, 110, 30), 16, 0.6)
	burst(m.pos + Vector3.new(0, 2, 0), rgb(255, 140, 40), 40, 25)
	tween(l, 1, { Brightness = 0 })
	Debris:AddItem(p, 1.5)
end

-- Texto que sube (premio)
local function floatText(pos, text, color)
	local p = fxPart({ Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(pos + Vector3.new(0, 2, 0)) })
	local bb = make("BillboardGui", { Size = UDim2.fromOffset(220, 60), AlwaysOnTop = true, LightInfluence = 0 }, p)
	local l = uiLabel({ Text = text, Size = UDim2.fromScale(1, 1), TextColor3 = color:Lerp(WHITE, 0.4) }, bb, 3)
	local sc = make("UIScale", { Scale = 0.3 }, l)
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(p, 1.3, { CFrame = p.CFrame + Vector3.new(0, 6, 0) }, Enum.EasingStyle.Quad)
	task.delay(0.8, function()
		tween(l, 0.5, { TextTransparency = 1 })
	end)
	Debris:AddItem(p, 1.4)
end

if EventoFX then
	EventoFX.OnClientEvent:Connect(function(m)
		if typeof(m) ~= "table" then
			return
		end
		local ok, err = pcall(function()
			if m.tipo == "meteoro" then
				meteoro(m)
			elseif m.tipo == "rayoSol" then
				rayoSol(m)
			elseif m.tipo == "columnaFuego" then
				columnaFuego(m)
			elseif m.tipo == "premio" then
				burst(m.pos, m.color or WHITE, 20, 14)
				floatText(m.pos, m.texto or "", m.color or WHITE)
				sound("rbxasset://sounds/electronicpingshort.wav", 0.35, 1.4)
			elseif m.tipo == "recogido" then
				shockwave(m.pos, m.color or WHITE, 14, 0.6)
				burst(m.pos, m.color or WHITE, 50, 28)
			elseif m.tipo == "desaparece" then
				burst(m.pos, rgb(200, 200, 220), 12, 8)
			end
		end)
		if not ok then
			warn("[EventosCliente] " .. tostring(err))
		end
	end)
end

-- =====================================================================
-- 4. OBJETOS RECOGIBLES (huevos exclusivos, fragmentos, monedas)
-- =====================================================================
local function decorate(obj)
	task.spawn(function()
		local tipo = obj:GetAttribute("Tipo")
		local temaId = obj:GetAttribute("Tema")
		local tema = Config.EventosTema[temaId] or {}
		local color = tema.color or WHITE
		local baseY = obj:GetAttribute("BaseY") or obj.Position.Y
		local x, z = obj.Position.X, obj.Position.Z
		local ph = math.random() * 6
		local model = make("Model", { Name = "Recogible" .. tostring(tipo) }, fx)
		local egg, coin
		if tipo == "Huevo" then
			egg = HuevosModelo.Build(obj:GetAttribute("Huevo") or "Brillante")
			egg.Parent = model
			local beam = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(60, 1.2, 1.2), Color = color, Transparency = 0.55,
				CFrame = CFrame.new(x, baseY + 30, z) * CFrame.Angles(0, 0, math.pi / 2) })
			beam.Parent = model
			local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 9, 9), Color = color, Transparency = 0.4,
				CFrame = CFrame.new(x, baseY - 2.6, z) * CFrame.Angles(0, 0, math.pi / 2) })
			ring.Parent = model
			local bb = make("BillboardGui", { Size = UDim2.fromOffset(240, 70), StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0), AlwaysOnTop = true,
				MaxDistance = 260, LightInfluence = 0 }, egg.PrimaryPart)
			uiLabel({ Text = (tema.huevoNombre or "Huevo"), Size = UDim2.new(1, 0, 0.55, 0), TextColor3 = color:Lerp(WHITE, 0.35) }, bb, 3)
			uiLabel({ Text = "⭐ EXCLUSIVO · ¡Tócalo!", Size = UDim2.new(1, 0, 0.4, 0), Position = UDim2.fromScale(0, 0.58), Font = Enum.Font.GothamBold }, bb, 2)
			burst(Vector3.new(x, baseY, z), color, 40, 20)
		elseif tipo == "Moneda" then
			coin = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2.6, 2.6), Color = rgb(255, 200, 40), Material = Enum.Material.Foil, Reflectance = 0.3 })
			coin.Parent = model
			local inner = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.55, 1.6, 1.6), Color = rgb(255, 240, 160) })
			inner.Parent = model
			make("PointLight", { Color = rgb(255, 210, 80), Range = 8, Brightness = 1.2 }, coin)
			make("ParticleEmitter", { Texture = SPARK, Rate = 3, LightEmission = 1, Color = ColorSequence.new(rgb(255, 230, 120)), Lifetime = NumberRange.new(0.6, 1),
				Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.5, 0) }, coin)
		elseif tipo == "Fragmento" then
			obj.LocalTransparencyModifier = 1
			coin = fxPart({ Size = Vector3.new(1.2, 2.2, 1.2), Color = rgb(190, 140, 255), Material = Enum.Material.Glass, Transparency = 0.15 })
			coin.Parent = model
			local inner = fxPart({ Size = Vector3.new(0.6, 1.4, 0.6), Color = rgb(255, 170, 80) })
			inner.Parent = model
			make("PointLight", { Color = rgb(190, 140, 255), Range = 8, Brightness = 1.5 }, coin)
			make("ParticleEmitter", { Texture = SPARK, Rate = 4, LightEmission = 1, Color = ColorSequence.new(rgb(200, 170, 255)), Lifetime = NumberRange.new(0.6, 1),
				Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.5, 0) }, coin)
		end
		while obj.Parent do
			local t = os.clock() + ph
			if egg then
				local cf = CFrame.new(x, baseY + 0.8 + math.sin(t * 2) * 0.6, z)
				HuevosModelo.Animate(egg, t, cf, 0)
				for _, d in ipairs(model:GetChildren()) do
					if d:IsA("BasePart") and d.Shape == Enum.PartType.Cylinder then
						d.Transparency = (d.Size.X > 10 and 0.55 or 0.35) + math.sin(t * 3) * 0.12
					end
				end
			elseif coin then
				local cf = CFrame.new(x, baseY + 0.4 + math.sin(t * 2.5) * 0.4, z) * CFrame.Angles(0, t * 2.4, 0)
				for _, d in ipairs(model:GetChildren()) do
					if d:IsA("BasePart") then
						d.CFrame = tipo == "Moneda" and cf or (cf * CFrame.Angles(0, 0, 0.3))
					end
				end
			end
			RunService.RenderStepped:Wait()
		end
		model:Destroy()
	end)
end
CollectionService:GetInstanceAddedSignal("EventoRecogible"):Connect(decorate)
for _, o in ipairs(CollectionService:GetTagged("EventoRecogible")) do
	decorate(o)
end

-- =====================================================================
-- INICIO / FIN
-- =====================================================================
-- =====================================================================
-- EFECTOS EN EL MUNDO AL EMPEZAR UN EVENTO (solo visuales, alrededor de tu personaje)
-- =====================================================================
local function inicioMundo(id)
	local tema = Config.EventosTema[id]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (tema and root) then
		return
	end
	local pos = Vector3.new(root.Position.X, root.Position.Y - 3, root.Position.Z)
	-- onda de choque doble en el suelo y estallido de chispas
	shockwave(pos, tema.color, 70, 1.1)
	task.delay(0.25, shockwave, pos, tema.color2 or WHITE, 45, 0.9)
	burst(pos + Vector3.new(0, 3, 0), tema.color, 40, 28)
	-- 8 columnas de luz que suben a tu alrededor y se apagan
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2
		local p = pos + Vector3.new(math.cos(a) * 22, 0, math.sin(a) * 22)
		local col = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2.5, 2.5), Color = k % 2 == 0 and tema.color or (tema.color2 or WHITE),
			Material = Enum.Material.Neon, Transparency = 0.25, CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.pi / 2) })
		task.delay(k * 0.04, function()
			tween(col, 0.45, { Size = Vector3.new(60, 2.5, 2.5), CFrame = CFrame.new(p + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.pi / 2) },
				Enum.EasingStyle.Quart)
			task.wait(0.9)
			tween(col, 0.5, { Transparency = 1, Size = Vector3.new(60, 0.3, 0.3) })
		end)
		Debris:AddItem(col, 2.2)
	end
	-- destello de color en la iluminación
	local cc = make("ColorCorrectionEffect", { Name = "EventoDestello", TintColor = WHITE, Brightness = 0 }, Lighting)
	tween(cc, 0.25, { TintColor = tema.color:Lerp(WHITE, 0.55), Brightness = 0.12 })
	task.delay(0.3, function()
		tween(cc, 1, { TintColor = WHITE, Brightness = 0 })
	end)
	Debris:AddItem(cc, 1.5)
end

-- Aviso de los últimos 10 segundos: cuenta atrás grande arriba que late y se va
local function ultimosSegundos(id)
	if ReplicatedStorage:GetAttribute("Evento") ~= id then
		return
	end
	local tema = Config.EventosTema[id] or {}
	local col = tema.color or WHITE
	local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34 + 112 * vpScale()), Size = UDim2.fromOffset(330, 44),
		BackgroundColor3 = INK, BackgroundTransparency = 0.15, ZIndex = 30 }, gui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	make("UIStroke", { Color = col, Thickness = 3 }, f)
	local sc = make("UIScale", { Scale = 0 }, f)
	tween(sc, 0.35, { Scale = vpScale() }, Enum.EasingStyle.Back)
	local l = uiLabel({ Text = "", Size = UDim2.new(1, -24, 1, -12), Position = UDim2.fromOffset(12, 6), ZIndex = 31, TextColor3 = col:Lerp(WHITE, 0.4) }, f, 2)
	local fin = ReplicatedStorage:GetAttribute("EventoFin") or (now() + 10)
	while f.Parent and ReplicatedStorage:GetAttribute("Evento") == id and fin - now() > 0 do
		local s = math.ceil(fin - now())
		f.Visible = not PrioridadUI.Ocupado() and not PrioridadUI.Mostrando() -- nunca encima de una carrera, tienda, menú u otro aviso
		if l.Text ~= ("⏳ ¡Últimos " .. s .. " s del evento!") then
			l.Text = "⏳ ¡Últimos " .. s .. " s del evento!"
			sc.Scale = vpScale() * 1.12
			tween(sc, 0.25, { Scale = vpScale() })
		end
		task.wait(0.1)
	end
	tween(sc, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.wait(0.3)
	f:Destroy()
end

if EventoTema then
	EventoTema.OnClientEvent:Connect(function(m)
		if typeof(m) ~= "table" then
			return
		end
		if m.tipo == "inicio" then
			applyAmbient(m.id)
			PrioridadUI.Quitar("EventoFin") -- el aviso de que acabó el anterior ya no interesa
			PrioridadUI.Encolar({
				clave = "EventoInicio", prioridad = 2,
				vale = function() -- si el evento se acaba mientras esperabas, ya no se anuncia
					return ReplicatedStorage:GetAttribute("Evento") == m.id and (ReplicatedStorage:GetAttribute("EventoFin") or math.huge) - now() > 12
				end,
				mostrar = function(seguir)
					task.spawn(inicioMundo, m.id)
					return announce(m.id, seguir)
				end,
			})
			if typeof(m.fin) == "number" then
				task.delay(math.max(0, m.fin - now() - 10), ultimosSegundos, m.id)
			end
		elseif m.tipo == "fin" then
			clearAmbient()
			local finEn = now()
			PrioridadUI.Quitar("EventoInicio")
			PrioridadUI.Encolar({
				clave = "EventoFin", prioridad = 1,
				vale = function()
					return now() - finEn < 30
				end,
				mostrar = function(seguir)
					return endToast(m.id, seguir, finEn)
				end,
			})
		end
	end)
end
-- Si entras con un evento en marcha: solo el ambiente
do
	local id = ReplicatedStorage:GetAttribute("Evento")
	if id and (ReplicatedStorage:GetAttribute("EventoFin") or 0) > now() then
		applyAmbient(id)
	end
end
ReplicatedStorage:GetAttributeChangedSignal("Evento"):Connect(function()
	if not ReplicatedStorage:GetAttribute("Evento") and amb.id then
		clearAmbient()
	end
end)
