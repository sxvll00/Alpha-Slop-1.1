-- LocalScript: StarterPlayer/StarterPlayerScripts/Tutorial  (v0.7)
-- Guía de los primeros pasos para quien entra por primera vez (datos: TutorialDone = false).
--   1. Ir a la Zona de Entrenamiento (una flecha de luz te lleva hasta allí)
--   2. Entrenar haciendo clic / tocando la pantalla (Config.Tutorial.TrainGoal veces)
--   3. Pulsar 🚀 LANZAR
--   4. Abrir 🐾 Mascotas y equipar la mascota que te ha salido
-- Al acabar, el servidor da Config.Tutorial.RewardCoins monedas (remote FinishTutorial). Se puede saltar.
-- Cada paso se completa solo, mirando los datos que manda el servidor: no hay que pulsar "Siguiente".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Formulas = require(ReplicatedStorage:WaitForChild("Formulas"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Efectos = require(script.Parent:WaitForChild("Efectos"))

local player = Players.LocalPlayer
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local state = nil
local finished = false

local STEPS = {
	{
		title = "🏋️ Ve a la Zona de Entrenamiento",
		sub = "Sigue la flecha de luz",
		target = function()
			return Config.Zones.Fuerza.center
		end,
		done = function(s)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			return (root and Formulas.ZoneAt(root.Position) ~= nil) or (s.Fuerza + s.Agilidad + s.Dureza) > 0
		end,
	},
	{
		title = touch and "👆 Toca la pantalla para entrenar" or "🖱️ Haz clic para entrenar",
		sub = "Más Fuerza = lanzas más alto",
		progress = function(s)
			return math.min(s.Fuerza + s.Agilidad + s.Dureza, Config.Tutorial.TrainGoal), Config.Tutorial.TrainGoal
		end,
		done = function(s)
			return (s.Fuerza + s.Agilidad + s.Dureza) >= Config.Tutorial.TrainGoal
		end,
	},
	{
		title = "🚀 ¡Pulsa LANZAR!",
		sub = touch and "El botón grande de abajo" or "El botón grande de abajo o la tecla F",
		done = function(s)
			return (s.TotalThrows or 0) > 0
		end,
	},
	{
		title = "🐾 Abre Mascotas y equipa tu mascota",
		sub = "Las mascotas equipadas te hacen entrenar más rápido",
		done = function(s)
			return #s.Equipped > 0
		end,
	},
}

-- =====================================================================
-- PANEL DE LA GUÍA (arriba, debajo de la barra de objetivo)
-- =====================================================================
local gui = Instance.new("ScreenGui")
gui.Name = "Tutorial"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0)
panel.Position = UDim2.new(0.5, 0, 0, 56)
panel.Size = UDim2.fromOffset(440, 74)
panel.BackgroundColor3 = Color3.fromRGB(22, 24, 46)
panel.BackgroundTransparency = 0.1
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 16)
local panelStroke = Instance.new("UIStroke", panel)
panelStroke.Color = Color3.fromRGB(255, 204, 51)
panelStroke.Thickness = 3
local scale = Instance.new("UIScale", panel)

local function label(props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.TextXAlignment = Enum.TextXAlignment.Left
	for k, v in pairs(props) do
		l[k] = v
	end
	l.Parent = panel
	return l
end
local stepText = label({ Size = UDim2.fromOffset(60, 16), Position = UDim2.fromOffset(14, 6), Font = Enum.Font.GothamBold,
	TextColor3 = Color3.fromRGB(255, 204, 51) })
local titleText = label({ Size = UDim2.new(1, -120, 0, 28), Position = UDim2.fromOffset(14, 22) })
local subText = label({ Size = UDim2.new(1, -120, 0, 16), Position = UDim2.fromOffset(14, 52), Font = Enum.Font.GothamBold,
	TextColor3 = Color3.fromRGB(170, 175, 210) })
local skipBtn = Instance.new("TextButton")
skipBtn.Text = "Saltar"
skipBtn.Font = Enum.Font.GothamBold
skipBtn.TextScaled = true
skipBtn.TextColor3 = Color3.new(1, 1, 1)
skipBtn.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
skipBtn.AnchorPoint = Vector2.new(1, 0.5)
skipBtn.Position = UDim2.new(1, -12, 0.5, 0)
skipBtn.Size = UDim2.fromOffset(88, 40)
skipBtn.Parent = panel
Instance.new("UICorner", skipBtn).CornerRadius = UDim.new(0, 12)
local skipPad = Instance.new("UIPadding", skipBtn)
skipPad.PaddingTop = UDim.new(0, 8)
skipPad.PaddingBottom = UDim.new(0, 8)

local function updateScale()
	local cam = workspace.CurrentCamera
	if cam then
		local size = cam.ViewportSize
		scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720), touch and 0.62 or 0.55, 1.25)
	end
end

-- =====================================================================
-- FLECHA DE LUZ (Beam del personaje al objetivo) + marcador "¡Aquí!"
-- =====================================================================
local marker = Instance.new("Part")
marker.Name = "TutorialObjetivo"
marker.Anchored = true
marker.CanCollide = false
marker.CanQuery = false
marker.CanTouch = false
marker.Transparency = 1
marker.Size = Vector3.new(1, 1, 1)
local markerAtt = Instance.new("Attachment", marker)
local billboard = Instance.new("BillboardGui")
billboard.Size = UDim2.fromOffset(140, 60)
billboard.StudsOffset = Vector3.new(0, 6, 0)
billboard.AlwaysOnTop = true
billboard.Parent = marker
local here = Instance.new("TextLabel")
here.Size = UDim2.fromScale(1, 1)
here.BackgroundTransparency = 1
here.Text = "⬇️ ¡Aquí!"
here.Font = Enum.Font.FredokaOne
here.TextScaled = true
here.TextColor3 = Color3.fromRGB(255, 220, 60)
here.TextStrokeTransparency = 0
here.Parent = billboard

local beam = Instance.new("Beam")
beam.Attachment1 = markerAtt
beam.Color = ColorSequence.new(Color3.fromRGB(255, 220, 60))
beam.LightEmission = 1
beam.FaceCamera = true
beam.Width0 = 1.2
beam.Width1 = 1.2
beam.Segments = 20
beam.CurveSize0 = 0
beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0.2),
	NumberSequenceKeypoint.new(1, 0.6) })

local function setTarget(pos)
	if not pos then
		marker.Parent = nil
		beam.Parent = nil
		return
	end
	marker.Position = Vector3.new(pos.X, 2, pos.Z)
	marker.Parent = workspace
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local att = root:FindFirstChild("TutorialAtt") or Instance.new("Attachment")
		att.Name = "TutorialAtt"
		att.Parent = root
		beam.Attachment0 = att
		beam.Parent = marker
	end
end

-- =====================================================================
-- LÓGICA
-- =====================================================================
local currentStep = 0

local function finish(skipped)
	if finished then
		return
	end
	finished = true
	gui.Enabled = false
	setTarget(nil)
	local ok, result = pcall(function()
		return Remotes:WaitForChild("FinishTutorial"):InvokeServer()
	end)
	if not skipped and ok and result and result.ok then
		Efectos.Sound("Record", 1, 0.8)
		Efectos.Confetti(80)
		Efectos.Banner("🎉 ¡GUÍA COMPLETADA!", result.coins > 0 and ("+" .. Formulas.Abbrev(result.coins) .. " monedas") or "",
			Color3.fromRGB(255, 204, 51), { hold = 2 })
		task.delay(3, function()
			local nextBiome = Config.Biomes[2]
			if nextBiome then
				Efectos.Banner("🎯 SIGUIENTE OBJETIVO", string.format("Lanza a %s m para abrir el %s %s", Formulas.Abbrev(nextBiome.unlock),
					nextBiome.icon, nextBiome.id), Color3.fromRGB(60, 200, 255), { hold = 2.5, y = 0.24 })
			end
		end)
	end
end

skipBtn.Activated:Connect(function()
	finish(true)
end)

local function refresh()
	if finished or not state then
		return
	end
	if state.TutorialDone then
		finished = true
		gui.Enabled = false
		setTarget(nil)
		return
	end
	-- Primer paso que aún no está hecho
	local step = nil
	for i, s in ipairs(STEPS) do
		if not s.done(state) then
			step = i
			break
		end
	end
	if not step then
		finish(false)
		return
	end
	gui.Enabled = not Lighting:GetAttribute("Cinematica")
	local def = STEPS[step]
	if step ~= currentStep then
		if currentStep > 0 then
			Efectos.Sound("Listo", 1.2, 1)
			Efectos.Punch(titleText, 1.15, 0.3)
		end
		currentStep = step
	end
	stepText.Text = string.format("PASO %d/%d", step, #STEPS)
	local title = def.title
	if def.progress then
		local cur, goal = def.progress(state)
		title = string.format("%s  (%d/%d)", title, math.floor(cur), goal)
	end
	titleText.Text = title
	subText.Text = def.sub
	setTarget(def.target and def.target() or nil)
end

Remotes:WaitForChild("DataUpdated").OnClientEvent:Connect(function(snap)
	if snap then
		state = snap
		refresh()
	end
end)

-- El paso 1 depende de dónde estás, no de los datos: lo miramos cada medio segundo
task.spawn(function()
	while not finished do
		refresh()
		task.wait(0.5)
	end
	setTarget(nil)
end)

player.CharacterAdded:Connect(function()
	task.wait(1)
	refresh() -- vuelve a enganchar la flecha al personaje nuevo
end)

while not workspace.CurrentCamera do
	task.wait()
end
updateScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
state = Remotes:WaitForChild("GetData"):InvokeServer()
refresh()
