-- ModuleScript: StarterPlayer/StarterPlayerScripts/Efectos  (hijo al lado de ClientUI)
-- "Jugo" visual y sonoro para que cada recompensa se sienta. Todo en el cliente, sin red.
--   Efectos.Sound(key, pitch, volume)   sonidos de Config.Sonidos
--   Efectos.Punch(guiObject, amount)     rebote de tamaño (UIScale propio "Punch")
--   Efectos.FlyCoins(from, target, n)    monedas que vuelan en arco hasta el contador
--   Efectos.Shake(trauma)                temblor de cámara por "trauma" (se suma y se va apagando)
--   Efectos.Flash(color, alpha, time)    destello de pantalla
--   Efectos.Confetti(n, rainbow)         confeti que cae desde arriba
--   Efectos.Banner(title, sub, color, o) cartel grande que entra de golpe (en cola, no se pisan)
--   Efectos.Rarity(rarityKey, petName)   paquete según rareza: Épico < Legendario < Mítico < Secreto
--   Efectos.Combo(n, pos)                "¡COMBO xN!" al entrenar seguido
--   Efectos.Announce(data)               anuncio de otro jugador (Mítico/Secreto) + mensaje en el chat
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Efectos = {}
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local WHITE = Color3.new(1, 1, 1)
local OUTLINE = Color3.fromRGB(10, 10, 25)
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 80, 255)),
})
local CONFETTI = {
	Color3.fromRGB(255, 90, 122), Color3.fromRGB(255, 196, 60), Color3.fromRGB(94, 224, 122),
	Color3.fromRGB(75, 184, 255), Color3.fromRGB(157, 107, 255), Color3.fromRGB(255, 255, 255),
}

Efectos.Enabled = true -- ClientUI lo pone a false con "Efectos: bajos" en Ajustes (menos partículas y sin temblor)
Efectos.Low = false

local layer = Instance.new("ScreenGui")
layer.Name = "Efectos"
layer.IgnoreGuiInset = true
layer.ResetOnSpawn = false
layer.DisplayOrder = 40
layer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
layer.Parent = player:WaitForChild("PlayerGui")

local function make(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function tween(inst, t, props, style, dir)
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function label(props, parent)
	local l = make("TextLabel", { BackgroundTransparency = 1, Font = FONT, TextColor3 = WHITE, TextScaled = true,
		TextStrokeTransparency = 0, TextStrokeColor3 = OUTLINE }, parent)
	for k, v in pairs(props) do
		l[k] = v
	end
	return l
end

-- ===================== SONIDO =====================
local soundCache = {}
function Efectos.Sound(key, pitch, volume)
	local def = Config.Sonidos and Config.Sonidos[key]
	if not def or not def.id or def.id == "" then
		return
	end
	if SoundService:GetAttribute("SonidosOn") == false then
		return -- Ajustes ⚙️: efectos de sonido apagados (v0.7)
	end
	local s = soundCache[key]
	if not s then
		s = make("Sound", { SoundId = def.id, Volume = def.vol or 0.5 }, SoundService)
		soundCache[key] = s
	end
	local c = s:Clone()
	c.PlaybackSpeed = (pitch or 1) * (def.speed or 1)
	c.Volume = (volume or 1) * (def.vol or 0.5)
	c.Parent = SoundService
	c:Play()
	-- v0.7: antes se borraba a los 1,5 s si el audio aún no había cargado (TimeLength = 0) y se cortaba.
	-- Ahora se borra al acabar, con un tope de seguridad.
	c.Ended:Once(function()
		c:Destroy()
	end)
	task.delay(math.max(8, c.TimeLength / math.max(c.PlaybackSpeed, 0.1) + 1), function()
		if c.Parent then
			c:Destroy()
		end
	end)
end

-- ===================== REBOTE =====================
function Efectos.Punch(obj, amount, t)
	if not obj or not obj.Parent then
		return
	end
	local sc = obj:FindFirstChild("Punch")
	if not sc then
		if obj:FindFirstChildOfClass("UIScale") then
			return -- ya tiene un UIScale (de escalado de pantalla): no lo pisamos
		end
		sc = make("UIScale", { Name = "Punch" }, obj)
	end
	sc.Scale = amount or 1.18
	tween(sc, t or 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Centro de un GuiObject en coordenadas de pantalla completa (las que usa esta capa)
function Efectos.ScreenPos(obj)
	local inset = game:GetService("GuiService"):GetGuiInset()
	return obj.AbsolutePosition + obj.AbsoluteSize / 2 + inset
end

-- ===================== MONEDAS QUE VUELAN =====================
-- from: Vector2 (píxeles de pantalla). target: GuiObject (el contador). onArrive: se llama en cada moneda.
function Efectos.FlyCoins(from, target, n, onArrive)
	if not target or not target.Parent then
		return
	end
	n = math.clamp(n or 6, 1, Efectos.Low and 5 or 14)
	local inset = game:GetService("GuiService"):GetGuiInset()
	for i = 1, n do
		task.delay((i - 1) * 0.045, function()
			local dest = target.AbsolutePosition + target.AbsoluteSize / 2 + inset
			local size = math.random(26, 34)
			local coin = label({ Text = "🪙", TextStrokeTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(size, size), Position = UDim2.fromOffset(from.X, from.Y), ZIndex = 20 }, layer)
			-- Primero salta hacia fuera, luego vuela en curva al contador
			local spread = Vector2.new(math.random(-90, 90), math.random(-110, -30))
			local p0, p1 = from, from + spread
			local ctrl = Vector2.new((p1.X + dest.X) / 2 + math.random(-60, 60), math.min(p1.Y, dest.Y) - 80)
			local t0 = os.clock()
			local burst, fly = 0.16, 0.5 + math.random() * 0.15
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local t = os.clock() - t0
				local pos
				if t < burst then
					local a = t / burst
					pos = p0:Lerp(p1, 1 - (1 - a) ^ 2)
				else
					local a = math.clamp((t - burst) / fly, 0, 1)
					a = a * a
					local q0 = p1:Lerp(ctrl, a)
					local q1 = ctrl:Lerp(dest, a)
					pos = q0:Lerp(q1, a)
					coin.Rotation = a * 360
					coin.Size = UDim2.fromOffset(size * (1 - a * 0.4), size * (1 - a * 0.4))
					if a >= 1 then
						conn:Disconnect()
						coin:Destroy()
						Efectos.Punch(target, 1.12, 0.25)
						Efectos.Sound("Moneda", 1 + i * 0.04, 0.6)
						if onArrive then
							onArrive(i, n)
						end
						return
					end
				end
				coin.Position = UDim2.fromOffset(pos.X, pos.Y)
			end)
		end)
	end
end

-- ===================== TEMBLOR DE CÁMARA =====================
local trauma = 0
local seed = math.random() * 1000
function Efectos.Shake(amount)
	if Efectos.Low then
		return
	end
	trauma = math.clamp(trauma + amount, 0, 1)
end
RunService:BindToRenderStep("EfectosShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if trauma <= 0 then
		return
	end
	trauma = math.max(0, trauma - dt * 1.4)
	local k = trauma * trauma
	local t = os.clock() * 22
	local cam = workspace.CurrentCamera
	cam.CFrame = cam.CFrame * CFrame.Angles(
		math.rad(math.noise(seed, t) * 2.2 * k),
		math.rad(math.noise(seed + 10, t) * 2.2 * k),
		math.rad(math.noise(seed + 20, t) * 3 * k))
end)

-- ===================== DESTELLO =====================
function Efectos.Flash(color, alpha, t, rainbow)
	local f = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color or WHITE, BackgroundTransparency = alpha or 0.5,
		BorderSizePixel = 0, ZIndex = 1 }, layer)
	if rainbow then
		f.BackgroundColor3 = WHITE
		make("UIGradient", { Color = RAINBOW, Rotation = 30 }, f)
	end
	tween(f, t or 0.5, { BackgroundTransparency = 1 })
	task.delay((t or 0.5) + 0.05, function()
		f:Destroy()
	end)
end

-- Borde de pantalla que brilla (viñeta de color)
function Efectos.EdgeGlow(color, t)
	local holder = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, layer)
	local parts = {
		{ UDim2.new(1, 0, 0, 90), UDim2.new(0, 0, 0, 0), 90 },
		{ UDim2.new(1, 0, 0, 90), UDim2.new(0, 0, 1, -90), 270 },
		{ UDim2.new(0, 90, 1, 0), UDim2.new(0, 0, 0, 0), 0 },
		{ UDim2.new(0, 90, 1, 0), UDim2.new(1, -90, 0, 0), 180 },
	}
	for _, p in ipairs(parts) do
		local f = make("Frame", { Size = p[1], Position = p[2], BackgroundColor3 = color, BorderSizePixel = 0, BackgroundTransparency = 0.2 }, holder)
		make("UIGradient", { Rotation = p[3], Transparency = NumberSequence.new(0, 1) }, f)
		tween(f, t or 1.2, { BackgroundTransparency = 1 })
	end
	task.delay((t or 1.2) + 0.1, function()
		holder:Destroy()
	end)
end

-- ===================== CONFETI =====================
function Efectos.Confetti(n, rainbow)
	if Efectos.Low then
		n = math.floor(n / 4)
	end
	for _ = 1, n do
		local c = CONFETTI[math.random(#CONFETTI)]
		local w = math.random(8, 15)
		local x = math.random()
		local f = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, 0, -20),
			Size = UDim2.fromOffset(w, w * 0.55), BackgroundColor3 = c, BorderSizePixel = 0,
			Rotation = math.random(0, 360), ZIndex = 30 }, layer)
		local t = 1.6 + math.random() * 1.4
		local delayT = math.random() * 0.5
		task.delay(delayT, function()
			tween(f, t, { Position = UDim2.new(x + (math.random() - 0.5) * 0.25, 0, 1.05, 0),
				Rotation = f.Rotation + math.random(-540, 540) }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		end)
		task.delay(delayT + t, function()
			f:Destroy()
		end)
	end
end

-- ===================== CARTEL GRANDE =====================
local bannerQueue = {}
local bannerBusy = false
local function playBanner(b)
	local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, b.y or 0.3),
		Size = UDim2.fromScale(0.8, 0.16), BackgroundTransparency = 1, ZIndex = 35 }, layer)
	make("UISizeConstraint", { MaxSize = Vector2.new(900, 150) }, holder)
	-- Rayos detrás
	local rays
	if b.rays then
		rays = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.6, 3.2), BackgroundTransparency = 1, ZIndex = 34 }, holder)
		make("UIAspectRatioConstraint", { AspectRatio = 1 }, rays)
		for i = 0, 11 do
			local r = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.05, 1),
				Rotation = i * 15, BackgroundColor3 = b.color, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 34 }, rays)
			tween(r, 0.3, { BackgroundTransparency = 0.7 })
		end
	end
	local title = label({ Text = b.title, Size = UDim2.fromScale(1, 0.62), TextColor3 = b.rainbow and WHITE or b.color, ZIndex = 36 }, holder)
	make("UIStroke", { Color = OUTLINE, Thickness = 4 }, title)
	if b.rainbow then
		make("UIGradient", { Color = RAINBOW }, title)
	end
	local sub
	if b.sub and b.sub ~= "" then
		sub = label({ Text = b.sub, Font = Enum.Font.GothamBold, Size = UDim2.fromScale(1, 0.3), Position = UDim2.fromScale(0, 0.66), ZIndex = 36 }, holder)
	end
	local sc = make("UIScale", { Scale = 2.4 }, holder)
	title.Rotation = math.random(-6, 6)
	tween(sc, 0.38, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(title, 0.5, { Rotation = 0 }, Enum.EasingStyle.Back)
	local t0 = os.clock()
	local hold = b.hold or 1.8
	while os.clock() - t0 < hold do
		local dt = RunService.RenderStepped:Wait()
		if rays then
			rays.Rotation += dt * 40
		end
		if b.rainbow then
			local g = title:FindFirstChildOfClass("UIGradient")
			g.Offset = Vector2.new(math.sin(os.clock() * 2) * 0.4, 0)
		end
	end
	tween(holder, 0.3, { Position = UDim2.fromScale(0.5, (b.y or 0.3) - 0.08) })
	tween(title, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
	local st = title:FindFirstChildOfClass("UIStroke")
	if st then tween(st, 0.3, { Transparency = 1 }) end
	if sub then tween(sub, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
	if rays then
		for _, r in ipairs(rays:GetChildren()) do
			tween(r, 0.3, { BackgroundTransparency = 1 })
		end
	end
	task.wait(0.32)
	holder:Destroy()
end

function Efectos.Banner(title, sub, color, o)
	o = o or {}
	table.insert(bannerQueue, { title = title, sub = sub, color = color or WHITE, rainbow = o.rainbow, rays = o.rays, hold = o.hold, y = o.y })
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		while #bannerQueue > 0 do
			local b = table.remove(bannerQueue, 1)
			pcall(playBanner, b)
		end
		bannerBusy = false
	end)
end

-- ===================== PAQUETE POR RAREZA =====================
-- Cuanto más rara, más fuerte: destello, temblor, borde de color, confeti, cartel y sonido.
function Efectos.Rarity(rarityKey, petName)
	local r = Config.Rarities[rarityKey]
	if not r then
		return
	end
	local tier, color = r.tier, r.color
	local secret = rarityKey == "Secreto"
	if tier <= 0 then
		Efectos.Sound("Comun", 1, 0.5)
		return
	elseif tier == 1 then
		Efectos.Sound("Raro", 1, 0.7)
		Efectos.EdgeGlow(color, 0.6)
		return
	elseif tier == 2 then
		Efectos.Sound("Epico", 1, 0.8)
		Efectos.EdgeGlow(color, 0.9)
		Efectos.Flash(color, 0.82, 0.35)
		Efectos.Shake(0.25)
		return
	end
	-- Legendario o mejor
	Efectos.Sound(secret and "Secreto" or tier >= 4 and "Mitico" or "Legendario", 1, 1)
	Efectos.Flash(secret and WHITE or color, tier >= 4 and 0.35 or 0.55, 0.6, secret)
	Efectos.EdgeGlow(secret and Color3.fromRGB(255, 60, 220) or color, 1.6)
	Efectos.Shake(tier >= 5 and 0.95 or tier >= 4 and 0.7 or 0.5)
	Efectos.Confetti(tier >= 5 and 160 or tier >= 4 and 100 or 50)
	local stars = tier >= 5 and "🌈" or tier >= 4 and "💥" or "✨"
	Efectos.Banner(stars .. " ¡" .. string.upper(r.label) .. "! " .. stars, petName, secret and WHITE or color,
		{ rainbow = secret, rays = true, hold = tier >= 4 and 2.4 or 1.8 })
end

-- ===================== COMBO DE ENTRENO =====================
function Efectos.Combo(n, pos, color)
	local l = label({ Text = "¡COMBO x" .. n .. "!", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(200, 40),
		Position = UDim2.fromOffset(pos.X, pos.Y), TextColor3 = color or Color3.fromRGB(255, 220, 80), ZIndex = 25,
		Rotation = math.random(-8, 8) }, layer)
	local sc = make("UIScale", { Scale = 0.4 }, l)
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	Efectos.Sound("Combo", 0.9 + math.min(n, 100) / 100, 0.5)
	task.delay(0.55, function()
		tween(l, 0.35, { Position = l.Position - UDim2.fromOffset(0, 40), TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(0.95, function()
		l:Destroy()
	end)
end

-- ===================== ANUNCIO DE OTRO JUGADOR =====================
-- data = { player, pet, rarity, chance, source }
function Efectos.Announce(data)
	local r = Config.Rarities[data.rarity]
	if not r then
		return
	end
	local mine = data.player == player.Name or data.player == player.DisplayName
	local chanceTxt = ""
	if data.chance and data.chance > 0 then
		local inv = 1 / data.chance
		chanceTxt = "  ·  1 entre " .. (inv >= 1000 and string.format("%d.%03d", math.floor(inv / 1000), math.floor(inv % 1000)) or tostring(math.floor(inv + 0.5)))
	end
	local hex = data.rarity == "Secreto" and "FF5AE0" or r.color:ToHex()
	-- Mensaje en el chat (si el juego usa TextChatService)
	pcall(function()
		local ch = TextChatService:FindFirstChild("TextChannels") and TextChatService.TextChannels:FindFirstChild("RBXGeneral")
		if ch then
			ch:DisplaySystemMessage(string.format("<font color='#%s'><b>📣 %s ha conseguido %s (%s)%s</b></font>",
				hex, data.player, data.pet, r.label, chanceTxt))
		end
	end)
	if mine then
		return -- el tuyo ya tiene su propia celebración
	end
	-- Cinta arriba con el anuncio
	local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), Size = UDim2.fromOffset(560, 46),
		BackgroundColor3 = Color3.fromRGB(22, 24, 46), BackgroundTransparency = 0.1, ZIndex = 32 }, layer)
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, bar)
	make("UIStroke", { Color = r.color, Thickness = 3 }, bar)
	label({ Text = string.format("📣 <font color='#%s'>%s</font> ha conseguido <font color='#%s'>%s</font>%s", "FFFFFF", data.player, hex, data.pet, chanceTxt),
		RichText = true, Size = UDim2.new(1, -24, 0.7, 0), Position = UDim2.new(0, 12, 0.15, 0), ZIndex = 33 }, bar)
	Efectos.Sound("Anuncio", 1, 0.6)
	tween(bar, 0.4, { Position = UDim2.new(0.5, 0, 0, 112) }, Enum.EasingStyle.Back)
	task.delay(5, function()
		tween(bar, 0.3, { Position = UDim2.new(0.5, 0, 0, -60) })
		task.wait(0.35)
		bar:Destroy()
	end)
end

return Efectos
