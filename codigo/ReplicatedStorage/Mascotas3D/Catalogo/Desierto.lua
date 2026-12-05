local W = Color3.new(1, 1, 1)
local function nemes(c, bone, cx, topY, z0, w, d, h)
	-- Tocado de faraón: casquete y dos caídas laterales a rayas azules y doradas.
	local blue, gold = "#2B4FA8", "#F2C230"
	c:rbox(bone, { w + 1.2, 2, d + 1 }, { cx, topY + 0.6, z0 + d / 2 }, gold, { bevel = 0.5 })
	for i = 0, math.floor(h / 1.2) - 1 do
		local cc = (i % 2 == 0) and blue or gold
		for _, s in ipairs({ -1, 1 }) do
			c:box(bone, { 1.4, 1.2, d * 0.75 }, { cx + s * (w / 2 + 0.5), topY - 0.4 - i * 1.2, z0 + d * 0.45 }, cc, { role = "detail" })
		end
	end
	for i = -2, 2 do
		c:box(bone, { 1, 0.6, 0.5 }, { cx + i * 1.6, topY + 1.2, z0 - 0.3 }, blue, { role = "detail" })
	end
	-- Cobra dorada en la frente
	c:box(bone, { 1, 2, 0.8 }, { cx, topY + 1.4, z0 - 0.6 }, gold, { role = "detail" })
	c:box(bone, { 1.6, 0.9, 0.8 }, { cx, topY + 2.5, z0 - 0.6 }, gold, { role = "detail" })
end

return {
	["Escorpión"] = { rarity = "Comun", anim = "crawl", build = function(c, A, B)
		local col = "#D9A55B"
		local k = A.bug(c, { col = col, tileCol = "#E8B970", headCol = "#E1AE66", legH = 2.5, bw = 9, bh = 4.5, bl = 10, pairs = 4,
			face = { brow = 0.7, mouth = "fangs", mouthW = 2.4, iris = Color3.fromRGB(255, 80, 60) } })
		-- Pinzas
		for _, s in ipairs({ -1, 1 }) do
			local name = s < 0 and "ArmL" or "ArmR"
			c:bone(name, "Body", { s * (k.bw / 2 - 0.5), k.by, -k.bl / 2 })
			c:box(name, { 1.4, 1.4, 4 }, { s * (k.bw / 2 + 1), k.by, -k.bl / 2 - 2 }, col, { rot = { 0, s * 25, 0 } })
			c:box(name, { 3, 2.4, 2.6 }, { s * (k.bw / 2 + 2.2), k.by + 0.2, -k.bl / 2 - 4.6 }, "#C98F45")
			c:box(name, { 1, 1.2, 2.4 }, { s * (k.bw / 2 + 1.6), k.by + 0.6, -k.bl / 2 - 6.8 }, "#C98F45")
			c:box(name, { 1, 1, 2.4 }, { s * (k.bw / 2 + 2.9), k.by - 0.2, -k.bl / 2 - 6.6 }, "#C98F45")
		end
		-- Cola curvada con aguijón
		c:tail("Tail", "Body", { 0, k.by + 0.5, k.bl / 2 }, {
			{ { 2.6, 2.4, 2.6 }, { 0, 0.4, 1.2 } },
			{ { 2.4, 2.4, 2.4 }, { 0, 2.4, 2.4 } },
			{ { 2.2, 2.4, 2.2 }, { 0, 4.6, 2.6 } },
			{ { 2, 2.2, 2 }, { 0, 6.6, 1.6 } },
			{ { 2, 2, 2 }, { 0, 7.8, 0 } },
			{ { 1.4, 1.4, 2 }, { 0, 7.4, -1.8 }, "#8C1D2A" },
			{ { 0.8, 1.6, 0.8 }, { 0, 6.4, -2.6 }, "#3A1015" },
		}, col)
	end },

	["Camello"] = { rarity = "Comun", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#D2A26A", tileCol = "#DDB27E", legH = 6, bw = 8, bh = 7, bl = 12, neck = 6, hw = 6.5, hh = 5.5, hl = 8,
			snout = "#E7C08F", snoutL = 2, snoutW = 0.75, ears = "round", earX = 0.38, hoof = "#5A4030", tail = "thin", tailTip = "#5A4030",
			iris = Color3.fromRGB(110, 70, 40), face = { brow = -0.3, mouth = "smile", mouthW = 3 } })
		-- Jorobas y manta roja con borde dorado
		c:rbox("Body", { 5, 3.6, 4 }, { 0, k.by + k.bh / 2 + 1.4, -2.4 }, "#D2A26A", { tiles = { faces = "LRT", step = 2 } })
		c:rbox("Body", { 5, 3.2, 4 }, { 0, k.by + k.bh / 2 + 1.2, 3 }, "#D2A26A", { tiles = { faces = "LRT", step = 2 } })
		c:box("Body", { k.bw + 0.6, 2.4, 2.4 }, { 0, k.by + k.bh / 2 - 0.4, 0.3 }, "#D62839", { role = "detail" })
		c:box("Body", { k.bw + 0.8, 0.6, 2.6 }, { 0, k.by + k.bh / 2 - 1.6, 0.3 }, "#F2C230", { role = "detail" })
	end },

	["Fénec"] = { rarity = "Raro", anim = "walk4", build = function(c, A, B)
		A.quad(c, { col = "#F1D3A1", tileCol = "#F8E0B8", belly = "#FFF8EC", legH = 3, bw = 7, bh = 6, bl = 9, hw = 8, hh = 7, hl = 6,
			ears = "big", earIn = "#FFC9B5", earX = 0.32, snout = "#FFF8EC", snoutL = 2, tail = "bushy", tailTip = "#6B4B2E",
			iris = Color3.fromRGB(70, 45, 25), face = { brow = 0.2, mouth = "w", blush = true } })
	end },

	["Esfinge"] = { rarity = "Epico", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#E0B46A", tileCol = "#ECC583", legH = 3.5, bw = 9, bh = 7, bl = 13, hw = 8, hh = 8.5, hl = 7, headFwd = 0.5,
			tail = "thin", tailTip = "#9C6B2E", toes = true, foot = "#D5A75C",
			iris = Color3.fromRGB(40, 110, 255), face = { brow = 0.5, mouth = "flat", mouthW = 2.4, mouthY = 0 } })
		nemes(c, "Head", 0, k.hy + k.hh / 2, k.fz, k.hw, k.hl, 7)
		-- Barba ceremonial
		c:box("Head", { 1.6, 3, 1.2 }, { 0, k.hy - k.hh / 2 - 1.2, k.fz + 0.2 }, "#2B4FA8", { role = "detail" })
		c:box("Head", { 1.8, 0.6, 1.3 }, { 0, k.hy - k.hh / 2 - 0.6, k.fz + 0.2 }, "#F2C230", { role = "detail" })
	end },

	["Escarabajo Sol"] = { rarity = "Legendario", anim = "crawl", build = function(c, A, B)
		local k = A.bug(c, { col = "#1E7F6E", tileCol = "#2FA88F", headCol = "#16594E", legH = 3, bw = 10, bh = 6, bl = 11,
			legCol = "#0E3B33", face = { brow = 0.5, mouth = "smile", iris = Color3.fromRGB(255, 200, 40) } })
		-- Línea del caparazón y bordes dorados
		c:box("Body", { 0.6, 0.8, k.bl - 1 }, { 0, k.by + k.bh / 2 + 0.3, 0 }, "#FFC83D", { role = "detail" })
		c:box("Body", { k.bw + 0.4, 0.8, 0.8 }, { 0, k.by + k.bh / 2 - 0.2, -k.bl / 2 + 0.3 }, "#FFC83D", { role = "detail" })
		-- Cuerno dorado
		c:box("Head", { 1.2, 3.4, 1.2 }, { 0, k.by + 4.6, k.hzc - 1 }, "#FFC83D", { role = "detail", rot = { -20, 0, 0 } })
		c:box("Head", { 2.2, 1, 1 }, { 0, k.by + 6.2, k.hzc - 1.6 }, "#FFC83D", { role = "detail" })
		-- Sol flotante con rayos (gira con el hueso Orbit)
		c:bone("Orbit", "Body", { 0, k.by + 9, 1 })
		c:rbox("Orbit", { 5, 5, 1.6 }, { 0, k.by + 9, 1 }, "#FFB21E", { neon = true, bevel = 0.8 })
		A.ring(c, "Orbit", { 0, k.by + 9, 1 }, 4.2, 8, { 1.6, 0.8, 0.8 }, "#FFE14D", { neon = true })
	end },

	["Faraón Momia"] = { rarity = "Mitico", anim = "biped", build = function(c, A, B)
		local band = "#E9DFC6"
		local k = A.biped(c, { col = band, tileCol = "#D4C7A8", tileStep = 2, bw = 10, bh = 13, bd = 7, legH = 5, legCol = band, foot = "#D4C7A8", toes = true,
			armCol = band, hand = "#D4C7A8", armOut = 10,
			face = { brow = 0.6, mouth = "teeth", iris = Color3.fromRGB(80, 255, 120), glow = true, spacing = 2.4, eye = 2.3 },
			itemR = function(c, bone, f) -- cayado dorado y azul
				for i = 0, 5 do c:box(bone, { 0.9, 1.4, 0.9 }, { 0, 3.5 - i * 1.4, -0.4 }, (i % 2 == 0) and "#F2C230" or "#2B4FA8", { frame = f, role = "detail" }) end
				c:box(bone, { 0.9, 0.9, 2.2 }, { 0, 4.6, -1.2 }, "#F2C230", { frame = f, role = "detail" })
				c:box(bone, { 0.9, 1.6, 0.9 }, { 0, 3.8, -2.4 }, "#F2C230", { frame = f, role = "detail" })
			end })
		nemes(c, "Body", 0, k.top, k.fz, k.bw, k.bd, 6)
		-- Collar ancho (usekh) azul y dorado
		for i, cc in ipairs({ "#2B4FA8", "#F2C230", "#2BB0A8" }) do
			c:box("Body", { k.bw + 0.6, 0.8, k.bd + 0.6 }, { 0, k.hip + k.bh * 0.42 - i * 0.8, 0 }, cc, { role = "detail" })
		end
		-- Vendas sueltas en diagonal
		c:box("Body", { k.bw * 0.8, 0.8, 0.5 }, { -0.6, k.fy + 2.3, k.fz - 1.1 }, "#F7F1E1", { rot = { 0, 0, -18 } })
		c:box("Body", { 0.8, 3, 0.5 }, { k.bw / 2 - 1, k.hip + 2, k.fz - 0.3 }, "#F7F1E1")
	end },
}
