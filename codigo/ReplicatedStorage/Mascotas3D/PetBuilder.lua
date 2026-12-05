-- PetBuilder: construye mascotas voxel (estilo bloques) con esqueleto Motor6D.
-- Unidad de diseño: 1 vóxel = 0,2 studs. Las mascotas miran hacia -Z y pisan en y = 0.
-- Cada pieza es un Part (12 triángulos); una mascota tiene 80-350 piezas → 1.000-4.200 triángulos.
local PetBuilder = {}
local U = 0.2
PetBuilder.U = U

local Ctx = {}
Ctx.__index = Ctx

local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(28, 26, 34)

local function v3(t)
	if typeof(t) == "Vector3" then return t end
	return Vector3.new(t[1], t[2], t[3])
end
local function col(c)
	if typeof(c) == "Color3" then return c end
	return Color3.fromHex(c)
end
local function shade(c, k)
	c = col(c)
	local h, s, v = c:ToHSV()
	if k > 1 then
		return Color3.fromHSV(h, math.clamp(s / (k ^ 0.6), 0, 1), math.clamp(v * k, 0, 1))
	end
	return Color3.fromHSV(h, s, math.clamp(v * k, 0, 1))
end
PetBuilder.shade = shade
PetBuilder.col = col
PetBuilder.v3 = v3

function PetBuilder.new(name)
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 0.2, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	return setmetatable({ model = model, bones = { Root = root }, parts = {} }, Ctx)
end

-- Hueso: pieza invisible con Motor6D hacia su padre. Animar = cambiar Motor6D.Transform.
function Ctx:bone(name, parentName, pivot)
	local parent = self.bones[parentName or "Root"]
	assert(parent, "hueso padre no existe: " .. tostring(parentName))
	local b = Instance.new("Part")
	b.Name = name
	b.Size = Vector3.new(0.2, 0.2, 0.2)
	b.Transparency = 1
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.Massless = true
	b.Anchored = true
	b.CFrame = CFrame.new(v3(pivot) * U)
	b.Parent = self.model
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = parent
	m.Part1 = b
	m.C0 = parent.CFrame:ToObjectSpace(b.CFrame)
	m.C1 = CFrame.identity
	m.Parent = parent
	self.bones[name] = b
	return b
end

-- Caja básica. opts: rot={x,y,z} grados, frame=CFrame (en vóxeles), mat, neon, alpha, refl, role, name
function Ctx:box(bone, size, pos, c, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Size = v3(size) * U
	local cf = CFrame.new(v3(pos))
	if opts.rot then
		cf = cf * CFrame.Angles(math.rad(opts.rot[1]), math.rad(opts.rot[2]), math.rad(opts.rot[3]))
	end
	if opts.frame then cf = opts.frame * cf end
	p.CFrame = CFrame.new(cf.Position * U) * cf.Rotation
	p.Color = col(c)
	p.Material = opts.mat or (opts.neon and Enum.Material.Neon) or Enum.Material.SmoothPlastic
	p.Transparency = opts.alpha or 0
	p.Reflectance = opts.refl or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = true
	p.CastShadow = opts.shadow ~= false and (opts.alpha or 0) < 0.5
	p.Name = opts.name or "V"
	local role = opts.role or (opts.neon and "fx") or "skin"
	if role ~= "skin" then p:SetAttribute("Role", role) end
	p.Parent = self.model
	table.insert(self.parts, { p, bone or "Root" })
	return p
end

-- Caja con bordes biselados (3 cajas cruzadas) y, opcionalmente, baldosas en relieve como en la referencia.
-- opts.bevel (vóxeles, 1 por defecto), opts.tiles = {step=2.5, faces="FBLRT", color=Color3, every=2}
function Ctx:rbox(bone, size, pos, c, opts)
	opts = opts or {}
	size = v3(size)
	pos = v3(pos)
	local e = opts.bevel or 1
	local base = col(c)
	if size.X <= 2 * e + 0.5 or size.Y <= 2 * e + 0.5 or size.Z <= 2 * e + 0.5 or opts.rot or opts.frame then
		self:box(bone, size, pos, base, opts)
	else
		self:box(bone, Vector3.new(size.X, size.Y - 2 * e, size.Z - 2 * e), pos, base, opts)
		self:box(bone, Vector3.new(size.X - 2 * e, size.Y, size.Z - 2 * e), pos, base, opts)
		self:box(bone, Vector3.new(size.X - 2 * e, size.Y - 2 * e, size.Z), pos, base, opts)
	end
	if opts.tiles then
		self:tiles(bone, size, pos, opts.tiles.color or shade(base, 1.12), opts.tiles, opts)
	end
end

-- Baldosas en relieve sobre las caras de una caja (da el aspecto "vóxel" de la referencia).
function Ctx:tiles(bone, size, pos, c, t, baseOpts)
	local step = t.step or 2.5
	local faces = t.faces or "FBLRT"
	local every = t.every or 2
	local th = 0.45
	local o = { role = baseOpts.role, mat = baseOpts.mat, neon = baseOpts.neon, alpha = baseOpts.alpha }
	local function grid(w, h, place)
		local nu = math.max(1, math.floor((w - 1) / step))
		local nv = math.max(1, math.floor((h - 1) / step))
		local su, sv = (w - 1) / nu, (h - 1) / nv
		for i = 0, nu - 1 do
			for j = 0, nv - 1 do
				if (i + j) % every == 0 then
					local u = -((w - 1) / 2) + su * (i + 0.5)
					local v = -((h - 1) / 2) + sv * (j + 0.5)
					place(u, v, su * 0.78, sv * 0.78)
				end
			end
		end
	end
	if faces:find("F") then
		grid(size.X, size.Y, function(u, v, a, b)
			self:box(bone, { a, b, th }, { pos.X + u, pos.Y + v, pos.Z - size.Z / 2 - th / 2 + 0.1 }, c, o)
		end)
	end
	if faces:find("B") then
		grid(size.X, size.Y, function(u, v, a, b)
			self:box(bone, { a, b, th }, { pos.X + u, pos.Y + v, pos.Z + size.Z / 2 + th / 2 - 0.1 }, c, o)
		end)
	end
	if faces:find("L") then
		grid(size.Z, size.Y, function(u, v, a, b)
			self:box(bone, { th, b, a }, { pos.X - size.X / 2 - th / 2 + 0.1, pos.Y + v, pos.Z + u }, c, o)
		end)
	end
	if faces:find("R") then
		grid(size.Z, size.Y, function(u, v, a, b)
			self:box(bone, { th, b, a }, { pos.X + size.X / 2 + th / 2 - 0.1, pos.Y + v, pos.Z + u }, c, o)
		end)
	end
	if faces:find("T") then
		grid(size.X, size.Z, function(u, v, a, b)
			self:box(bone, { a, th, b }, { pos.X + u, pos.Y + size.Y / 2 + th / 2 - 0.1, pos.Z + v }, c, o)
		end)
	end
end

-- ===== Cara =====
-- Ojo cuadrado con marco, iris, pupila y brillo. z = plano frontal de la cara (hacia -Z sobresale).
function Ctx:eye(bone, x, y, z, s, o)
	o = o or {}
	self:box(bone, { s + 0.45, s + 0.45, 0.6 }, { x, y, z - 0.3 }, o.frame or DARK, { role = "face" })
	self:box(bone, { s, s, 0.6 }, { x, y, z - 0.5 }, o.white or WHITE, { role = "face", neon = o.glowWhite })
	local px = x - math.sign(x) * s * (o.cross or 0.1)
	local py = y - s * 0.06
	if o.iris ~= false then
		self:box(bone, { s * 0.64, s * 0.64, 0.4 }, { px, py, z - 0.75 }, o.iris or Color3.fromRGB(60, 160, 255), { role = "face", neon = o.glow })
	end
	if o.pupil ~= false then
		self:box(bone, { s * 0.34, s * 0.34, 0.4 }, { px, py, z - 0.9 }, o.pupilColor or Color3.fromRGB(12, 12, 18), { role = "face" })
		self:box(bone, { s * 0.17, s * 0.17, 0.3 }, { px + s * 0.12, py + s * 0.12, z - 1.05 }, WHITE, { role = "face" })
	end
end

-- Cara completa: ojos + cejas + boca. o = {x,y,z,spacing,eye,brow(-1 triste..1 enfadado, false sin cejas), browColor, mouth, mouthY, mouthW, iris, glow, ...}
function Ctx:face(bone, o)
	local x, y, z = o.x or 0, o.y, o.z
	local sp, s = o.spacing or 2.6, o.eye or 2.4
	if o.cyclops then
		self:eye(bone, x, y, z, s * 1.3, o)
	else
		self:eye(bone, x - sp, y, z, s, o)
		self:eye(bone, x + sp, y, z, s, o)
	end
	if o.brow ~= false then
		local bc = o.browColor or DARK
		local ang = (o.brow or 0.4) * 18
		local by = y + s / 2 + 1.0 + (o.browUp or 0)
		if o.cyclops then
			self:box(bone, { s * 1.3 + 2, 0.9, 0.9 }, { x, by + 0.6, z - 0.5 }, bc, { role = "face" })
		else
			self:box(bone, { s + 0.4, 0.7, 0.7 }, { x - sp, by, z - 0.5 }, bc, { role = "face", rot = { 0, 0, -ang } })
			self:box(bone, { s + 0.4, 0.7, 0.7 }, { x + sp, by, z - 0.5 }, bc, { role = "face", rot = { 0, 0, ang } })
		end
	end
	if o.mouth then
		self:mouth(bone, x, o.mouthY or (y - s / 2 - 1.6), z - (o.mouthOut or 0), o.mouthW or 3, o.mouth)
	end
	if o.blush then
		local bl = Color3.fromRGB(255, 140, 160)
		self:box(bone, { 1.4, 0.7, 0.3 }, { x - sp - s * 0.6, y - s / 2 - 0.8, z - 0.15 }, bl, { role = "face" })
		self:box(bone, { 1.4, 0.7, 0.3 }, { x + sp + s * 0.6, y - s / 2 - 0.8, z - 0.15 }, bl, { role = "face" })
	end
end

function Ctx:mouth(bone, x, y, z, w, style)
	local dark = Color3.fromRGB(70, 22, 30)
	local o = { role = "face" }
	if style == "smile" then
		self:box(bone, { w, 0.8, 0.5 }, { x, y, z - 0.25 }, dark, o)
		self:box(bone, { 0.8, 0.9, 0.5 }, { x - w / 2, y + 0.55, z - 0.25 }, dark, o)
		self:box(bone, { 0.8, 0.9, 0.5 }, { x + w / 2, y + 0.55, z - 0.25 }, dark, o)
	elseif style == "open" then
		self:box(bone, { w, w * 0.55, 0.5 }, { x, y, z - 0.25 }, dark, o)
		self:box(bone, { w * 0.6, w * 0.22, 0.5 }, { x, y - w * 0.14, z - 0.3 }, Color3.fromRGB(240, 110, 120), o)
	elseif style == "teeth" then
		self:box(bone, { w, w * 0.45, 0.5 }, { x, y, z - 0.25 }, dark, o)
		self:box(bone, { w - 0.4, w * 0.15, 0.5 }, { x, y + w * 0.13, z - 0.3 }, WHITE, o)
	elseif style == "fangs" then
		self:box(bone, { w, 0.8, 0.5 }, { x, y, z - 0.25 }, dark, o)
		self:box(bone, { 0.6, 0.9, 0.45 }, { x - w / 3, y - 0.75, z - 0.3 }, WHITE, o)
		self:box(bone, { 0.6, 0.9, 0.45 }, { x + w / 3, y - 0.75, z - 0.3 }, WHITE, o)
	elseif style == "o" then
		self:box(bone, { w * 0.5, w * 0.5, 0.5 }, { x, y, z - 0.25 }, dark, o)
	elseif style == "grin" then
		self:box(bone, { w, 1.4, 0.5 }, { x, y, z - 0.25 }, dark, o)
		self:box(bone, { w - 0.6, 0.6, 0.5 }, { x, y + 0.25, z - 0.3 }, WHITE, o)
		self:box(bone, { 0.8, 0.9, 0.5 }, { x - w / 2 - 0.3, y + 0.7, z - 0.25 }, dark, o)
		self:box(bone, { 0.8, 0.9, 0.5 }, { x + w / 2 + 0.3, y + 0.7, z - 0.25 }, dark, o)
	elseif style == "w" then -- boca de gato :3
		self:box(bone, { 1.2, 0.7, 0.5 }, { x - 0.6, y, z - 0.25 }, dark, o)
		self:box(bone, { 1.2, 0.7, 0.5 }, { x + 0.6, y, z - 0.25 }, dark, o)
		self:box(bone, { 0.6, 0.7, 0.5 }, { x - 1.35, y + 0.4, z - 0.25 }, dark, o)
		self:box(bone, { 0.6, 0.7, 0.5 }, { x + 1.35, y + 0.4, z - 0.25 }, dark, o)
	else -- "flat"
		self:box(bone, { w, 0.7, 0.5 }, { x, y, z - 0.25 }, dark, o)
	end
end

-- ===== Extremidades =====
-- Pierna desde la cadera hasta el suelo. o = {d, foot=color|false, toes, shoe=color, hoof=color, claw}
function Ctx:leg(name, parent, hip, w, c, o)
	o = o or {}
	hip = v3(hip)
	local d = o.d or w
	self:bone(name, parent, hip)
	local bottom = o.bottom or 0.6
	local len = hip.Y - bottom
	self:box(name, { w, len, d }, { hip.X, hip.Y - len / 2, hip.Z }, c)
	if o.shoe then
		local sc = col(o.shoe)
		self:box(name, { w + 0.9, 1.5, d + 2.2 }, { hip.X, 0.95, hip.Z - 0.8 }, sc)
		self:box(name, { w + 1.1, 0.6, d + 2.5 }, { hip.X, 0.3, hip.Z - 0.9 }, o.sole or WHITE)
		self:box(name, { w + 1, 0.5, 1.1 }, { hip.X, 1.2, hip.Z - 1.4 }, o.lace or WHITE)
		self:box(name, { w + 1, 0.4, d + 0.6 }, { hip.X, 1.8, hip.Z + 0.1 }, o.cuff or shade(sc, 0.75))
	elseif o.hoof then
		self:box(name, { w + 0.4, 1.4, d + 0.4 }, { hip.X, 0.7, hip.Z }, o.hoof)
	elseif o.foot ~= false then
		local fc = col(o.foot or c)
		local fd = d + (o.long or 1.2)
		self:box(name, { w + 0.6, 1, fd }, { hip.X, 0.5, hip.Z - (fd - d) / 2 }, fc)
		if o.toes then
			local tw = (w + 0.6) / 3
			for i = -1, 1 do
				self:box(name, { tw * 0.8, 0.8, 0.9 }, { hip.X + i * tw, 0.4, hip.Z - (fd - d) - d / 2 - 0.3 }, o.claw or fc)
			end
		end
	end
end

-- Brazo que cuelga del hombro, un poco abierto. o = {out=grados, hand=color, len, fingers, item=function(ctx, bone, handPos)}
function Ctx:arm(name, parent, sh, w, len, c, o)
	o = o or {}
	sh = v3(sh)
	self:bone(name, parent, sh)
	local s = sh.X >= 0 and 1 or -1
	local ang = (o.out or 14) * s
	local a = math.rad(ang)
	local frame = CFrame.new(sh) * CFrame.Angles(0, 0, a)
	self:box(name, { w, len, w }, { 0, -len / 2, 0 }, c, { frame = frame })
	local hc = o.hand or c
	self:box(name, { w + 0.8, w + 0.6, w + 0.8 }, { 0, -len - 0.4, 0 }, hc, { frame = frame })
	if o.fingers then
		for i = -1, 1, 2 do
			self:box(name, { 0.7, 1.1, 0.7 }, { i * 0.6, -len - 1.4, -0.3 }, hc, { frame = frame })
		end
		self:box(name, { 0.7, 0.9, 0.7 }, { 0, -len - 0.4, -(w + 0.8) / 2 - 0.3 }, hc, { frame = frame })
	end
	if o.item then
		o.item(self, name, frame * CFrame.new(0, -len - 0.4, 0))
	end
end

-- Oreja con hueso propio (para que se mueva). kind: "long", "pointy", "round", "big", "droopy"
function Ctx:ear(name, parent, base, kind, c, inner, side)
	base = v3(base)
	self:bone(name, parent, base)
	local tilt = (side or math.sign(base.X)) * -12
	local f = CFrame.new(base) * CFrame.Angles(0, 0, math.rad(tilt))
	inner = inner and col(inner) or nil
	if kind == "long" then
		self:box(name, { 2.2, 8, 1.2 }, { 0, 4, 0 }, c, { frame = f })
		if inner then self:box(name, { 1.2, 6, 0.4 }, { 0, 4.2, -0.7 }, inner, { frame = f, role = "detail" }) end
	elseif kind == "pointy" or kind == "big" then
		local k = kind == "big" and 1.9 or 1
		self:box(name, { 3.2 * k, 1.4 * k, 1.2 }, { 0, 0.7 * k, 0 }, c, { frame = f })
		self:box(name, { 2.2 * k, 1.4 * k, 1.2 }, { 0, 2.1 * k, 0 }, c, { frame = f })
		self:box(name, { 1.1 * k, 1.3 * k, 1.2 }, { 0, 3.4 * k, 0 }, c, { frame = f })
		if inner then
			self:box(name, { 1.6 * k, 2.2 * k, 0.4 }, { 0, 1.5 * k, -0.7 }, inner, { frame = f, role = "detail" })
		end
	elseif kind == "droopy" then
		local fd = CFrame.new(base) * CFrame.Angles(0, 0, math.rad((side or math.sign(base.X)) * 70))
		self:box(name, { 2.4, 5, 1.2 }, { 0, -2.2, 0 }, c, { frame = fd })
	else -- round
		self:box(name, { 2.8, 2.8, 1.2 }, { 0, 1.2, 0 }, c, { frame = f })
		if inner then self:box(name, { 1.6, 1.6, 0.4 }, { 0, 1.2, -0.7 }, inner, { frame = f, role = "detail" }) end
	end
end

-- Ala con plumas o membrana. side 1 = derecha (+X), -1 = izquierda. o = {len, rows, c2, up (grados), membrane, neon}
function Ctx:wing(name, parent, base, side, c, o)
	o = o or {}
	base = v3(base)
	self:bone(name, parent, base)
	local f = CFrame.new(base) * CFrame.Angles(0, 0, math.rad((o.up or 25) * side))
	local len, rows = o.len or 8, o.rows or 3
	local c2 = o.c2 or shade(c, 1.25)
	for i = 0, rows - 1 do
		local l = len - i * (len / (rows + 1))
		local cc = (i % 2 == 0) and c or c2
		self:box(name, { l, 0.8, 2.4 }, { side * l / 2, -i * 0.35, i * 2.1 }, cc, { frame = f, neon = o.neon and i == rows - 1 })
	end
	if o.membrane then
		self:box(name, { len + 0.6, 1, 1 }, { side * (len + 0.6) / 2, 0.5, -1 }, o.spar or shade(c, 0.6), { frame = f, role = "detail" })
		for i = 1, 3 do
			self:box(name, { 0.8, 0.8, rows * 2.1 + 1 }, { side * len * i / 3.3, 0.4, rows * 0.9 }, o.spar or shade(c, 0.6), { frame = f, role = "detail" })
		end
	end
end

-- Cola encadenada: lista de segmentos {size, pos} relativos a la base, todo en un hueso.
function Ctx:tail(name, parent, base, segs, c, o)
	o = o or {}
	base = v3(base)
	self:bone(name, parent, base)
	for i, s in ipairs(segs) do
		local cc = s[3] or c
		self:box(name, s[1], base + v3(s[2]), cc, { neon = s.neon, role = s.role, rot = s.rot, mat = s.mat, alpha = s.alpha })
	end
end

-- Cuerno en espiral (piezas apiladas que giran y se estrechan).
function Ctx:horn(bone, base, height, w, c, o)
	o = o or {}
	base = v3(base)
	local n = o.n or 5
	local tilt = o.tilt or { 0, 0, 0 }
	local f = CFrame.new(base) * CFrame.Angles(math.rad(tilt[1]), math.rad(tilt[2]), math.rad(tilt[3]))
	for i = 0, n - 1 do
		local k = 1 - i / n * 0.75
		self:box(bone, { w * k, height / n + 0.15, w * k }, { 0, (i + 0.5) * height / n, 0 }, (o.c2 and i % 2 == 1) and o.c2 or c, {
			frame = f * CFrame.Angles(0, math.rad(i * (o.twist or 22)), 0), role = o.role or "detail", neon = o.neon, mat = o.mat,
		})
	end
end

-- Termina el modelo: suelda piezas a sus huesos, desancla y guarda los datos en atributos.
function Ctx:finish(meta)
	local m = self.model
	for _, rec in ipairs(self.parts) do
		local p, bn = rec[1], rec[2]
		local w = Instance.new("WeldConstraint")
		w.Part0 = self.bones[bn] or self.bones.Root
		w.Part1 = p
		w.Parent = p
	end
	for name, b in pairs(self.bones) do
		if name ~= "Root" then b.Anchored = false end
	end
	for _, rec in ipairs(self.parts) do rec[1].Anchored = false end
	m:SetAttribute("Piezas", #self.parts)
	m:SetAttribute("Triangulos", #self.parts * 12)
	for k, v in pairs(meta or {}) do
		if k ~= "Scale" then m:SetAttribute(k, v) end
	end
	local sc = meta and meta.Scale or 1
	if sc ~= 1 then m:ScaleTo(sc) end
	m:SetAttribute("Escala", sc)
	return m
end

return PetBuilder
