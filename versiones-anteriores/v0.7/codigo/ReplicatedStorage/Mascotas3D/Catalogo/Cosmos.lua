local W = Color3.new(1, 1, 1)
return {
	["Alien"] = { rarity = "Comun", anim = "biped", build = function(c, A, B)
		local k = A.biped(c, { col = "#BFC8D6", tileCol = "#D5DCE6", bw = 7, bh = 6, bd = 5, legH = 4, legW = 1.8, shoe = "#5A6170", armCol = "#BFC8D6", hand = "#7CE07A", armLen = 4.5,
			head = { w = 10, h = 9, d = 8, col = "#7CE07A", eyeY = 0 },
			face = { brow = false, mouth = "smile", mouthW = 2, eye = 3, spacing = 2.3, white = Color3.fromRGB(16, 16, 24), iris = false, pupil = false } })
		-- Brillos de los ojos y antenas
		for _, s in ipairs({ -1, 1 }) do
			c:box("Head", { 0.9, 0.9, 0.4 }, { s * 2.3 + 0.6, k.fy + 0.7, k.fz - 0.9 }, W, { role = "face" })
			c:box("Head", { 0.7, 3.2, 0.7 }, { s * 2.4, k.top + 1.4, 0 }, "#5CC85A", { rot = { 0, 0, -s * 15 } })
			c:box("Head", { 1.6, 1.6, 1.6 }, { s * 2.9, k.top + 3.2, 0 }, "#B6FF5C", { neon = true })
		end
		c:box("Body", { 2, 2, 0.4 }, { 0, k.hip + 3.6, -k.bd / 2 - 0.2 }, "#5CF2FF", { neon = true, rot = { 0, 0, 45 } })
	end },

	["Cometa"] = { rarity = "Raro", anim = "float", fly = true, build = function(c, A, B)
		local k = A.floater(c, { col = "#9BD7FF", tileCol = "#C7ECFF", size = { 8, 8, 8 }, y = 9, face = { brow = 0.6, mouth = "grin", mouthW = 3, iris = Color3.fromRGB(60, 120, 255) } })
		local trail = { "#7FF6FF", "#4FC3FF", "#6A7BFF", "#A35CFF" }
		local segs = {}
		for i, cc in ipairs(trail) do
			local s = 7 - i * 1.3
			table.insert(segs, { { s, s, 3 }, { 0, 0.4 * i, 2 + i * 2.8 }, cc, neon = true, alpha = 0.1 * (i - 1) })
		end
		c:tail("Tail", "Body", { 0, k.y, k.s[3] / 2 }, segs, trail[1])
		A.ring(c, "Orbit", { 0, k.y, 0 }, 6.5, 6, { 0.8, 0.8, 0.8 }, { "#FFFFFF", "#7FF6FF" }, { neon = true })
	end },

	["Nebulosa"] = { rarity = "Epico", anim = "float", fly = true, build = function(c, A, B)
		local k = A.floater(c, { col = "#B15CFF", tileCol = "#C98AFF", size = { 9, 8, 8 }, y = 10, face = { brow = 0.2, mouth = "o", mouthW = 2.4, blush = true, iris = Color3.fromRGB(255, 120, 220) } })
		for _, b in ipairs({ { -5, 1, 1, 6, "#FF6FD8" }, { 5, 0, 1, 6, "#5C8BFF" }, { 0, 4.5, 1.5, 6.5, "#8A5CFF" }, { -3.5, -3.5, 1, 5, "#5CD3FF" }, { 3.5, -3.6, 1, 5, "#FF8AC8" }, { 0, 0, 3.5, 7.5, "#C98AFF" } }) do
			c:rbox("Body", { b[4], b[4], b[4] }, { b[1], k.y + b[2], b[3] }, b[5], { alpha = 0.35, bevel = 1, role = "fx" })
		end
		A.ring(c, "Orbit", { 0, k.y, 0 }, 8, 7, { 1, 1, 1 }, { "#FFFFFF", "#FFE14D", "#9FF3FF" }, { neon = true, wave = 1.5 })
	end },

	["Agujero Negro"] = { rarity = "Legendario", anim = "float", fly = true, build = function(c, A, B)
		local k = A.floater(c, { col = "#0B0B12", tileCol = "#1A1030", size = { 9, 9, 9 }, y = 10,
			face = { brow = 0.8, mouth = "grin", mouthW = 3.4, white = Color3.fromRGB(240, 220, 255), glowWhite = true, iris = false, pupilColor = Color3.fromRGB(20, 0, 40) } })
		-- Disco de acreción (2 anillos) que gira
		A.ring(c, "Orbit", { 0, k.y, 0 }, 8.5, 18, { 3, 0.8, 2 }, { "#FF8A1E", "#FFC83D", "#FF5A3A" }, { neon = true })
		A.ring(c, "Orbit", { 0, k.y, 0 }, 11, 14, { 2, 0.6, 1.4 }, { "#B15CFF", "#6A3CFF" }, { neon = true, alpha = 0.2 })
		-- Halo violeta
		for _, s in ipairs({ -1, 1 }) do
			c:box("Body", { 10.4, 0.6, 0.6 }, { 0, k.y + s * 5, -4.8 }, "#B15CFF", { neon = true })
			c:box("Body", { 0.6, 10.4, 0.6 }, { s * 5, k.y, -4.8 }, "#B15CFF", { neon = true })
		end
	end },

	["Dios Estelar"] = { rarity = "Mitico", anim = "float", fly = true, build = function(c, A, B)
		local gold, robe, cape = "#FFD86B", "#F4F1FF", "#1C2A6B"
		local k = A.biped(c, { col = robe, tileCol = "#FFFFFF", bw = 10, bh = 13, bd = 8, legH = 5, legs = false, armCol = robe, hand = "#FFE7B8", armLen = 6.5, armW = 2.2,
			head = { w = 9, h = 8.5, d = 8, col = "#FFE7B8" },
			face = { brow = 0.3, mouth = "smile", iris = Color3.fromRGB(255, 200, 40), glow = true },
			itemR = function(c, bone, f)
				c:box(bone, { 2.6, 2.6, 2.6 }, { 0, -2, -0.5 }, "#FFF6B0", { frame = f, neon = true, rot = { 45, 45, 0 } })
			end,
			itemL = function(c, bone, f)
				c:rbox(bone, { 2.6, 2.6, 2.6 }, { 0, -2, -0.5 }, "#5C8BFF", { frame = f, neon = true })
			end })
		-- Falda de túnica ancha con ribete dorado
		c:rbox("Body", { 12, 5, 9.5 }, { 0, k.hip + 1.5, 0 }, robe, { tiles = { faces = "FLRB", step = 2.4, color = "#FFFFFF" } })
		c:box("Body", { 12.4, 0.8, 9.9 }, { 0, k.hip - 0.6, 0 }, gold, { role = "detail" })
		c:box("Body", { 1.6, k.bh, 0.5 }, { 0, k.by, -k.bd / 2 - 0.2 }, gold, { role = "detail" })
		-- Barba blanca
		c:rbox("Head", { 6, 4, 1.4 }, { 0, k.fy - 4.6, k.fz - 0.4 }, "#FFFFFF", { bevel = 0.5 })
		-- Capa con estrellas
		c:box("Body", { k.bw + 1, k.bh + 3, 0.8 }, { 0, k.by - 1, k.bd / 2 + 0.6 }, cape, { role = "detail" })
		for _, s in ipairs({ { -3, 2 }, { 2, 4 }, { 3, -2 }, { -2, -4 }, { 0, 0 } }) do
			c:box("Body", { 0.8, 0.8, 0.3 }, { s[1], k.by + s[2], k.bd / 2 + 1.1 }, "#FFF6B0", { neon = true })
		end
		-- Corona de estrellas y aureola
		for i = -2, 2 do
			c:box("Head", { 1.2, 2.4 - math.abs(i) * 0.4, 1.2 }, { i * 1.8, k.top + 1, -1 }, gold, { neon = true, rot = { 0, 45, 0 } })
		end
		c:bone("Orbit", "Head", { 0, k.top - 3, 5 })
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			c:box("Orbit", { 1.6, 1.6, 0.6 }, { math.cos(a) * 6.5, k.top - 3 + math.sin(a) * 6.5, 5 }, gold, { neon = true, rot = { 0, 0, math.deg(a) } })
		end
	end },

	["???"] = { rarity = "Secreto", anim = "float", fly = true, build = function(c, A, B)
		local k = A.floater(c, { col = "#0A0A0F", tileCol = "#1E0F2E", size = { 10, 10, 10 }, y = 10,
			face = { cyclops = true, eye = 3.4, brow = 0.8, mouth = "grin", mouthW = 4.4, iris = Color3.fromRGB(255, 43, 214), glow = true } })
		-- Signo de interrogación de neón encima
		local q = { { 0, 3 }, { 0, 4 }, { 1, 4 }, { 2, 4 }, { 2, 3 }, { 2, 2 }, { 1, 2 }, { 1, 1 }, { 1, -1 } }
		for _, p in ipairs(q) do
			c:box("Head", { 1.3, 1.3, 1.3 }, { -(p[1] - 1) * 1.3, k.y + 8 + p[2] * 1.3, 0 }, "#00F0FF", { neon = true })
		end
		-- Fragmentos de glitch alrededor
		A.ring(c, "Orbit", { 0, k.y, 0 }, 8, 10, { 1.4, 0.7, 1.4 }, { "#FF2BD6", "#00F0FF", "#FFFFFF" }, { neon = true, wave = 3 })
		for _, g in ipairs({ { -5.4, 2, -3 }, { 5.4, -1.5, 2 }, { 3, -5.4, -2 }, { -2, 5.4, 3 } }) do
			c:box("Body", { 2.4, 0.6, 2.4 }, { g[1], k.y + g[2], g[3] }, "#FF2BD6", { neon = true, alpha = 0.2 })
		end
	end },
}
