-- PetAnimator: anima las mascotas por código moviendo sus Motor6D (Transform). No hace falta subir animaciones.
-- Uso: local rig = PetAnimator.Setup(model)  ;  cada frame: PetAnimator.Step(rig, dt, velocidad01)
-- Tipos (atributo "Anim" del modelo): walk4, hop, waddle, biped, crawl, fly, float.
local PetAnimator = {}

local sin, cos, abs, rad = math.sin, math.cos, math.abs, math.rad
local CF, ANG = CFrame.new, CFrame.Angles

function PetAnimator.Setup(model)
	local rig = { model = model, motors = {}, anim = model:GetAttribute("Anim") or "walk4", t = math.random() * 10, speed = 0 }
	for _, m in ipairs(model:GetDescendants()) do
		if m:IsA("Motor6D") then rig.motors[m.Name] = m end
	end
	rig.scale = model:GetScale()
	rig.fly = model:GetAttribute("Vuela") == true
	rig.blink = 0
	return rig
end

-- Altura extra a la que flota la mascota (para que el seguidor la coloque).
function PetAnimator.HoverHeight(rig)
	if rig.anim == "fly" then return 2.2 * rig.scale end
	if rig.anim == "float" then return 1.2 * rig.scale end
	return 0
end

local function set(rig, name, cf)
	local m = rig.motors[name]
	if m then m.Transform = cf end
end

function PetAnimator.Step(rig, dt, speed)
	rig.t += dt
	-- suaviza la velocidad para que no haya tirones al parar
	rig.speed += ((speed or 0) - rig.speed) * math.min(1, dt * 8)
	local t, s, k = rig.t, rig.speed, rig.scale
	local idle = 1 - s
	local a = rig.anim
	local u = 0.2 * k -- 1 vóxel en studs

	-- Respiración y movimientos comunes
	local breathe = sin(t * 2.2) * 0.04
	set(rig, "Head", ANG(sin(t * 1.3) * 0.05 * idle + sin(t * 10) * 0.05 * s, sin(t * 0.7) * 0.12 * idle, 0))
	set(rig, "Tail", ANG(sin(t * 3) * 0.08, sin(t * (4 + 6 * s)) * (0.25 + 0.2 * s), 0))
	set(rig, "Trunk", ANG(sin(t * 1.8) * 0.18, 0, sin(t * 1.1) * 0.1))
	local twitch = (t % 4 < 0.25) and sin(t * 40) * 0.25 or 0
	set(rig, "EarL", ANG(0, 0, twitch + sin(t * 2) * 0.05))
	set(rig, "EarR", ANG(0, 0, -twitch * 0.6 - sin(t * 2) * 0.05))
	set(rig, "Orbit", ANG(0, t * 1.6, 0))

	if a == "walk4" then
		local w = t * 11
		local sw = 0.55 * s
		set(rig, "LegFL", ANG(sin(w) * sw, 0, 0))
		set(rig, "LegBR", ANG(sin(w) * sw, 0, 0))
		set(rig, "LegFR", ANG(-sin(w) * sw, 0, 0))
		set(rig, "LegBL", ANG(-sin(w) * sw, 0, 0))
		set(rig, "Body", CF(0, abs(sin(w)) * 0.12 * k * s + breathe * u * 3, 0) * ANG(sin(w * 2) * 0.03 * s, 0, 0))
		set(rig, "WingL", ANG(0, 0, -sin(t * 3) * 0.1))
		set(rig, "WingR", ANG(0, 0, sin(t * 3) * 0.1))
	elseif a == "hop" then
		local p = (t * 2.6) % 1
		local jump = sin(p * math.pi) * (0.9 * k * s) + abs(sin(t * 1.5)) * 0.05 * k * idle
		local tuck = (p < 0.5) and -0.5 * s or 0.4 * s
		set(rig, "Body", CF(0, jump, 0) * ANG(-cos(p * math.pi * 2) * 0.12 * s, 0, 0))
		set(rig, "LegFL", ANG(-tuck, 0, 0))
		set(rig, "LegFR", ANG(-tuck, 0, 0))
		set(rig, "LegBL", ANG(tuck, 0, 0))
		set(rig, "LegBR", ANG(tuck, 0, 0))
	elseif a == "waddle" then
		local w = t * 9
		set(rig, "Body", CF(0, abs(sin(w)) * 0.1 * k * s + breathe * u * 3, 0) * ANG(0, 0, sin(w) * (0.14 * s + 0.03 * idle)))
		set(rig, "LegL", ANG(sin(w) * 0.5 * s, 0, 0))
		set(rig, "LegR", ANG(-sin(w) * 0.5 * s, 0, 0))
		set(rig, "LegFL", ANG(sin(w) * 0.4 * s, 0, 0))
		set(rig, "LegBR", ANG(sin(w) * 0.4 * s, 0, 0))
		set(rig, "LegFR", ANG(-sin(w) * 0.4 * s, 0, 0))
		set(rig, "LegBL", ANG(-sin(w) * 0.4 * s, 0, 0))
		local f = sin(t * (6 + 10 * s)) * (0.15 + 0.35 * s)
		set(rig, "WingL", ANG(0, 0, -f))
		set(rig, "WingR", ANG(0, 0, f))
	elseif a == "biped" then
		local w = t * 10
		local sw = 0.6 * s
		set(rig, "Body", CF(0, abs(sin(w)) * 0.14 * k * s + breathe * u * 3, 0) * ANG(0, sin(w) * 0.06 * s, sin(t * 1.4) * 0.03 * idle))
		set(rig, "LegL", ANG(sin(w) * sw, 0, 0))
		set(rig, "LegR", ANG(-sin(w) * sw, 0, 0))
		set(rig, "ArmL", ANG(-sin(w) * sw * 0.9 + sin(t * 1.7) * 0.06 * idle, 0, -sin(t * 1.7) * 0.05 * idle))
		set(rig, "ArmR", ANG(sin(w) * sw * 0.9 + sin(t * 1.9) * 0.06 * idle, 0, sin(t * 1.9) * 0.05 * idle))
	elseif a == "crawl" then
		local w = t * 16
		for i = 1, 4 do
			local ph = (i % 2 == 0) and 0 or math.pi
			set(rig, "LegL" .. i, ANG(0, sin(w + ph) * 0.35 * s, sin(w + ph) * 0.15 * s))
			set(rig, "LegR" .. i, ANG(0, -sin(w + ph) * 0.35 * s, -sin(w + ph) * 0.15 * s))
		end
		local pinch = (sin(t * 3) > 0.7) and 0.25 or 0
		set(rig, "ArmL", ANG(0, -pinch, 0))
		set(rig, "ArmR", ANG(0, pinch, 0))
		set(rig, "Body", CF(0, abs(sin(w)) * 0.05 * k * s + breathe * u * 2, 0))
		set(rig, "Tail", ANG(sin(t * 2.5) * 0.12, sin(t * 1.7) * 0.15, 0))
	elseif a == "fly" then
		local f = sin(t * (8 + 6 * s)) * 0.55
		set(rig, "Body", CF(0, sin(t * 2.4) * 0.25 * k, 0) * ANG(-0.15 * s + sin(t * 2.4 + 1) * 0.05, 0, sin(t * 1.3) * 0.05))
		set(rig, "WingL", ANG(0, 0, -f))
		set(rig, "WingR", ANG(0, 0, f))
		set(rig, "DWingL", ANG(0, 0, -f))
		set(rig, "DWingR", ANG(0, 0, f))
		for _, n in ipairs({ "LegFL", "LegFR", "LegBL", "LegBR", "LegL", "LegR" }) do set(rig, n, ANG(0.35 + sin(t * 2.4) * 0.1, 0, 0)) end
	elseif a == "float" then
		set(rig, "Body", CF(0, sin(t * 2) * 0.3 * k, 0) * ANG(sin(t * 1.1) * 0.06 - 0.1 * s, sin(t * 0.6) * 0.15, sin(t * 1.5) * 0.05))
		set(rig, "ArmL", ANG(sin(t * 2) * 0.25, 0, -0.1 - sin(t * 2.2) * 0.12))
		set(rig, "ArmR", ANG(-sin(t * 2) * 0.25, 0, 0.1 + sin(t * 2.2) * 0.12))
		set(rig, "Tail", ANG(sin(t * 6) * 0.1, sin(t * 4) * 0.2, sin(t * 5) * 0.08))
		set(rig, "Orbit", ANG(0, t * 1.2, 0))
	end
	PetAnimator.ApplyCelebrate(rig, dt)
end

-- Celebración (al equipar o al salir del huevo): saltito con vuelta entera.
function PetAnimator.Celebrate(rig)
	rig.celebrate = 0.7
end

function PetAnimator.ApplyCelebrate(rig, dt)
	if not rig.celebrate or rig.celebrate <= 0 then return end
	rig.celebrate -= dt
	local p = 1 - math.max(rig.celebrate, 0) / 0.7
	local m = rig.motors.Body
	if m then m.Transform = CFrame.new(0, math.sin(p * math.pi) * 1.4 * rig.scale, 0) * CFrame.Angles(0, p * math.pi * 2, 0) * m.Transform end
end

return PetAnimator
