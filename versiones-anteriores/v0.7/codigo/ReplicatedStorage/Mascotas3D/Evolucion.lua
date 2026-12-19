-- Evolucion: genera las fases 2 y 3 de cualquier mascota a partir de SU MISMA receta del catálogo.
-- Así las tres fases se parecen (misma cara, colores y forma) y solo cambia lo que en Pokémon
-- cambia al evolucionar:
--   · Proporciones: patas y cuerpo más largos, la cabeza no crece → se ve más "adulta".
--   · Expresión: cejas más bajas y boca más atrevida.
--   · Fase 2: cresta en la cabeza y collar del color del bioma.
--   · Fase 3: corona de pinchos, placas en los hombros, pinchos en la espalda, marcas de neón,
--             emblema en el pecho y un anillo de luz que gira (hueso Orbit, lo anima PetAnimator).
local Evolucion = {}

-- Colores por bioma: { principal, armadura, brillo }
Evolucion.Palette = {
	Pradera  = { "#FFD34D", "#3DAA4F", "#FFF27A" },
	Desierto = { "#F2B632", "#2B59C3", "#5CE1FF" },
	Tundra   = { "#9BE7FF", "#3A7BD5", "#C8F7FF" },
	Volcan   = { "#2B2024", "#FF6A1A", "#FF9A2A" },
	Cosmos   = { "#8A5CFF", "#2B1B5C", "#D0A8FF" },
	Quimeras = { "#28E6AA", "#1B6E5A", "#7DFFD9" },
}

-- Cuánto se estira cada medida en cada fase
local GROW = {
	[2] = { leg = 1.15, len = 1.08, body = 1.08, wide = 1.05, brow = 0.25, wing = 1.2 },
	[3] = { leg = 1.3, len = 1.16, body = 1.16, wide = 1.1, brow = 0.5, wing = 1.45 },
}

local function copy(t)
	local r = {}
	for k, v in pairs(t or {}) do r[k] = v end
	return r
end

local function bolder(face, g, stage)
	face = copy(face)
	face.brow = math.min(1, (face.brow or 0.3) + g.brow)
	if stage >= 3 and (face.mouth == nil or face.mouth == "w" or face.mouth == "smile") then
		face.mouth = "grin"
	end
	return face
end

-- Devuelve una copia de PetArchetypes que estira los parámetros y apunta qué arquetipo y medidas salieron.
function Evolucion.Wrap(A, stage)
	local g = GROW[stage]
	local W = setmetatable({}, { __index = A })
	W.used = nil
	local function rec(kind, k)
		if not W.used then W.used = { kind = kind, k = k } end
		return k
	end
	W.quad = function(c, p)
		p = copy(p)
		p.legH = (p.legH or 4) * g.leg
		p.bl = (p.bl or 11) * g.len
		p.bh = (p.bh or 7) * g.body
		p.bw = (p.bw or 8) * g.wide
		if p.face ~= false then p.face = bolder(p.face, g, stage) end
		return rec("quad", A.quad(c, p))
	end
	W.biped = function(c, p)
		p = copy(p)
		p.legH = (p.legH or 5) * g.leg
		p.bh = (p.bh or 12) * g.body
		p.bw = (p.bw or 9) * g.wide
		if p.armLen then p.armLen = p.armLen * g.body end
		if p.face ~= false then p.face = bolder(p.face, g, stage) end
		return rec("biped", A.biped(c, p))
	end
	W.bird = function(c, p)
		p = copy(p)
		p.legH = (p.legH or 2.5) * g.leg
		p.bh = (p.bh or 9) * g.body
		p.bd = (p.bd or 8) * g.len
		p.wingLen = (p.wingLen or 4.5) * g.wing
		p.face = bolder(p.face, g, stage)
		return rec("bird", A.bird(c, p))
	end
	W.bug = function(c, p)
		p = copy(p)
		p.legH = (p.legH or 3) * g.leg
		p.bl = (p.bl or 10) * g.len
		p.bw = (p.bw or 9) * g.wide
		p.bh = (p.bh or 5) * g.body
		if p.face ~= false then p.face = bolder(p.face, g, stage) end
		return rec("bug", A.bug(c, p))
	end
	W.floater = function(c, p)
		p = copy(p)
		if p.face ~= false then p.face = bolder(p.face, g, stage) end
		return rec("floater", A.floater(c, p))
	end
	return W
end

-- Medidas comunes a partir del arquetipo usado:
-- head = hueso de la cabeza, headTop/headZ/headW = encima de la cabeza; body*, front = cara delantera del cuerpo.
local function anchors(c, used)
	local k, kind = used and used.k, used and used.kind
	if kind == "quad" then
		return { head = "Head", headTop = k.hy + k.hh / 2, headZ = k.hz, headW = k.hw, headL = k.hl,
			bodyY = k.by, bodyTop = k.by + k.bh / 2, bodyW = k.bw, bodyH = k.bh, bodyL = k.bl, front = -k.bl / 2,
			shoulderZ = -k.bl / 2 + 2, kind = kind }
	elseif kind == "biped" then
		local headTop = k.top
		return { head = k.hb, headTop = headTop, headZ = 0, headW = k.hw, headL = k.bd,
			bodyY = k.by, bodyTop = k.by + k.bh / 2, bodyW = k.bw, bodyH = k.bh, bodyL = k.bd, front = -k.bd / 2,
			shoulderZ = 0, kind = kind }
	elseif kind == "bird" then
		return { head = "Head", headTop = k.by + k.bh / 2, headZ = 0, headW = k.bw, headL = k.bd,
			bodyY = k.by, bodyTop = k.by + k.bh / 2, bodyW = k.bw, bodyH = k.bh, bodyL = k.bd, front = k.fz,
			shoulderZ = 0, kind = kind, noBack = true }
	elseif kind == "bug" then
		return { head = "Head", headTop = k.by + 0.8 + (k.bh + 2) / 2, headZ = k.hzc, headW = k.hw, headL = 4,
			bodyY = k.by, bodyTop = k.by + k.bh / 2, bodyW = k.bw, bodyH = k.bh, bodyL = k.bl, front = -k.bl / 2,
			shoulderZ = -k.bl / 2 + 2, kind = kind }
	elseif kind == "floater" then
		local s = k.s
		return { head = "Head", headTop = k.y + s[2] / 2, headZ = 0, headW = s[1], headL = s[3],
			bodyY = k.y, bodyTop = k.y + s[2] / 2, bodyW = s[1], bodyH = s[2], bodyL = s[3], front = k.fz,
			shoulderZ = 0, kind = kind, noBack = true }
	end
	-- Sin arquetipo: caja que envuelve todas las piezas (en vóxeles)
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, r in ipairs(c.parts) do
		local p = r[1]
		local a, b = p.Position - p.Size / 2, p.Position + p.Size / 2
		lo, hi = lo:Min(a), hi:Max(b)
	end
	lo, hi = lo / 0.2, hi / 0.2
	return { head = c.bones.Head and "Head" or "Body", headTop = hi.Y, headZ = (lo.Z + hi.Z) / 2, headW = hi.X - lo.X,
		headL = hi.Z - lo.Z, bodyY = (lo.Y + hi.Y) / 2, bodyTop = hi.Y, bodyW = hi.X - lo.X, bodyH = hi.Y - lo.Y,
		bodyL = hi.Z - lo.Z, front = lo.Z, shoulderZ = 0, kind = "box", noBack = true }
end

-- Añade los adornos de la fase. Todo con role "detail" (se ve en dorado/arcoíris) o "fx" (neón, no se recolorea).
function Evolucion.Decorate(c, used, def, stage)
	if stage < 2 then return end
	local pal = Evolucion.Palette[def.group] or Evolucion.Palette.Quimeras
	local acc, armor, glow = pal[1], pal[2], pal[3]
	local a = anchors(c, used)
	local body = c.bones.Body and "Body" or "Root"
	local head = c.bones[a.head] and a.head or body
	local ht, hz = a.headTop, a.headZ

	if stage == 2 then
		-- Cresta: 3 bloques en fila sobre la cabeza
		for i, h in ipairs({ 2, 3, 2 }) do
			c:box(head, { 1.4, h, 1.4 }, { 0, ht + h / 2 - 0.2, hz + (i - 2) * 1.5 }, acc, { role = "detail", rot = { (i - 2) * -14, 0, 0 } })
		end
		-- Rayas del color del bioma a los lados del cuerpo (como un "tigre" de su mundo)
		local sx = a.bodyW / 2 + 0.2
		for _, s in ipairs({ -1, 1 }) do
			if a.kind == "quad" or a.kind == "bug" then
				for j = -1, 1 do
					c:box(body, { 0.5, a.bodyH * 0.55, 1 }, { s * sx, a.bodyY + 0.6, j * a.bodyL * 0.22 }, acc, { role = "detail", rot = { j * 10, 0, 0 } })
				end
			elseif a.kind == "biped" then
				for j = 0, 1 do
					c:box(body, { 0.5, 1, a.bodyL * 0.6 }, { s * sx, a.bodyY + a.bodyH * (0.05 - j * 0.22), 0 }, acc, { role = "detail" })
				end
			end
		end
		-- Collar / fajín
		if a.kind == "quad" or a.kind == "bug" then
			c:box(body, { a.bodyW + 0.6, 1.2, 1.4 }, { 0, a.bodyY + 0.6, a.front + 1.6 }, acc, { role = "detail" })
			c:box(body, { 1.4, 1.4, 0.6 }, { 0, a.bodyY - 0.4, a.front - 0.1 }, glow, { neon = true })
		else
			c:box(body, { a.bodyW + 0.4, 1, 1 }, { 0, a.bodyY + a.bodyH * 0.18, a.front - 0.2 }, acc, { role = "detail" })
			c:box(body, { 1.2, 1.2, 0.6 }, { 0, a.bodyY + a.bodyH * 0.18, a.front - 0.6 }, glow, { neon = true })
		end
		return
	end

	-- ===== FASE 3 =====
	-- Corona de 5 pinchos con punta de neón
	local spread = math.min(a.headW * 0.36, 3.6)
	for i = -2, 2 do
		local h = 2.8 - math.abs(i) * 0.55
		local x = i * spread / 2
		c:box(head, { 1.1, h, 1.1 }, { x, ht + h / 2 - 0.2, hz }, acc, { role = "detail", rot = { 0, 0, -i * 9 } })
		c:box(head, { 0.7, 0.7, 0.7 }, { x - i * 0.25, ht + h - 0.1, hz }, glow, { neon = true })
	end
	c:box(head, { spread * 2 + 1.4, 0.8, 1.6 }, { 0, ht + 0.2, hz }, armor, { role = "detail" })

	-- Pinchos en la espalda (los que tienen espalda)
	if not a.noBack then
		local n = a.kind == "biped" and 3 or 4
		for i = 1, n do
			local t = (i - 1) / math.max(1, n - 1)
			local h = 2.6 - t * 1.2
			local z = a.kind == "biped" and (a.bodyL / 2 + 0.3) or (-a.bodyL / 2 + 2 + t * (a.bodyL - 4))
			local y = a.kind == "biped" and (a.bodyTop - 1.5 - (i - 1) * 2.6) or a.bodyTop
			if a.kind == "biped" then
				c:box(body, { 1.2, 1.2, h }, { 0, y, z + h / 2 - 0.3 }, acc, { role = "detail", rot = { -30, 0, 0 } })
			else
				c:box(body, { 1.2, h, 1.4 }, { 0, y + h / 2 - 0.3, z }, acc, { role = "detail", rot = { 18, 0, 0 } })
			end
		end
	end

	-- Placas de los hombros y marcas de neón a los lados
	local sx = a.bodyW / 2 + 0.25
	for _, s in ipairs({ -1, 1 }) do
		if a.kind == "quad" or a.kind == "bug" then
			c:box(body, { 1, 2.6, 3.2 }, { s * sx, a.bodyY + 0.4, a.shoulderZ + 0.6 }, armor, { role = "detail" })
			c:box(body, { 0.4, 0.6, a.bodyL * 0.5 }, { s * (sx + 0.1), a.bodyY - a.bodyH * 0.15, a.bodyL * 0.1 }, glow, { neon = true })
		elseif a.kind == "biped" then
			c:box(body, { 2.6, 1.2, 3 }, { s * (a.bodyW / 2 + 0.6), a.bodyY + a.bodyH * 0.38, 0 }, armor, { role = "detail" })
			c:box(body, { 0.4, a.bodyH * 0.45, 0.6 }, { s * (sx + 0.05), a.bodyY, a.bodyL * 0.15 }, glow, { neon = true })
		else
			c:box(body, { 0.4, 0.6, a.bodyL * 0.45 }, { s * (sx + 0.05), a.bodyY - a.bodyH * 0.1, 0 }, glow, { neon = true })
		end
	end

	-- Emblema en el pecho (rombo de neón)
	local ey = (a.kind == "quad" or a.kind == "bug") and a.bodyY - 0.6 or a.bodyY + a.bodyH * 0.08
	c:box(body, { 2, 2, 0.6 }, { 0, ey, a.front - 0.35 }, armor, { role = "detail", rot = { 0, 0, 45 } })
	c:box(body, { 1.1, 1.1, 0.6 }, { 0, ey, a.front - 0.65 }, glow, { neon = true, rot = { 0, 0, 45 } })

	-- Anillo de luz que gira alrededor (si no tenía ya hueso Orbit)
	if not c.bones.Orbit then
		local y = math.max(1.2, a.bodyY - a.bodyH * 0.45)
		c:bone("Orbit", body, { 0, y, 0 })
		local r = math.max(a.bodyW, a.bodyL) * 0.5 + 3
		for i = 1, 8 do
			local ang = i / 8 * math.pi * 2
			c:box("Orbit", { 0.8, 0.8, 0.8 }, { math.cos(ang) * r, y, math.sin(ang) * r }, glow,
				{ neon = true, alpha = 0.15, rot = { 45, -math.deg(ang), 45 } })
		end
	end
end

return Evolucion
