-- LocalScript: StarterPlayerScripts/EmotesCliente
-- VFX 2.0 · Fase 5: menú de emotes (animaciones de Blender del módulo AnimJugador) y comandos /e <nombre>.
-- El emote se corta al moverte o saltar. No funciona montado ni durante las cinemáticas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Anim = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("AnimJugador"))
local player = Players.LocalPlayer

local ORO = Color3.fromRGB(255, 205, 60)
local MORADO = Color3.fromRGB(40, 18, 70)

local function tween(o, t, p, s, d)
	local tw = TweenService:Create(o, TweenInfo.new(t, s or Enum.EasingStyle.Quad, d or Enum.EasingDirection.Out), p)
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

local function humanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local enEmote = false
local function puede(hum)
	return hum and hum.Health > 0 and not hum.Sit and not hum.PlatformStand and not Lighting:GetAttribute("Cinematica")
end

local vigilancia
local function hacer(nombre)
	local hum = humanoid()
	if not puede(hum) then
		return false
	end
	local tr = Anim.Reproducir(hum, nombre, { fade = 0.15 })
	if not tr then
		return false
	end
	enEmote = true
	if vigilancia then
		vigilancia:Disconnect()
	end
	local t0 = os.clock()
	-- se corta al andar o saltar (con un margen para no cortarlo al pulsar el botón)
	vigilancia = RunService.Heartbeat:Connect(function()
		if os.clock() - t0 < 0.25 then
			return
		end
		if not tr.IsPlaying or not hum.Parent or hum.MoveDirection.Magnitude > 0.1 or hum.Jump or not puede(hum) then
			Anim.Detener(hum, 0.2)
			enEmote = false
			vigilancia:Disconnect()
			vigilancia = nil
		end
	end)
	return true
end

-- ---------------- interfaz ----------------
local gui = make("ScreenGui", { Name = "EmotesSLOP", ResetOnSpawn = false, DisplayOrder = 8 }, player:WaitForChild("PlayerGui"))
local boton = make("TextButton", { Name = "BotonEmotes", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -170),
	Size = UDim2.fromOffset(58, 58), BackgroundColor3 = MORADO, Text = "💃", TextScaled = true, Font = Enum.Font.FredokaOne,
	AutoButtonColor = true }, gui)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, boton)
make("UIStroke", { Color = ORO, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, boton)
make("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9), PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, boton)
local etiqueta = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 10), Size = UDim2.fromOffset(80, 18),
	BackgroundTransparency = 1, Text = "EMOTES", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.FredokaOne, TextScaled = true }, boton)
make("UIStroke", { Color = MORADO, Thickness = 2 }, etiqueta)

local panel = make("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 84, 1, -150),
	Size = UDim2.fromOffset(300, 160), BackgroundColor3 = MORADO, BackgroundTransparency = 0.08, Visible = false }, gui)
make("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
make("UIStroke", { Color = ORO, Thickness = 3 }, panel)
make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, panel)
make("UIGridLayout", { CellSize = UDim2.fromOffset(64, 64), CellPadding = UDim2.fromOffset(8, 12), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
local escala = make("UIScale", { Scale = 1 }, panel)
require(game:GetService("ReplicatedStorage"):WaitForChild("PrioridadUI")).Vigilar("Emotes", panel)

for i, e in ipairs(Anim.EMOTES) do
	local b = make("TextButton", { Name = e.nombre, LayoutOrder = i, BackgroundColor3 = Color3.fromRGB(70, 35, 120), Text = "",
		AutoButtonColor = true }, panel)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, b)
	local st = make("UIStroke", { Color = Color3.fromRGB(160, 110, 255), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	make("TextLabel", { Size = UDim2.new(1, 0, 0.62, 0), Position = UDim2.fromScale(0, 0.02), BackgroundTransparency = 1, Text = e.icono,
		TextScaled = true, Font = Enum.Font.FredokaOne }, b)
	local tl = make("TextLabel", { Size = UDim2.new(1, -4, 0.3, 0), Position = UDim2.new(0, 2, 0.66, 0), BackgroundTransparency = 1, Text = e.texto,
		TextScaled = true, Font = Enum.Font.FredokaOne, TextColor3 = Color3.new(1, 1, 1) }, b)
	b.MouseButton1Click:Connect(function()
		if hacer(e.nombre) then
			tween(st, 0.1, { Color = ORO, Thickness = 3 })
			task.delay(0.35, function()
				tween(st, 0.3, { Color = Color3.fromRGB(160, 110, 255), Thickness = 2 })
			end)
			panel.Visible = false
		end
	end)
	if not Anim.Disponible(e.nombre) then
		b.Visible = false
	end
end

local function abrir(v)
	panel.Visible = v
	if v then
		escala.Scale = 0.6
		tween(escala, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end
boton.MouseButton1Click:Connect(function()
	abrir(not panel.Visible)
end)

-- Remodelación F3/F5: el menú agrupado y el escenario de emotes de la plaza abren este mismo panel
local okMenu, Menu = pcall(function()
	return require(ReplicatedStorage:WaitForChild("SlopUI", 15):WaitForChild("Menu", 5))
end)
if okMenu and Menu then
	Menu.Registrar("Emotes", function()
		abrir(not panel.Visible)
	end)
	if Menu.AGRUPADO then
		Menu.Retirar(boton)
		-- sin el botón redondo, el panel sale encima del menú agrupado (abajo a la izquierda)
		panel.Position = UDim2.new(0, 14, 1, -96)
	end
end
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("AbreEmotes") then
		abrir(true)
	end
end)

-- si no hay ninguna animación disponible (juego publicado sin IDs), el botón no se muestra
local alguna = false
for _, e in ipairs(Anim.EMOTES) do
	if Anim.Disponible(e.nombre) then
		alguna = true
	end
end
gui.Enabled = alguna

-- oculto durante cinemáticas y carreras
local function refrescar()
	local ocultar = Lighting:GetAttribute("Cinematica") == true
	if not (okMenu and Menu and Menu.AGRUPADO) then
		boton.Visible = not ocultar
	end
	if ocultar then
		panel.Visible = false
	end
end
Lighting:GetAttributeChangedSignal("Cinematica"):Connect(refrescar)
refrescar()

-- comandos de chat: /e baile, /e saludo...
local porTexto = {}
for _, e in ipairs(Anim.EMOTES) do
	porTexto[string.lower(e.nombre)] = e.nombre
	porTexto[string.lower(e.texto)] = e.nombre
end
porTexto["emoción"] = "Emocion"
porTexto["derrota"] = "Derrota"
player.Chatted:Connect(function(msg)
	local cmd = string.match(string.lower(msg), "^/e%s+(%S+)")
	if cmd and porTexto[cmd] then
		hacer(porTexto[cmd])
	end
end)
