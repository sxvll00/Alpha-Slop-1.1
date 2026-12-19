local W = Color3.new(1, 1, 1)
return {
	["Pingüino"] = { rarity = "Comun", anim = "waddle", build = function(c, A, B)
		local k = A.bird(c, { col = "#24262E", tileCol = "#33363F", belly = "#FFFFFF", wingCol = "#1B1D24", wingUp = -75, wingLen = 4.5, legH = 1.6,
			bw = 9, bh = 10, bd = 8, browCol = Color3.fromRGB(10, 10, 10), face = { brow = 0.2, blush = true, iris = Color3.fromRGB(40, 140, 255) } })
		-- Bufanda roja
		c:box("Body", { k.bw + 0.6, 1.4, k.bd + 0.6 }, { 0, k.fy - 4.6, 0 }, "#E53945", { role = "detail" })
		c:box("Body", { 1.6, 3.2, 0.8 }, { 2.4, k.fy - 6.4, k.fz - 0.2 }, "#E53945", { role = "detail", rot = { 0, 0, 10 } })
		c:box("Body", { 1.6, 0.5, 0.85 }, { 2.6, k.fy - 7.8, k.fz - 0.25 }, W, { role = "detail", rot = { 0, 0, 10 } })
	end },

	["Foca"] = { rarity = "Comun", anim = "waddle", build = function(c, A, B)
		local k = A.quad(c, { col = "#9FB3C2", tileCol = "#B3C5D2", belly = "#DDE7EE", legH = 1.4, legW = 2, bw = 8, bh = 6.5, bl = 11, hw = 8, hh = 7, hl = 6,
			snout = "#E9F0F5", snoutL = 2, snoutW = 0.6, foot = "#7E93A3", footLong = 2.4, toes = false,
			iris = Color3.fromRGB(30, 30, 40), face = { brow = 0.1, mouth = "w", blush = true } })
		-- Bigotes
		for _, s in ipairs({ -1, 1 }) do
			for j = 0, 1 do c:box("Head", { 2.6, 0.3, 0.3 }, { s * 2.6, k.hy - 1.6 - j * 0.6, k.snoutZ + 0.4 }, "#3A3A44", { role = "face", rot = { 0, 0, s * (j == 0 and 8 or -8) } }) end
		end
		-- Aletas traseras
		c:tail("Tail", "Body", { 0, k.by - 1.5, k.bl / 2 }, {
			{ { 3, 2, 2 }, { 0, 0, 1 } },
			{ { 2.4, 0.8, 3 }, { -1.6, -0.6, 3 }, "#7E93A3", rot = { 0, -25, 0 } },
			{ { 2.4, 0.8, 3 }, { 1.6, -0.6, 3 }, "#7E93A3", rot = { 0, 25, 0 } },
		}, "#9FB3C2")
		-- Pelota de playa sobre la cabeza
		local by = k.hy + k.hh / 2 + 1.6
		for i, cc in ipairs({ "#FF4D5E", "#FFFFFF", "#3FA9FF", "#FFE14D" }) do
			c:box("Head", { 3.4, 0.8, 3.4 }, { 0, by - 1.2 + i * 0.8 - 0.8, k.hz }, cc, { role = "detail" })
		end
	end },

	["Lobo Ártico"] = { rarity = "Raro", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#E8EEF5", tileCol = "#FFFFFF", belly = "#FFFFFF", legH = 4.2, bw = 8, bh = 7.5, bl = 12, hw = 8.5, hh = 7.5, hl = 7,
			snout = "#F8FBFF", snoutL = 3.2, ears = "pointy", earIn = "#B9C7D8", tail = "bushy", tailTip = "#B9C7D8", foot = "#D5DEE8",
			iris = Color3.fromRGB(60, 200, 255), face = { brow = 0.9, mouth = "fangs", mouthW = 2.4 } })
		-- Melena del pecho
		c:rbox("Body", { k.bw + 1, 4, 3 }, { 0, k.by + 0.5, -k.bl / 2 + 1 }, "#FFFFFF", { tiles = { faces = "F", step = 1.8, color = "#DCE6F0" } })
	end },

	["Yeti"] = { rarity = "Epico", anim = "biped", build = function(c, A, B)
		local skin = "#7FB2E5"
		local k = A.biped(c, { col = "#F2F6FA", tileCol = "#FFFFFF", tileStep = 2.2, bw = 12, bh = 13, bd = 9, legH = 4, legW = 3.2, foot = skin, toes = true,
			armW = 3, armLen = 8.5, armOut = 18, hand = skin, shoulder = 0.7, face = false })
		-- Cara azul y cuernos
		c:rbox("Body", { 8, 6.5, 1 }, { 0, k.fy - 0.6, k.fz - 0.3 }, skin, { bevel = 0.4 })
		c:face("Body", { y = k.fy + 0.4, z = k.fz - 0.8, spacing = 2.2, eye = 2.2, brow = 0.4, browColor = Color3.fromRGB(70, 100, 150), mouth = "grin", mouthW = 3.6, iris = Color3.fromRGB(255, 120, 60) })
		for _, s in ipairs({ -1, 1 }) do
			c:box("Body", { 1.6, 2.6, 1.6 }, { s * 4.2, k.top + 1, -0.5 }, "#B7B2A8", { role = "detail", rot = { 0, 0, -s * 15 } })
			c:box("Body", { 1.2, 1.2, 2 }, { s * 4.8, k.top + 2.4, -1.4 }, "#B7B2A8", { role = "detail" })
		end
	end },

	["Fénix de Hielo"] = { rarity = "Legendario", anim = "fly", fly = true, build = function(c, A, B)
		local k = A.bird(c, { col = "#8FE3FF", tileCol = "#C9F4FF", mat = Enum.Material.Ice, belly = "#DFF8FF", beak = "#E6F7FF", legCol = "#5CC8F0",
			wingCol = "#5CC8F0", wingCol2 = "#C9F4FF", wingLen = 10, wingRows = 3, wingUp = 22, wingNeon = true, tailFeathers = false,
			bw = 9, bh = 9, bd = 8, face = { brow = 0.6, iris = Color3.fromRGB(0, 230, 255), glow = true } })
		-- Cresta de cristal
		for i = -1, 1 do
			c:box("Head", { 1, 3.4 - math.abs(i), 1 }, { i * 1.2, k.by + k.bh / 2 + 1.6 - math.abs(i) * 0.5, -1 + math.abs(i) }, "#A8F4FF", { neon = true, rot = { -20, 0, -i * 15 } })
		end
		-- Cola larga de plumas de hielo
		c:tail("Tail", "Body", { 0, k.by - 1, k.bd / 2 }, {
			{ { 1.4, 0.8, 7 }, { -1.6, 0.6, 3.5 }, "#5CC8F0", rot = { 18, -12, 0 } },
			{ { 1.4, 0.8, 9 }, { 0, 0.8, 4.5 }, "#A8F4FF", rot = { 18, 0, 0 }, neon = true },
			{ { 1.4, 0.8, 7 }, { 1.6, 0.6, 3.5 }, "#5CC8F0", rot = { 18, 12, 0 } },
		}, "#5CC8F0")
	end },

	["Mamut Eterno"] = { rarity = "Mitico", anim = "walk4", build = function(c, A, B)
		local fur, ivory = "#6B4A3A", "#F2E6D0"
		local k = A.quad(c, { col = fur, tileCol = "#7E5A47", tileStep = 2.2, legH = 6, legW = 3.6, bw = 12, bh = 10, bl = 15, hw = 10, hh = 8.5, hl = 7,
			foot = "#4A3226", toes = true, tail = "thin", tailTip = "#3A2620",
			iris = Color3.fromRGB(80, 220, 255), face = { brow = 0.5, mouth = false, eye = 2.4, spacing = 2.8 } })
		-- Orejas grandes
		for _, s in ipairs({ -1, 1 }) do
			local nm = s < 0 and "EarL" or "EarR"
			c:bone(nm, "Head", { s * k.hw / 2, k.hy + 1, k.hz })
			c:rbox(nm, { 1.2, 6, 5 }, { s * (k.hw / 2 + 0.8), k.hy - 0.5, k.hz + 0.5 }, "#5A3C2E", { bevel = 0.4 })
		end
		-- Trompa (hueso propio) y colmillos
		c:bone("Trunk", "Head", { 0, k.hy - 1.5, k.fz })
		local tr = { { 3, 3, 2 }, { 0, -1.8, -1.2 } }
		c:box("Trunk", { 3, 3, 2.2 }, { 0, k.hy - 2, k.fz - 1 }, "#8A6450")
		c:box("Trunk", { 2.6, 3, 2.2 }, { 0, k.hy - 4.6, k.fz - 1.4 }, "#8A6450")
		c:box("Trunk", { 2.2, 2.6, 2 }, { 0, k.hy - 7, k.fz - 1.8 }, "#8A6450")
		c:box("Trunk", { 2, 2, 2.6 }, { 0, k.hy - 8.4, k.fz - 3.2 }, "#5A3C2E")
		for _, s in ipairs({ -1, 1 }) do
			c:box("Head", { 1.4, 1.4, 3 }, { s * 2.8, k.hy - 3.6, k.fz - 1 }, ivory, { role = "detail" })
			c:box("Head", { 1.3, 3, 1.3 }, { s * 3.2, k.hy - 5.2, k.fz - 2.6 }, ivory, { role = "detail" })
			c:box("Head", { 1.2, 1.2, 2.6 }, { s * 3.4, k.hy - 6.4, k.fz - 4 }, ivory, { role = "detail" })
			c:box("Head", { 1, 2.6, 1 }, { s * 3.4, k.hy - 5.4, k.fz - 5.6 }, ivory, { role = "detail" })
		end
		-- Cristales de hielo eternos en el lomo
		for i, z in ipairs({ -4, 0, 4 }) do
			local h = (i == 2) and 4 or 3
			c:box("Body", { 1.8, h, 1.8 }, { 0, k.by + k.bh / 2 + h / 2, z }, "#8FF3FF", { neon = true, rot = { 0, 45, 0 } })
		end
	end },
}
