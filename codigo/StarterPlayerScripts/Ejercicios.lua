-- LocalScript: StarterPlayer/StarterPlayerScripts/Ejercicios
-- Animaciones de cada ejercicio moviendo el ESQUELETO del personaje (articulaciones R15: cintura, cuello,
-- hombros, codos, muñecas, caderas, rodillas y tobillos) por código en cada fotograma.
--   · Cada aparato tiene su movimiento propio (atributo "Ejercicio" del aparato, ver MapBuilder).
--   · Se anima a TODOS los jugadores que están en un aparato (no solo a ti): el servidor replica el
--     atributo "Activity" (qué aparato usa) y "Reps" (cuenta de repeticiones).
--   · También anima las máquinas (barra, neumático, tronco...), al Maestro (personaje con esqueleto propio),
--     el aura del color de la stat y las chispas de cada repetición.
-- No usa animaciones subidas a Roblox: todo es procedural, así funciona sin IDs y en cualquier juego.
-- Requiere avatares R15 (los de por defecto). Con R6 el personaje se queda quieto en el aparato.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local rad, sin, cos, abs, max, min, clamp = math.rad, math.sin, math.cos, math.abs, math.max, math.min, math.clamp
local TAU = math.pi * 2

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local STAT_COLOR = { Fuerza = rgb(255, 110, 70), Agilidad = rgb(40, 220, 170), Dureza = rgb(160, 110, 255) }

-- =====================================================================
-- ESQUELETO: articulaciones R15
-- =====================================================================
local JOINTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	LeftShoulder = "LeftUpperArm", RightShoulder = "RightUpperArm",
	LeftElbow = "LeftLowerArm", RightElbow = "RightLowerArm",
	LeftWrist = "LeftHand", RightWrist = "RightHand",
	LeftHip = "LeftUpperLeg", RightHip = "RightUpperLeg",
	LeftKnee = "LeftLowerLeg", RightKnee = "RightLowerLeg",
	LeftAnkle = "LeftFoot", RightAnkle = "RightFoot",
}

local function getMotors(char)
	local motors = {}
	for joint, partName in pairs(JOINTS) do
		local p = char:FindFirstChild(partName)
		local m = p and p:FindFirstChild(joint)
		-- Avatares clásicos: Motor6D. Avatares con la mejora de articulaciones de Roblox (2024+): AnimationConstraint.
		-- Los dos tienen la propiedad Transform, así que se animan igual.
		if m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) then
			motors[joint] = m
		end
	end
	return motors
end

-- Una "pose" es una tabla: articulación -> { x, y, z } en grados (y "RootPos" = desplazamiento del cuerpo).
--   x = flexión hacia delante (hombro/cadera: levantar hacia delante; codo: doblar; rodilla: negativo = doblar)
--   z = separar hacia fuera (positivo en el lado derecho; el lado izquierdo se refleja solo)
local function newPose()
	return { RootPos = Vector3.zero }
end

-- Pone el lado derecho y refleja el izquierdo (y, z cambian de signo)
local function sym(pose, part, x, y, z)
	pose["Right" .. part] = { x, y or 0, z or 0 }
	pose["Left" .. part] = { x, -(y or 0), -(z or 0) }
end

local function set(pose, joint, x, y, z)
	pose[joint] = { x, y or 0, z or 0 }
end

-- Mezcla dos poses (a -> b con factor k)
local function blend(a, b, k)
	local out = newPose()
	for joint, va in pairs(a) do
		if joint ~= "RootPos" then
			local vb = b[joint] or { 0, 0, 0 }
			out[joint] = { va[1] + (vb[1] - va[1]) * k, va[2] + (vb[2] - va[2]) * k, va[3] + (vb[3] - va[3]) * k }
		end
	end
	for joint, vb in pairs(b) do
		if joint ~= "RootPos" and not out[joint] then
			out[joint] = { vb[1] * k, vb[2] * k, vb[3] * k }
		end
	end
	out.RootPos = a.RootPos:Lerp(b.RootPos, k)
	return out
end

local function applyPose(motors, pose)
	for joint, motor in pairs(motors) do
		local v = pose[joint]
		local cf
		if typeof(v) == "CFrame" then
			cf = v -- calculado por la IK
		else
			cf = v and CFrame.Angles(rad(v[1]), rad(v[2]), rad(v[3])) or CFrame.identity
		end
		if joint == "Root" then
			cf = CFrame.new(pose.RootPos) * cf
		end
		motor.Transform = cf
	end
end

local function resetPose(motors)
	for _, motor in pairs(motors) do
		motor.Transform = CFrame.identity
	end
end


-- =====================================================================
-- CINEMÁTICA INVERSA (IK) de 2 huesos: brazo (hombro-codo-mano) y pierna (cadera-rodilla-tobillo)
-- Le dices DÓNDE tiene que estar la mano o el pie y calcula cómo doblar hombro/codo o cadera/rodilla.
-- Así las manos agarran de verdad la barra / el neumático y los pies pisan el suelo sin atravesarlo.
-- =====================================================================
-- Desfases de una articulación: Motor6D usa C0/C1; AnimationConstraint usa sus dos Attachments
local function jointInfo(m)
	if m:IsA("Motor6D") then
		return { c0 = m.C0, c1 = m.C1 }
	end
	return { c0 = m.Attachment0.CFrame, c1 = m.Attachment1.CFrame }
end

-- Cinemática directa: CFrame del hijo a partir del padre y la rotación de la articulación
local function child(parentCF, info, T)
	return parentCF * info.c0 * T * info.c1:Inverse()
end

-- Datos del esqueleto de un personaje (longitudes de brazos y piernas)
local function rigInfo(char, motors)
	local info = { hrp = char:FindFirstChild("HumanoidRootPart"), j = {} }
	for name, m in pairs(motors) do
		info.j[name] = jointInfo(m)
	end
	local j = info.j
	local function len(a, b)
		return (a - b).Magnitude
	end
	if j.RightShoulder and j.RightElbow and j.RightWrist then
		info.arm1 = len(j.RightShoulder.c1.Position, j.RightElbow.c0.Position)
		info.arm2 = len(j.RightElbow.c1.Position, j.RightWrist.c0.Position) + j.RightWrist.c1.Position.Magnitude * 0.8
	end
	if j.RightHip and j.RightKnee and j.RightAnkle then
		info.leg1 = len(j.RightHip.c1.Position, j.RightKnee.c0.Position)
		info.leg2 = len(j.RightKnee.c1.Position, j.RightAnkle.c0.Position)
	end
	return info
end

local function toCF(v)
	if typeof(v) == "CFrame" then
		return v
	end
	return v and CFrame.Angles(rad(v[1]), rad(v[2]), rad(v[3])) or CFrame.identity
end

-- Posición del torso inferior / superior con la pose actual
local function torsoFrames(rig, pose)
	local rootT = CFrame.new(pose.RootPos) * toCF(pose.Root)
	local lower = child(rig.hrp.CFrame, rig.j.Root, rootT)
	local upper = child(lower, rig.j.Waist, toCF(pose.Waist))
	return lower, upper
end

-- Resuelve 2 huesos. J = CFrame (mundo) de la 1ª articulación; target = punto (mundo) a alcanzar;
-- pole = dirección (mundo) hacia donde apunta el codo/rodilla. Devuelve las 2 rotaciones (Transform).
local function solve2(J, target, L1, L2, pole)
	local t = J:PointToObjectSpace(target)
	local d = clamp(t.Magnitude, 0.05, (L1 + L2) * 0.999)
	local u = t.Magnitude > 1e-4 and t.Unit or Vector3.new(0, -1, 0)
	local p = J:VectorToObjectSpace(pole)
	local n = u:Cross(p)
	if n.Magnitude < 1e-3 then
		n = u:Cross(Vector3.xAxis)
		if n.Magnitude < 1e-3 then
			n = u:Cross(Vector3.zAxis)
		end
	end
	n = n.Unit
	local w = n:Cross(u).Unit -- dentro del plano, hacia el polo
	local a = math.acos(clamp((L1 * L1 + d * d - L2 * L2) / (2 * L1 * d), -1, 1))
	local v = u * cos(a) + w * sin(a) -- dirección del 1er hueso
	local e = v * L1
	local f = (u * d - e)
	f = f.Magnitude > 1e-4 and f.Unit or v
	-- 1ª articulación: el hueso (que en reposo apunta a -Y) pasa a apuntar a v; eje de bisagra = n
	local yAxis = -v
	local xAxis = n
	local zAxis = xAxis:Cross(yAxis)
	local R = CFrame.fromMatrix(Vector3.zero, xAxis, yAxis, zAxis)
	-- 2ª articulación: giro en X para que el 2º hueso apunte a f
	local fl = R:VectorToObjectSpace(f)
	local theta = math.atan2(-fl.Z, -fl.Y)
	return R, CFrame.Angles(theta, 0, 0)
end

-- Brazo: pone en la pose las rotaciones de hombro y codo para llevar la mano a target
local function armIK(rig, pose, upper, side, target, pole)
	local S = side == 1 and "Right" or "Left"
	local sh = rig.j[S .. "Shoulder"]
	if not (sh and rig.arm1) then
		return
	end
	local J = upper * sh.c0
	local Ts, Te = solve2(J, target, rig.arm1, rig.arm2, pole)
	pose[S .. "Shoulder"] = Ts
	pose[S .. "Elbow"] = Te
end

-- Pierna: rotaciones de cadera y rodilla para poner el tobillo en target, y el pie plano (flatRot)
local function legIK(rig, pose, lower, side, target, pole, flatRot)
	local S = side == 1 and "Right" or "Left"
	local hip, knee, ankle = rig.j[S .. "Hip"], rig.j[S .. "Knee"], rig.j[S .. "Ankle"]
	if not (hip and knee and ankle and rig.leg1) then
		return
	end
	local J = lower * hip.c0
	local Th, Tk = solve2(J, target, rig.leg1, rig.leg2, pole)
	pose[S .. "Hip"] = Th
	pose[S .. "Knee"] = Tk
	if flatRot then
		local upperLeg = child(lower, hip, Th)
		local lowerLeg = child(upperLeg, knee, Tk)
		local ankleFrame = lowerLeg * ankle.c0
		pose[S .. "Ankle"] = ankleFrame.Rotation:Inverse() * flatRot
	end
end

-- Altura del suelo bajo un punto (ignora a los personajes)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(p, fromY)
	local r = workspace:Raycast(Vector3.new(p.X, fromY or (p.Y + 2), p.Z), Vector3.new(0, -14, 0), rayParams)
	return r and r.Position.Y or (p.Y - 3)
end

-- Rotación "plana" (solo el giro horizontal) a partir de una dirección
local function flatFrom(dir)
	local d = Vector3.new(dir.X, 0, dir.Z)
	if d.Magnitude < 1e-3 then
		d = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(Vector3.zero, d.Unit)
end

-- Ajusta la altura del cuerpo (RootPos.Y) para que las caderas queden a hipY (mundo)
local function setHipHeight(rig, pose, side, hipY)
	local lower = torsoFrames(rig, pose)
	local hip = rig.j[(side == 1 and "Right" or "Left") .. "Hip"]
	if not hip then
		return
	end
	local cur = (lower * hip.c0).Position.Y
	pose.RootPos += Vector3.new(0, hipY - cur, 0)
end

-- Pies apoyados: coloca los dos tobillos sobre el suelo (raycast) en los puntos dados (mundo, sin Y)
-- y baja el cuerpo si hace falta para que las piernas lleguen (nunca flotan ni atraviesan el suelo).
local ANKLE_H = 0.32 -- altura del tobillo sobre la suela
local function plantFeet(rig, pose, feet, pole, flatRot, crouch)
	local lower = torsoFrames(rig, pose)
	local legLen = (rig.leg1 or 1) + (rig.leg2 or 1)
	-- altura máxima de cadera para que las piernas lleguen al suelo (95 % estiradas)
	local maxHip = math.huge
	local targets = {}
	for side, xz in pairs(feet) do
		local g = groundAt(xz, rig.hrp.Position.Y)
		targets[side] = Vector3.new(xz.X, g + ANKLE_H, xz.Z)
		maxHip = min(maxHip, g + ANKLE_H + legLen * 0.95)
	end
	local hip = rig.j.RightHip
	local cur = (lower * hip.c0).Position.Y
	local wanted = cur + (crouch or 0)
	if wanted > maxHip then
		pose.RootPos += Vector3.new(0, maxHip - cur, 0)
	else
		pose.RootPos += Vector3.new(0, crouch or 0, 0)
	end
	lower = torsoFrames(rig, pose)
	for side, target in pairs(targets) do
		legIK(rig, pose, lower, side, target, pole(side), flatRot)
	end
end

-- curva de una repetición: 0 -> 1 -> 0
local function bump(p)
	return sin(math.pi * clamp(p, 0, 1))
end

-- =====================================================================
-- POSES BASE
-- =====================================================================
-- Sentado con las piernas cruzadas (yoga / meditación)
local function crossLegged(pose)
	sym(pose, "Hip", 80, 35, 38)
	sym(pose, "Knee", -125)
	sym(pose, "Ankle", 20, 0, 10)
end

-- Guardia de pelea con los puños delante
local function guard(pose)
	sym(pose, "Shoulder", 55, 0, 12)
	sym(pose, "Elbow", 115)
	sym(pose, "Wrist", -10)
end

-- =====================================================================
-- EJERCICIOS: cada uno devuelve la pose para el instante t y la repetición en curso
--   st = estado del jugador: t (segundos en el aparato), rep (0..1 progreso), side (1/-1 alterna), speed
-- =====================================================================
local EX = {}

-- 💪 DOMINADAS: colgado de la barra; en cada repetición tiras hasta pasar la barbilla
EX.dominadas = {
	repTime = 0.55,
	pose = function(st)
		local k = bump(st.rep)
		local hang, top = newPose(), newPose()
		sym(hang, "Shoulder", 172, 0, 14)
		sym(hang, "Elbow", 5)
		sym(hang, "Hip", 12)
		sym(hang, "Knee", -55)
		set(hang, "Neck", 8)
		hang.RootPos = Vector3.new(0, 0, 0)
		sym(top, "Shoulder", 70, 0, 30)
		sym(top, "Elbow", 130)
		sym(top, "Hip", 25)
		sym(top, "Knee", -70)
		set(top, "Neck", 15)
		top.RootPos = Vector3.new(0, 1.9, 0)
		local p = blend(hang, top, k)
		-- balanceo suave colgado
		p.Root = { 3 * sin(st.t * 1.6), 0, 0 }
		return p
	end,
}

-- 💪 PRESS DE BANCA: tumbado; la barra baja al pecho y sube
EX.press = {
	repTime = 0.6,
	pose = function(st)
		local k = bump(st.rep)
		local up, down = newPose(), newPose()
		sym(up, "Shoulder", 90, 0, 8)
		sym(up, "Elbow", 0)
		sym(down, "Shoulder", 45, 0, 55)
		sym(down, "Elbow", 105)
		for _, p in ipairs({ up, down }) do
			-- tumbado, "delante" es arriba: cadera poco flexionada y rodillas a 90º = pies apoyados en el suelo
			sym(p, "Hip", 18, 0, 26)
			sym(p, "Knee", -95)
			sym(p, "Ankle", 20)
		end
		return blend(up, down, k)
	end,
	props = function(model, st)
		local k = bump(st.rep)
		-- arriba = brazos casi estirados; abajo = barra cerca del pecho (las manos la siguen con IK)
		return { Barra = CFrame.new(0, 0.15 - 1.05 * k, 0) }
	end,
}

-- 💪 NEUMÁTICO: agacharse, agarrar y levantar el neumático con las piernas
EX.neumatico = {
	repTime = 0.8,
	pose = function(st)
		local p = st.rep
		local down = clamp(p / 0.45, 0, 1) -- primero bajas
		local drive = clamp((p - 0.45) / 0.55, 0, 1) -- luego empujas hacia arriba
		local k = sin(down * math.pi / 2) * (1 - drive)
		local stand, squat = newPose(), newPose()
		sym(stand, "Shoulder", 20 + 60 * drive * (1 - drive) * 4, 0, 8)
		sym(stand, "Elbow", 20)
		set(squat, "Waist", -35)
		sym(squat, "Hip", 75, 0, 15)
		sym(squat, "Knee", -95)
		sym(squat, "Ankle", 25)
		sym(squat, "Shoulder", 60, 0, 10)
		sym(squat, "Elbow", 10)
		set(squat, "Neck", 20)
		squat.RootPos = Vector3.new(0, -0.9, 0.2)
		return blend(stand, squat, k)
	end,
	props = function(model, st)
		local p = st.rep
		local lift = max(0, sin(math.pi * clamp((p - 0.4) / 0.6, 0, 1)))
		return { Neumatico = CFrame.new(0, 1.8 * lift, 0) * CFrame.Angles(0, 0, rad(-22 * lift)) }
	end,
}

-- ⚡ CINTA DE CORRER: carrera continua; cuanto más clicas, más rápido corres
EX.correr = {
	repTime = 0.3,
	loop = true,
	pose = function(st)
		local w = st.phase
		local s = sin(w)
		local p = newPose()
		set(p, "Waist", -8)
		set(p, "Neck", 5)
		set(p, "RightHip", 50 * s)
		set(p, "LeftHip", -50 * s)
		set(p, "RightKnee", -15 - 70 * max(0, -s))
		set(p, "LeftKnee", -15 - 70 * max(0, s))
		set(p, "RightAnkle", 15 * s)
		set(p, "LeftAnkle", -15 * s)
		set(p, "RightShoulder", -40 * s, 0, 6)
		set(p, "LeftShoulder", 40 * s, 0, -6)
		sym(p, "Elbow", 90)
		p.RootPos = Vector3.new(0, 0.18 * abs(cos(w)), 0)
		p.Root = { 0, 6 * s, 0 }
		return p
	end,
}

-- ⚡ YOGA: sentado con piernas cruzadas; en cada repetición saludo al sol (brazos arriba)
EX.yoga = {
	repTime = 1.1,
	pose = function(st)
		local k = bump(st.rep)
		local rest, salute = newPose(), newPose()
		for _, p in ipairs({ rest, salute }) do
			crossLegged(p)
		end
		sym(rest, "Shoulder", 30, 0, 22)
		sym(rest, "Elbow", 35)
		sym(rest, "Wrist", 10)
		sym(salute, "Shoulder", 170, 0, 12)
		sym(salute, "Elbow", 5)
		set(salute, "Neck", -15)
		set(salute, "Waist", 6)
		local p = blend(rest, salute, k)
		p.Waist = { (p.Waist and p.Waist[1] or 0) + 3 * sin(st.t * 1.4), 0, 0 } -- respiración
		return p
	end,
}

-- ⚡ ESCALERA DE AGILIDAD: pies rápidos con rodillas altas avanzando y volviendo por la escalera
EX.escalera = {
	repTime = 0.25,
	loop = true,
	pose = function(st)
		local w = st.phase * 1.3
		local s = sin(w)
		local p = newPose()
		set(p, "Waist", -10)
		set(p, "RightHip", 75 * max(0, s) - 10)
		set(p, "LeftHip", 75 * max(0, -s) - 10)
		set(p, "RightKnee", -85 * max(0, s) - 10)
		set(p, "LeftKnee", -85 * max(0, -s) - 10)
		set(p, "RightShoulder", -35 * s, 0, 8)
		set(p, "LeftShoulder", 35 * s, 0, -8)
		sym(p, "Elbow", 95)
		-- ida y vuelta a lo largo de la escalera (14 studs)
		local d = (1 - cos(st.t * 0.9)) * 7
		p.RootPos = Vector3.new(0, 0.25 * abs(s), -d)
		return p
	end,
}

-- 🛡️ MEDITAR BAJO LA CASCADA: piernas cruzadas, manos juntas; cada golpe de agua te hace encoger
EX.cascada = {
	repTime = 0.45,
	pose = function(st)
		local k = bump(st.rep)
		local calm, hit = newPose(), newPose()
		for _, p in ipairs({ calm, hit }) do
			crossLegged(p)
			sym(p, "Shoulder", 40, 0, -12)
			sym(p, "Elbow", 105)
			sym(p, "Wrist", 0, 0, -20)
		end
		set(calm, "Neck", -8)
		set(hit, "Neck", -28)
		set(hit, "Waist", -14)
		sym(hit, "Shoulder", 50, 0, -2)
		hit.RootPos = Vector3.new(0, -0.15, 0)
		local p = blend(calm, hit, k)
		p.Waist = { (p.Waist and p.Waist[1] or 0) + 2 * sin(st.t * 1.2), 0, 0 }
		p.RootPos += Vector3.new(0, -0.55, 0)
		return p
	end,
}

-- 🛡️ ROCA DE MEDITACIÓN: postura de loto con manos en las rodillas; cada repetición una respiración profunda
EX.roca = {
	repTime = 1.2,
	pose = function(st)
		local k = bump(st.rep)
		local p = newPose()
		crossLegged(p)
		sym(p, "Shoulder", 28 + 8 * k, 0, 24)
		sym(p, "Elbow", 30)
		set(p, "Waist", 2 + 8 * k + 2 * sin(st.t * 1.2))
		set(p, "Neck", -6 - 8 * k)
		p.RootPos = Vector3.new(0, -0.55 + 0.1 * k, 0)
		return p
	end,
}

-- 🛡️ ENTRENAR CON EL MAESTRO: posición de jinete, abdomen tenso; el bastón te golpea y lo encajas
EX.maestro = {
	repTime = 0.45,
	pose = function(st)
		local hitK = clamp((st.rep - 0.35) / 0.25, 0, 1) * (1 - clamp((st.rep - 0.7) / 0.3, 0, 1))
		local p = newPose()
		sym(p, "Hip", 35, 0, 32)
		sym(p, "Knee", -55)
		sym(p, "Ankle", 15)
		sym(p, "Shoulder", 10, 0, 18)
		sym(p, "Elbow", 95)
		set(p, "Waist", -18 * hitK)
		set(p, "Neck", -12 * hitK)
		p.RootPos = Vector3.new(0, -0.75, 0.45 * hitK)
		return p
	end,
}

-- 🛡️ TRONCO DE GOLPES: guardia y puñetazos alternos
EX.tronco = {
	repTime = 0.3,
	pose = function(st)
		local k = bump(st.rep)
		local p = newPose()
		set(p, "RightHip", -12, 0, 6)
		set(p, "LeftHip", 22, 0, -6)
		sym(p, "Knee", -22)
		guard(p)
		local side = st.side == 1 and "Right" or "Left"
		p[side .. "Shoulder"] = { 55 + 35 * k, 0, (side == "Right" and 1 or -1) * (12 - 10 * k) }
		p[side .. "Elbow"] = { 115 - 110 * k, 0, 0 }
		set(p, "Waist", 0, (side == "Right" and -1 or 1) * 22 * k, 0)
		p.RootPos = Vector3.new(0, -0.3, -0.25 * k)
		return p
	end,
	props = function(model, st)
		return { Tronco = CFrame.Angles(rad(9 * bump(st.rep)), 0, 0) }
	end,
}


-- =====================================================================
-- IK DE CADA EJERCICIO: dónde van manos y pies (se ejecuta después de la pose y de mover la máquina)
-- =====================================================================
local UP = Vector3.yAxis

-- Sentado (yoga, meditación): caderas justo encima del asiento y piernas cruzadas delante
local function sitIK(st, pose)
	local rig = st.rig
	local cf = rig.hrp.CFrame
	local right, look = cf.RightVector, cf.LookVector
	local lower = torsoFrames(rig, pose)
	local seat = groundAt(lower.Position, rig.hrp.Position.Y + 1)
	pose.RootPos = Vector3.new(pose.RootPos.X, pose.RootPos.Y, pose.RootPos.Z)
	setHipHeight(rig, pose, 1, seat + 0.45)
	lower = torsoFrames(rig, pose)
	local lp = lower.Position
	for _, side in ipairs({ 1, -1 }) do
		-- cada tobillo cruza hacia el lado contrario, delante del cuerpo, apoyado en el asiento
		local target = lp + right * (-side * 0.45) + look * 0.95
		target = Vector3.new(target.X, seat + 0.28, target.Z)
		legIK(rig, pose, lower, side, target, right * side + UP * 0.7 + look * 0.4, nil)
	end
end

EX.dominadas.ik = function(st, pose)
	local rig = st.rig
	local cf = rig.hrp.CFrame
	local right, look = cf.RightVector, cf.LookVector
	local gR, gL = st.grips[1], st.grips[2]
	if not (gR and gL) then
		return
	end
	if (gR.Position - gL.Position):Dot(right) < 0 then
		gR, gL = gL, gR
	end
	local pR = gR.Position - UP * 0.1
	local pL = gL.Position - UP * 0.1
	-- altura del cuerpo: colgado con los brazos casi estirados -> arriba con los hombros bajo la barra
	pose.RootPos = Vector3.zero
	local _, upper = torsoFrames(rig, pose)
	local sh = (upper * rig.j.RightShoulder.c0).Position
	local reach = (rig.arm1 + rig.arm2) * 0.95
	local dx = abs((pR - sh):Dot(right))
	local vert = math.sqrt(max(0, reach * reach - dx * dx))
	local hang = (pR.Y - vert) - sh.Y
	local top = (pR.Y - 0.75) - sh.Y
	local k = bump(st.rep)
	pose.RootPos = Vector3.new(0, hang + (top - hang) * k, 0)
	local _, upper2 = torsoFrames(rig, pose)
	armIK(rig, pose, upper2, 1, pR, right * 1.2 - UP * 0.4 - look * 0.3)
	armIK(rig, pose, upper2, -1, pL, -right * 1.2 - UP * 0.4 - look * 0.3)
end

EX.press.ik = function(st, pose)
	local rig = st.rig
	local bar = st.bar
	if not bar then
		return
	end
	local cf = rig.hrp.CFrame
	local right = cf.RightVector
	local towardFeet = -cf.UpVector -- tumbado: la cabeza va hacia +Z
	local axis = bar.CFrame.RightVector
	if axis:Dot(right) < 0 then
		axis = -axis
	end
	local lower, upper = torsoFrames(rig, pose)
	armIK(rig, pose, upper, 1, bar.Position + axis * 1.4, right - UP * 0.9)
	armIK(rig, pose, upper, -1, bar.Position - axis * 1.4, -right - UP * 0.9)
	-- pies apoyados en el suelo a los lados del banco
	local lp = lower.Position
	local flat = flatFrom(towardFeet)
	for _, side in ipairs({ 1, -1 }) do
		local p = lp + right * side * 1.35 + towardFeet * 2.1
		local target = Vector3.new(p.X, groundAt(p, lp.Y) + ANKLE_H, p.Z)
		legIK(rig, pose, lower, side, target, UP + towardFeet * 0.4, flat)
	end
end

EX.neumatico.ik = function(st, pose)
	local rig = st.rig
	local tire = st.tire
	if not tire then
		return
	end
	local cf = rig.hrp.CFrame
	local right, look = cf.RightVector, cf.LookVector
	-- pies plantados; la sentadilla la marca la pose (RootPos), sin bajar del suelo
	local crouch = pose.RootPos.Y
	pose.RootPos = Vector3.new(0, 0, pose.RootPos.Z)
	local hp = rig.hrp.Position
	plantFeet(rig, pose, { [1] = hp + right * 0.8 - look * 0.15, [-1] = hp - right * 0.8 - look * 0.15 },
		function(side)
			return look + right * side * 0.35
		end, flatFrom(look), crouch)
	-- manos en el borde del neumático (lo siguen cuando se levanta e inclina)
	local _, upper = torsoFrames(rig, pose)
	local axis = tire.CFrame.RightVector -- eje del cilindro (hacia arriba)
	if axis.Y < 0 then
		axis = -axis
	end
	local toPlayer = Vector3.new(hp.X - tire.Position.X, 0, hp.Z - tire.Position.Z).Unit
	local rim = tire.Position + toPlayer * 4.1 + axis * 1.2
	armIK(rig, pose, upper, 1, rim + right * 1.0, right - UP * 0.3 - look * 0.4)
	armIK(rig, pose, upper, -1, rim - right * 1.0, -right - UP * 0.3 - look * 0.4)
end

EX.correr.ik = function(st, pose)
	local rig = st.rig
	local belt = st.belt
	if not belt then
		return
	end
	local cf = rig.hrp.CFrame
	local right, look = cf.RightVector, cf.LookVector
	local top = belt.Position.Y + belt.Size.Y / 2
	local legLen = rig.leg1 + rig.leg2
	-- caderas a la altura justa para que las piernas casi se estiren al pisar la cinta
	setHipHeight(rig, pose, 1, top + ANKLE_H + legLen * 0.9 + 0.12 * abs(cos(st.phase)))
	local lower = torsoFrames(rig, pose)
	local lp = lower.Position
	local flat = flatFrom(look)
	for _, side in ipairs({ 1, -1 }) do
		local ph = st.phase + (side == 1 and 0 or math.pi)
		local zf = 0.85 * cos(ph) -- delante / detrás
		local lift = 0.65 * max(0, -sin(ph)) -- el pie se levanta mientras vuelve hacia delante
		local p = lp + right * side * 0.5 + look * zf
		legIK(rig, pose, lower, side, Vector3.new(p.X, top + ANKLE_H + lift, p.Z), look + UP * 0.2, flat)
		-- brazo contrario a la pierna
		pose[(side == 1 and "Right" or "Left") .. "Shoulder"] = { -45 * cos(ph), 0, side * 6 }
	end
end

EX.escalera.ik = function(st, pose)
	local rig = st.rig
	local cf = rig.hrp.CFrame
	local right, look = cf.RightVector, cf.LookVector
	local lower = torsoFrames(rig, pose)
	local g = groundAt(lower.Position, rig.hrp.Position.Y)
	local legLen = rig.leg1 + rig.leg2
	setHipHeight(rig, pose, 1, g + ANKLE_H + legLen * 0.88)
	lower = torsoFrames(rig, pose)
	local lp = lower.Position
	local flat = flatFrom(look)
	local w = st.phase * 1.3
	for _, side in ipairs({ 1, -1 }) do
		local ph = w + (side == 1 and 0 or math.pi)
		local lift = 1.1 * max(0, sin(ph)) -- rodillas altas
		local p = lp + right * side * 0.55 + look * (0.25 * cos(ph))
		local gy = groundAt(p, lp.Y)
		legIK(rig, pose, lower, side, Vector3.new(p.X, gy + ANKLE_H + lift, p.Z), look + UP * 0.3, flat)
	end
end

EX.cascada.ik = sitIK
EX.roca.ik = sitIK
EX.yoga.ik = sitIK

EX.maestro.ik = function(st, pose)
	local rig = st.rig
	local cf = rig.hrp.CFrame
	local right, look = cf.RightVector, cf.LookVector
	local back = pose.RootPos.Z
	pose.RootPos = Vector3.new(0, 0, back)
	local hp = rig.hrp.Position
	-- posición de jinete: pies muy separados, rodillas hacia fuera
	plantFeet(rig, pose, { [1] = hp + right * 1.25, [-1] = hp - right * 1.25 }, function(side)
		return look + right * side * 0.8
	end, flatFrom(look), -0.8)
end

EX.tronco.ik = function(st, pose)
	local rig = st.rig
	local cf = rig.hrp.CFrame
	local right, look = cf.RightVector, cf.LookVector
	local fwd = pose.RootPos.Z
	pose.RootPos = Vector3.new(0, 0, fwd)
	local hp = rig.hrp.Position
	-- guardia: pie derecho atrás, izquierdo delante
	plantFeet(rig, pose, { [1] = hp + right * 0.65 - look * 0.8, [-1] = hp - right * 0.55 + look * 0.7 }, function(side)
		return look + right * side * 0.3
	end, flatFrom(look), -0.35)
end

-- Compatibilidad con aparatos sin atributo "Ejercicio"
local FROM_REP = { bob = "dominadas", barbell = "press", tire = "neumatico", step = "correr", breathe = "yoga",
	splash = "cascada", stick = "maestro", wobble = "tronco" }

-- =====================================================================
-- ESTADO DE CADA JUGADOR EN UN APARATO
-- =====================================================================
local DEBUG = false -- ponlo a true para ver en la Salida qué ejercicio arranca y para
local function dbg(...)
	if DEBUG then
		print("[Ejercicios]", ...)
	end
end

local states = {} -- [Player] = { model, ex, motors, t, rep, repStart, side, phase, speed, clicks, aura, ... }

local function equipmentModel(name)
	local map = workspace:FindFirstChild("Map")
	local eq = map and map:FindFirstChild("Equipment")
	return eq and eq:FindFirstChild(name)
end

-- Piezas animables de la máquina (guardamos su CFrame original)
local originals = {}
local function animatedParts(model, name)
	local list = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == name then
			originals[d] = originals[d] or d.CFrame
			table.insert(list, d)
		end
	end
	return list
end

local function restoreProps(st)
	if not st.propParts then
		return
	end
	for _, parts in pairs(st.propParts) do
		for _, part in ipairs(parts) do
			if originals[part] then
				part.CFrame = originals[part]
			end
		end
	end
end

local function makeAura(char, color)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso then
		return nil
	end
	local att = Instance.new("Attachment")
	att.Name = "AuraEjercicio"
	att.Parent = torso
	local aura = Instance.new("ParticleEmitter")
	aura.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	aura.Color = ColorSequence.new(color)
	aura.LightEmission = 1
	aura.Rate = 7
	aura.Lifetime = NumberRange.new(0.8, 1.3)
	aura.Speed = NumberRange.new(1, 2.5)
	aura.SpreadAngle = Vector2.new(180, 180)
	aura.Acceleration = Vector3.new(0, 3, 0)
	aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	aura.Transparency = NumberSequence.new(0.2, 1)
	aura.Parent = att
	return att
end

local function stopAnims(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			track:Stop(0.1)
		end
	end
end

local function stop(plr)
	local st = states[plr]
	if st then
		dbg("stop", plr.Name)
	end
	if not st then
		return
	end
	states[plr] = nil
	if st.motors then
		resetPose(st.motors)
	end
	if st.aura then
		st.aura:Destroy()
	end
	restoreProps(st)
end

local function start(plr)
	stop(plr)
	local name = plr:GetAttribute("Activity")
	local char = plr.Character
	dbg("start", plr.Name, name, char)
	if not (name and char) then
		return
	end
	local model = equipmentModel(name)
	if not model then
		return
	end
	local key = model:GetAttribute("Ejercicio") or FROM_REP[model:GetAttribute("Rep")] or "roca"
	local ex = EX[key]
	if not ex then
		return
	end
	local motors = getMotors(char)
	dbg("modelo", model.Name, key, "motores", motors.Root, motors.RightShoulder)
	if not motors.Root then
		return -- R6: sin esqueleto R15
	end
	stopAnims(char)
	local st = { model = model, key = key, ex = ex, motors = motors, char = char, t = 0, rep = 1, repStart = -10,
		side = 1, phase = 0, speed = 1.2, clicks = {} }
	st.aura = makeAura(char, STAT_COLOR[model:GetAttribute("Stat")] or Color3.new(1, 1, 1))
	st.rig = rigInfo(char, motors)
	-- piezas de la máquina que usa la IK
	local function biggest(name)
		local best, size = nil, 0
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == name and d.Size.Magnitude > size then
				best, size = d, d.Size.Magnitude
			end
		end
		return best
	end
	st.grips = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Grip" then
			table.insert(st.grips, d)
		end
	end
	st.bar = biggest("Barra")
	st.tire = biggest("Neumatico")
	st.belt = biggest("Cinta")
	st.stripes = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Franja" then
			originals[d] = originals[d] or d.CFrame
			table.insert(st.stripes, d)
		end
	end
	st.beltOff = 0
	-- piezas de la máquina que se mueven en este ejercicio
	if ex.props then
		st.propParts = {}
		for name2 in pairs(ex.props(model, st)) do
			st.propParts[name2] = animatedParts(model, name2)
		end
	end
	states[plr] = st
	dbg("ejercicio en marcha", key)
end

-- =====================================================================
-- REPETICIONES (chispas + que la animación arranque)
-- =====================================================================
local function burst(st)
	local torso = st.char:FindFirstChild("UpperTorso")
	if not torso then
		return
	end
	local att = Instance.new("Attachment")
	att.Parent = torso
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(STAT_COLOR[st.model:GetAttribute("Stat")] or Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Rate = 0
	e.Speed = NumberRange.new(6, 11)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.3, 0.55)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = att
	e:Emit(8)
	task.delay(0.8, function()
		att:Destroy()
	end)
end

local maestroStrike = -10 -- cuándo empezó el último golpe del Maestro (os.clock)
local splashCache = {}
local function splash(model)
	local spot = model:FindFirstChild("Spot")
	if not spot then
		return
	end
	local e = splashCache[model]
	if not (e and e.Parent) then
		e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(rgb(190, 235, 255))
		e.Size = NumberSequence.new(0.7, 0)
		e.Speed = NumberRange.new(6, 13)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Lifetime = NumberRange.new(0.4, 0.8)
		e.Acceleration = Vector3.new(0, -35, 0)
		e.Rate = 0
		e.Parent = spot
		splashCache[model] = e
	end
	e:Emit(18)
end

local function onRep(plr)
	local st = states[plr]
	if not st then
		return
	end
	st.repStart = st.t
	st.side = -st.side
	table.insert(st.clicks, st.t)
	burst(st)
	if st.key == "cascada" then
		splash(st.model)
	end
	if st.key == "maestro" then
		maestroStrike = os.clock() -- el Maestro golpea con el bastón
	end
end

-- =====================================================================
-- EL MAESTRO: personaje con esqueleto propio (Motor6D creados en MapBuilder)
-- =====================================================================
local function maestroMotors()
	local model = equipmentModel("Dureza_Maestro")
	local rig = model and model:FindFirstChild("MaestroRig")
	if not rig then
		return nil
	end
	local m = {}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") then
			m[d.Name] = d
		end
	end
	return m
end
local maestro = nil

local function animateMaestro(now)
	if not maestro or not maestro.HombroD or not maestro.HombroD.Parent then
		maestro = maestroMotors()
		if not maestro then
			return
		end
	end
	-- golpe: 0.0-0.18 s prepara, 0.18-0.3 s estocada al abdomen, luego recoge
	local s = now - maestroStrike
	local wind = clamp(s / 0.15, 0, 1) * (1 - clamp((s - 0.15) / 0.1, 0, 1))
	local thrust = clamp((s - 0.12) / 0.1, 0, 1) * (1 - clamp((s - 0.35) / 0.25, 0, 1))
	local breathe = sin(now * 1.3)
	if maestro.Cintura then
		maestro.Cintura.Transform = CFrame.Angles(rad(2 * breathe - 10 * thrust), rad(-15 * wind + 10 * thrust), 0)
	end
	if maestro.Cuello then
		maestro.Cuello.Transform = CFrame.Angles(rad(-6 + 3 * sin(now * 0.7)), rad(8 * sin(now * 0.35)), 0)
	end
	if maestro.HombroD then
		maestro.HombroD.Transform = CFrame.Angles(rad(15 + 10 * breathe * 0.2 + 30 * wind + 70 * thrust), 0, rad(-10 * wind))
	end
	if maestro.CodoD then
		maestro.CodoD.Transform = CFrame.Angles(rad(35 + 40 * wind - 30 * thrust), 0, 0)
	end
	if maestro.HombroI then -- la otra mano detrás de la espalda, como un sabio
		maestro.HombroI.Transform = CFrame.Angles(rad(-25), 0, rad(-10))
	end
	if maestro.CodoI then
		maestro.CodoI.Transform = CFrame.Angles(rad(80), 0, 0)
	end
end

-- =====================================================================
-- CONEXIONES
-- =====================================================================
local function watch(plr)
	plr:GetAttributeChangedSignal("Activity"):Connect(function()
		if plr:GetAttribute("Activity") then
			task.wait() -- deja que el servidor coloque al personaje
			start(plr)
		else
			stop(plr)
		end
	end)
	if plr ~= player then
		-- las repeticiones de los demás llegan por el atributo replicado
		plr:GetAttributeChangedSignal("Reps"):Connect(function()
			onRep(plr)
		end)
	end
	plr.CharacterAdded:Connect(function()
		stop(plr)
	end)
	if plr:GetAttribute("Activity") then
		task.defer(start, plr)
	end
end
-- Al arrancar, tu propio jugador puede no estar aún en la lista de Players: lo vigilamos a mano
-- (sin esto tus ejercicios no se animaban; los de los demás sí)
local watched = {}
local function watchOnce(plr)
	if not watched[plr] then
		watched[plr] = true
		watch(plr)
	end
end
watchOnce(player)
for _, plr in ipairs(Players:GetPlayers()) do
	watchOnce(plr)
end
Players.PlayerAdded:Connect(watchOnce)
Players.PlayerRemoving:Connect(function(plr)
	watched[plr] = nil
end)
Players.PlayerRemoving:Connect(stop)

-- Las tuyas van al instante (ClientUI pone el atributo local "RepLocal" en cada clic en un aparato)
player:GetAttributeChangedSignal("RepLocal"):Connect(function()
	onRep(player)
end)

-- Pantalla de la cinta: velocidad
local function setTreadmillScreen(model, kmh)
	local screen = model:FindFirstChild("Pantalla", true)
	local label = screen and screen:FindFirstChild("Velocidad", true)
	if label then
		label.Text = string.format("%.1f km/h", kmh)
	end
end

RunService.PreSimulation:Connect(function(dt)
	local now = os.clock()
	local ignore = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			table.insert(ignore, plr.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	for plr, st in pairs(states) do
		if not st.char.Parent or plr.Character ~= st.char then
			stop(plr)
		else
			st.t += dt
			st.rep = (st.t - st.repStart) / st.ex.repTime
			-- velocidad según los clics de los últimos 2 s (para correr / escalera)
			for i = #st.clicks, 1, -1 do
				if st.t - st.clicks[i] > 2 then
					table.remove(st.clicks, i)
				end
			end
			local target = 1.2 + min(#st.clicks, 12) * 0.18
			st.speed += (target - st.speed) * min(1, dt * 3)
			st.phase += dt * st.speed * TAU
			if st.ex.loop then
				st.rep = 0.5
			end
			if st.ex.props and st.propParts then
				for name, offset in pairs(st.ex.props(st.model, st)) do
					local list = st.propParts[name] or {}
					local pivot = list[1] and originals[list[1]]
					if pivot then
						-- desplazamiento y giro en ejes del MUNDO alrededor de la pieza principal:
						-- todas las piezas (discos, tacos del neumático...) se mueven juntas como un bloque
						local newPivot = CFrame.new(pivot.Position + offset.Position) * offset.Rotation * pivot.Rotation
						for _, part in ipairs(list) do
							part.CFrame = newPivot * (pivot:Inverse() * originals[part])
						end
					end
				end
			end
			-- pose del ejercicio + IK (manos y pies donde tocan)
			local pose = st.ex.pose(st)
			if st.ex.ik and st.rig and st.rig.hrp then
				local ok, err = pcall(st.ex.ik, st, pose)
				if not ok then
					dbg("IK", st.key, err)
				end
			end
			applyPose(st.motors, pose)
			if st.key == "correr" then
				setTreadmillScreen(st.model, 6 + st.speed * 4.5)
				-- franjas de la cinta corriendo hacia atrás
				st.beltOff += dt * st.speed * 3.2
				for _, stripe in ipairs(st.stripes) do
					local o = originals[stripe]
					local back = -st.rig.hrp.CFrame.LookVector
					stripe.CFrame = o + back * (st.beltOff % 1.5)
				end
			end
		end
	end
	animateMaestro(now)
end)

-- =====================================================================
-- MODO PRUEBA (Config.Debug.ProbarEjercicios): recorre todos los aparatos con cámara lateral
-- =====================================================================
if Config.Debug and Config.Debug.ProbarEjercicios then
	task.spawn(function()
		task.wait(6)
		local order = { "Fuerza_Dominadas1", "Fuerza_PressBanca", "Fuerza_Neumatico", "Agilidad_Cinta1", "Agilidad_Yoga1",
			"Agilidad_Escalera", "Dureza_Cascada", "Dureza_Roca", "Dureza_Maestro", "Dureza_Tronco" }
		for _, d in ipairs(workspace.Map:GetDescendants()) do
			if d:IsA("ProximityPrompt") then
				d.Enabled = false
			end
		end
		task.spawn(function()
			local i = 0
			while true do
				i += 1
				player:SetAttribute("RepLocal", i)
				task.wait(0.55)
			end
		end)
		local cam = workspace.CurrentCamera
		for _, name in ipairs(order) do
			local m = equipmentModel(name)
			local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if m and r then
				r.Anchored = true
				r.CFrame = m.Spot.CFrame
				player:SetAttribute("Activity", name)
				cam.CameraType = Enum.CameraType.Scriptable
				local sp = m.Spot.CFrame
				local side = Vector3.new(sp.RightVector.X, 0, sp.RightVector.Z).Unit
				cam.CFrame = CFrame.lookAt(sp.Position + side * 8.5 + Vector3.new(0, 2, 0), sp.Position - Vector3.new(0, 0.6, 0))
				print("[Prueba]", name)
				task.wait(7)
			end
		end
		player:SetAttribute("Activity", nil)
		cam.CameraType = Enum.CameraType.Custom
	end)
end
