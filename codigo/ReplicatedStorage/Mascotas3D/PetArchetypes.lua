-- Arquetipos: cuerpos base reutilizables (cuadrúpedo, bípedo, pájaro, bicho, flotante).
-- Cada uno devuelve "k", una tabla con las medidas clave para que el catálogo añada detalles encima.
local PetBuilder = require(script.Parent.PetBuilder)
local shade, col = PetBuilder.shade, PetBuilder.col
local A = {}

local function merge(a, b)
	local r = {}
	for k, v in pairs(a) do r[k] = v end
	for k, v in pairs(b or {}) do r[k] = v end
	return r
end
A.merge = merge

local function tileOpt(p, faces)
	if p.tiles == false then return nil end
	return { faces = faces, step = p.tileStep or 2.6, color = p.tileCol }
end

-- ================= CUADRÚPEDO =================
function A.quad(c, p)
	local legH = p.legH or 4
	local bw, bh, bl = p.bw or 8, p.bh or 7, p.bl or 11
	local by = legH + bh / 2 - 0.5
	c:bone("Body", "Root", { 0, by, 0 })
	c:rbox("Body", { bw, bh, bl }, { 0, by, 0 }, p.col, { tiles = tileOpt(p, "LRT"), mat = p.mat })
	if p.belly then
		c:box("Body", { bw - 2, 1, bl - 3 }, { 0, by - bh / 2 - 0.3, 0 }, p.belly, { role = "detail" })
		c:box("Body", { bw - 3, bh - 3, 1 }, { 0, by - 0.8, -bl / 2 - 0.3 }, p.belly, { role = "detail" })
	end
	local hw, hh, hl = p.hw or 8, p.hh or 7, p.hl or 7
	local neck = p.neck or 0
	local hy = by + bh / 2 + hh / 2 - 2.5 + neck
	local hz = -bl / 2 - hl / 2 + 2.5 - (p.headFwd or 0)
	c:bone("Head", "Body", { 0, by + bh / 2 - 1, -bl / 2 + 1.5 })
	if neck > 1 then
		c:box("Head", { hw * 0.55, hy - by, 3.4 }, { 0, (hy + by) / 2, -bl / 2 + 0.5 - (p.headFwd or 0) / 2 }, p.neckCol or p.col)
	end
	c:rbox("Head", { hw, hh, hl }, { 0, hy, hz }, p.headCol or p.col, { tiles = tileOpt(p, "LRT"), mat = p.mat })
	local fz = hz - hl / 2
	local k = { by = by, hy = hy, hz = hz, fz = fz, hw = hw, hh = hh, hl = hl, bw = bw, bh = bh, bl = bl, legH = legH }
	local mouthZ, mouthY = fz, hy - hh * 0.3
	if p.snout then
		local sl = p.snoutL or 2.4
		local sw, sh = hw * (p.snoutW or 0.55), hh * 0.38
		local sy = hy - hh * 0.25
		c:box("Head", { sw, sh, sl }, { 0, sy, fz - sl / 2 + 0.2 }, p.snout, { role = "detail" })
		c:box("Head", { 1.8, 1.1, 0.9 }, { 0, sy + sh / 2 - 0.4, fz - sl + 0.1 }, p.nose or Color3.fromRGB(35, 25, 30), { role = "face" })
		mouthZ, mouthY = fz - sl + 0.2, sy - sh / 2 + 0.6
		k.snoutZ = fz - sl
	end
	if p.face ~= false then
		local f = p.face or {}
		c:face("Head", merge({
			y = hy + 0.8, z = fz, spacing = hw * 0.25, eye = hw * 0.23, brow = 0.3,
			iris = p.iris, browColor = p.browCol,
		}, f))
		if f.mouth ~= false then
			c:mouth("Head", 0, f.mouthY or mouthY, mouthZ, f.mouthW or 2.6, f.mouth or "w")
		end
	end
	if p.ears then
		local ex, ey = hw * (p.earX or 0.3), hy + hh / 2 - 0.4
		c:ear("EarL", "Head", { -ex, ey, hz + 0.6 }, p.ears, p.earCol or p.col, p.earIn, -1)
		c:ear("EarR", "Head", { ex, ey, hz + 0.6 }, p.ears, p.earCol or p.col, p.earIn, 1)
	end
	local lw = p.legW or 2.4
	local lx, lzF, lzB = bw / 2 - lw / 2 - 0.4, -bl / 2 + lw / 2 + 0.8, bl / 2 - lw / 2 - 0.8
	local lo = { foot = p.foot, toes = p.toes ~= false and not p.hoof, hoof = p.hoof, long = p.footLong }
	local lc = p.legCol or p.col
	c:leg("LegFL", "Body", { -lx, legH + 0.6, lzF }, lw, lc, lo)
	c:leg("LegFR", "Body", { lx, legH + 0.6, lzF }, lw, lc, lo)
	c:leg("LegBL", "Body", { -lx, legH + 0.6, lzB }, lw, lc, lo)
	c:leg("LegBR", "Body", { lx, legH + 0.6, lzB }, lw, lc, lo)
	if p.tail then A.tail(c, p.tail, { 0, by + bh * 0.15, bl / 2 }, p.tailCol or p.col, p.tailTip) end
	return k
end

function A.tail(c, kind, base, tc, tip)
	local T = {
		bushy = { { { 3, 3, 3 }, { 0, 0, 1.5 } }, { { 4.2, 4.2, 4 }, { 0, 1, 4.5 } }, { { 3.6, 3.6, 3 }, { 0, 2, 7.5 } }, { { 2.6, 2.6, 2 }, { 0, 2.6, 9.6 }, tip } },
		cotton = { { { 3.6, 3.6, 2.6 }, { 0, 0, 1.2 }, tip or Color3.new(1, 1, 1) } },
		short = { { { 2.2, 2.6, 2 }, { 0, 0.6, 1 } }, { { 1.6, 1.6, 0.6 }, { 0, 0, 2.1 }, tip } },
		long = { { { 3.2, 3, 4 }, { 0, -0.6, 2 } }, { { 2.6, 2.4, 4 }, { 0, -1.1, 5.5 } }, { { 2, 1.8, 3.6 }, { 0, -1.4, 9 } }, { { 1.4, 1.2, 3 }, { 0, -1.6, 12 }, tip } },
		thin = { { { 1, 1, 4 }, { 0, 0.6, 2 } }, { { 1, 3, 1 }, { 0, 2, 4 } }, { { 2.2, 2.2, 2.2 }, { 0, 3.8, 4.2 }, tip } },
		curl = { { { 1.6, 1.6, 3 }, { 0, 0.5, 1.5 } }, { { 1.6, 3, 1.6 }, { 0, 2.2, 3 } }, { { 1.6, 1.6, 2 }, { 0, 3.6, 2 }, tip } },
		spade = { { { 3, 3, 4 }, { 0, -0.6, 2 } }, { { 2.2, 2.2, 4 }, { 0, -1, 5.5 } }, { { 1.6, 1.6, 3.6 }, { 0, -1.2, 9 } }, { { 4, 0.9, 3 }, { 0, -1.2, 12 }, tip }, { { 2.4, 0.9, 1.4 }, { 0, -1.2, 14 }, tip } },
	}
	c:tail("Tail", "Body", base, T[kind] or T.short, tc)
end

-- ================= BÍPEDO (estilo de la referencia) =================
function A.biped(c, p)
	local hip = p.legH or 5
	local bw, bh, bd = p.bw or 9, p.bh or 12, p.bd or 7
	local by = hip + bh / 2
	c:bone("Body", "Root", { 0, hip + 1, 0 })
	c:rbox("Body", { bw, bh, bd }, { 0, by, 0 }, p.col, { tiles = tileOpt(p, "FLRTB"), mat = p.mat, bevel = p.bevel })
	local top = hip + bh
	local headBone, fz, fy, hw = "Body", -bd / 2, top - (p.faceDrop or 4), bw
	if p.head then
		local h = p.head
		c:bone("Head", "Body", { 0, top, 0 })
		local hy = top + h.h / 2 - (h.sink or 0.5)
		c:rbox("Head", { h.w, h.h, h.d }, { 0, hy, h.z or 0 }, h.col or p.col, { tiles = tileOpt(p, "FLRTB"), mat = h.mat or p.mat })
		headBone, fz, fy, hw = "Head", (h.z or 0) - h.d / 2, hy + (h.eyeY or 0.6), h.w
		top = hy + h.h / 2
	end
	local k = { by = by, top = top, fz = fz, fy = fy, hb = headBone, bw = bw, bh = bh, bd = bd, hip = hip, hw = hw }
	if p.face ~= false then
		c:face(headBone, merge({ y = fy, z = fz, spacing = hw * 0.22, eye = hw * 0.24, brow = 0.5, mouth = "smile", browColor = p.browCol }, p.face))
	end
	if p.arms ~= false then
		local aw = p.armW or 1.8
		local shY = hip + bh * (p.shoulder or 0.62)
		local len = p.armLen or bh * 0.5
		local ao = { hand = p.hand, fingers = p.fingers ~= false, out = p.armOut or 16 }
		c:arm("ArmL", "Body", { -(bw / 2 + aw / 2), shY, 0 }, aw, len, p.armCol or p.col, merge(ao, { item = p.itemL }))
		c:arm("ArmR", "Body", { bw / 2 + aw / 2, shY, 0 }, aw, len, p.armCol or p.col, merge(ao, { item = p.itemR }))
	end
	if p.legs ~= false then
		local lw = p.legW or 2.2
		local lo = { shoe = p.shoe, foot = p.foot, toes = p.toes, claw = p.claw, d = p.legD }
		c:leg("LegL", "Body", { -bw * 0.24, hip + 0.8, 0 }, lw, p.legCol or p.col, lo)
		c:leg("LegR", "Body", { bw * 0.24, hip + 0.8, 0 }, lw, p.legCol or p.col, lo)
	end
	return k
end

-- ================= PÁJARO =================
function A.bird(c, p)
	local legH = p.legH or 2.5
	local bw, bh, bd = p.bw or 9, p.bh or 9, p.bd or 8
	local by = legH + bh / 2
	c:bone("Body", "Root", { 0, by, 0 })
	c:rbox("Body", { bw, bh, bd }, { 0, by, 0 }, p.col, { bevel = 1.5, tiles = tileOpt(p, "LRTB"), mat = p.mat })
	local fz = -bd / 2
	if p.belly then
		c:box("Body", { bw - 3, bh - 3.6, 1 }, { 0, by - 1.3, fz - 0.3 }, p.belly, { role = "detail" })
		fz = fz - 0.8
	end
	c:bone("Head", "Body", { 0, by + 1, 0 })
	local fy = by + bh * 0.2
	c:face("Head", merge({ y = fy, z = fz, spacing = bw * 0.22, eye = bw * 0.22, brow = 0.2, browColor = p.browCol }, p.face))
	local bk = col(p.beak or "#FFA12B")
	c:box("Head", { 2.8, 1.1, 2.2 }, { 0, fy - 2.5, fz - 1.1 }, bk, { role = "detail" })
	c:box("Head", { 2.2, 0.8, 1.6 }, { 0, fy - 3.3, fz - 0.8 }, shade(bk, 0.8), { role = "detail" })
	local wc = p.wingCol or shade(p.col, 0.9)
	local wo = { len = p.wingLen or 4.5, rows = p.wingRows or 2, up = p.wingUp or -62, c2 = p.wingCol2, neon = p.wingNeon }
	c:wing("WingL", "Body", { -bw / 2 + 0.2, by + 1.2, -0.5 }, -1, wc, wo)
	c:wing("WingR", "Body", { bw / 2 - 0.2, by + 1.2, -0.5 }, 1, wc, wo)
	local lc = col(p.legCol or "#FF9A1F")
	c:leg("LegL", "Body", { -bw * 0.22, legH + 0.6, 0 }, 1, lc, { foot = lc, toes = true, long = 1.6 })
	c:leg("LegR", "Body", { bw * 0.22, legH + 0.6, 0 }, 1, lc, { foot = lc, toes = true, long = 1.6 })
	if p.tailFeathers ~= false then
		local tc = p.tailCol or shade(p.col, 0.85)
		c:tail("Tail", "Body", { 0, by - 1, bd / 2 }, {
			{ { 1.6, 1, 3 }, { -1.4, 0.6, 1.2 }, nil, rot = { 25, -15, 0 } },
			{ { 1.6, 1, 3.6 }, { 0, 0.9, 1.4 }, nil, rot = { 25, 0, 0 } },
			{ { 1.6, 1, 3 }, { 1.4, 0.6, 1.2 }, nil, rot = { 25, 15, 0 } },
		}, tc)
	end
	return { by = by, fy = fy, fz = fz, bw = bw, bh = bh, bd = bd, legH = legH }
end

-- ================= BICHO (6 patas) =================
function A.bug(c, p)
	local legH = p.legH or 3
	local bw, bh, bl = p.bw or 9, p.bh or 5, p.bl or 10
	local by = legH + bh / 2
	c:bone("Body", "Root", { 0, by, 0 })
	c:rbox("Body", { bw, bh, bl }, { 0, by, 0 }, p.col, { tiles = tileOpt(p, "LRT"), mat = p.mat })
	c:bone("Head", "Body", { 0, by, -bl / 2 })
	local hw, hh = bw * 0.82, bh + 2
	local hzc = -bl / 2 - 1.6
	c:rbox("Head", { hw, hh, 4 }, { 0, by + 0.8, hzc }, p.headCol or p.col, { tiles = tileOpt(p, "FT") })
	local fz = hzc - 2
	c:face("Head", merge({ y = by + 1.4, z = fz, spacing = hw * 0.24, eye = hw * 0.26, brow = 0.4 }, p.face))
	local lc = p.legCol or shade(p.col, 0.7)
	for i = 1, (p.pairs or 3) do
		local z = -bl / 2 + i * bl / ((p.pairs or 3) + 1)
		for _, s in ipairs({ -1, 1 }) do
			local name = "Leg" .. (s < 0 and "L" or "R") .. i
			c:bone(name, "Body", { s * bw / 2, by - 0.5, z })
			c:box(name, { 3.6, 0.9, 0.9 }, { s * (bw / 2 + 1.5), by + 0.2, z }, lc, { rot = { 0, 0, s * 22 } })
			c:box(name, { 0.9, by + 0.6, 0.9 }, { s * (bw / 2 + 3.1), (by + 0.6) / 2, z }, lc)
		end
	end
	return { by = by, fz = fz, bw = bw, bh = bh, bl = bl, hw = hw, hzc = hzc }
end

-- ================= FLOTANTE =================
function A.floater(c, p)
	local s = p.size or { 10, 10, 10 }
	local y = p.y or 9
	c:bone("Body", "Root", { 0, y, 0 })
	c:rbox("Body", s, { 0, y, 0 }, p.col, { tiles = tileOpt(p, "FLRTB"), mat = p.mat, neon = p.neon, alpha = p.alpha, bevel = p.bevel, role = p.role })
	c:bone("Head", "Body", { 0, y, 0 })
	c:bone("Orbit", "Body", { 0, y, 0 })
	local fz = -s[3] / 2
	if p.face ~= false then
		c:face("Head", merge({ y = y + 1, z = fz, spacing = s[1] * 0.22, eye = s[1] * 0.24, brow = 0.3, mouth = "smile" }, p.face))
	end
	return { y = y, fz = fz, s = s }
end

-- Anillo de bloques (estrellas, discos, rayos). Normalmente en el hueso Orbit, que gira.
function A.ring(c, bone, center, radius, n, size, cc, o)
	o = o or {}
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local pos = Vector3.new(center[1] + math.cos(a) * radius, center[2] + (o.wave and math.sin(a * 3) * o.wave or 0), center[3] + math.sin(a) * radius)
		local ccol = type(cc) == "table" and cc[(i - 1) % #cc + 1] or cc
		c:box(bone, size, pos, ccol, { neon = o.neon, rot = { 0, -math.deg(a), o.tilt or 0 }, role = o.role or "fx", alpha = o.alpha, mat = o.mat })
	end
end

return A
