local W = Color3.new(1, 1, 1)
local LAVA, LAVA2 = "#FF6A1A", "#FFB21E"
return {
	["Salamandra"] = { rarity = "Comun", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#FF5A2A", tileCol = "#FF7A45", belly = "#FFC23D", legH = 2, legW = 2, bw = 7, bh = 5, bl = 12, hw = 8, hh = 5.5, hl = 6,
			tail = "long", tailTip = "#FFC23D", toes = true, foot = "#E04A20",
			iris = Color3.fromRGB(255, 220, 40), face = { brow = 0.2, mouth = "smile", mouthW = 4, eye = 2, spacing = 2.4 } })
		for _, s in ipairs({ { -1, 1, -3 }, { 1, 0.5, 1 }, { -1, 0, 3 }, { 1, 1, -2 } }) do
			c:box("Body", { 0.5, 1.4, 1.6 }, { s[1] * (k.bw / 2 + 0.2), k.by + s[2] - 0.5, s[3] }, "#2A1A1A", { role = "detail" })
		end
		-- Branquias de fuego
		for _, s in ipairs({ -1, 1 }) do
			for j = 0, 2 do
				c:box("Head", { 2.2 - j * 0.4, 0.8, 0.8 }, { s * (k.hw / 2 + 1), k.hy + 1.6 - j * 1.2, k.hz + 1 }, (j % 2 == 0) and LAVA or LAVA2, { neon = true, rot = { 0, 0, s * (25 - j * 15) } })
			end
		end
	end },

	["Golem de Lava"] = { rarity = "Raro", anim = "biped", build = function(c, A, B)
		local k = A.biped(c, { col = "#3A3433", tileCol = "#4A4240", bw = 11, bh = 11, bd = 8, legH = 4, legW = 3.2, foot = "#2E2928", toes = false,
			armW = 3, armLen = 7, armOut = 18, hand = "#4A4240", shoulder = 0.66,
			face = { brow = 0.9, mouth = "teeth", mouthW = 3.6, white = Color3.fromRGB(255, 200, 80), glowWhite = true, iris = false, pupilColor = Color3.fromRGB(120, 30, 0) } })
		-- Grietas de lava y núcleo
		c:box("Body", { 0.7, 4, 0.4 }, { -3, k.hip + 4, k.fz - 0.2 }, LAVA, { neon = true, rot = { 0, 0, 20 } })
		c:box("Body", { 0.7, 3, 0.4 }, { 3.2, k.hip + 3, k.fz - 0.2 }, LAVA, { neon = true, rot = { 0, 0, -30 } })
		c:box("Body", { 2.4, 2.4, 0.5 }, { 0, k.hip + 3.2, k.fz - 0.3 }, LAVA2, { neon = true, rot = { 0, 0, 45 } })
		c:box("Body", { 0.6, 0.6, 3 }, { -k.bw / 2 - 0.2, k.hip + 5, 0 }, LAVA, { neon = true })
		c:box("Body", { k.bw - 2, 0.6, 0.6 }, { 0, k.top + 0.2, 1 }, LAVA, { neon = true })
	end },

	["Dragón Rojo"] = { rarity = "Epico", anim = "fly", fly = true, build = function(c, A, B)
		local red = "#D7262E"
		local k = A.quad(c, { col = red, tileCol = "#E8434A", belly = "#FFC745", legH = 4, bw = 9, bh = 8, bl = 13, hw = 9, hh = 7, hl = 8, neck = 1,
			snout = "#E3383F", snoutL = 3.6, snoutW = 0.7, nose = "#5A0D12", tail = "spade", tailTip = "#FFC745", toes = true, foot = "#B21E26", claw = "#FFF1D0",
			iris = Color3.fromRGB(255, 210, 30), face = { brow = 0.9, mouth = "fangs", mouthW = 3 } })
		for _, s in ipairs({ -1, 1 }) do
			c:box("Head", { 1.4, 1.4, 3.4 }, { s * 2.6, k.hy + k.hh / 2 + 0.6, k.hz + 2 }, "#FFF1D0", { role = "detail", rot = { 25, 0, 0 } })
			c:box("Head", { 1.1, 1.1, 2 }, { s * 2.6, k.hy + k.hh / 2 + 2, k.hz + 4.2 }, "#FFF1D0", { role = "detail", rot = { 45, 0, 0 } })
		end
		for i = 0, 3 do
			c:box("Body", { 1, 1.8 - i * 0.2, 1.6 }, { 0, k.by + k.bh / 2 + 0.8, -4 + i * 2.8 }, "#FFC745", { role = "detail", rot = { 45, 0, 0 } })
		end
		local wo = { len = 10, rows = 3, up = 32, membrane = true, spar = "#7A0F15", c2 = "#B21E26" }
		c:wing("WingL", "Body", { -k.bw / 2 + 0.5, k.by + k.bh / 2 - 1, -2 }, -1, "#9E1820", wo)
		c:wing("WingR", "Body", { k.bw / 2 - 0.5, k.by + k.bh / 2 - 1, -2 }, 1, "#9E1820", wo)
	end },

	["Ifrit"] = { rarity = "Legendario", anim = "float", fly = true, build = function(c, A, B)
		local skin = "#FF6A1A"
		local k = A.floater(c, { col = skin, tileCol = "#FF8A3D", size = { 11, 8, 7 }, y = 12, face = false })
		-- Cabeza con cuernos y pelo de fuego
		c:rbox("Head", { 8, 7, 7 }, { 0, k.y + 7, -0.5 }, "#FF7A2E", { tiles = { faces = "FLRT", step = 2.4, color = "#FF9A55" } })
		c:face("Head", { y = k.y + 7.6, z = -4, spacing = 2, eye = 2, brow = 1, mouth = "grin", mouthW = 3.6, white = Color3.fromRGB(255, 240, 120), glowWhite = true, iris = false, pupilColor = Color3.fromRGB(150, 40, 0) })
		for _, s in ipairs({ -1, 1 }) do
			c:box("Head", { 1.4, 3, 1.4 }, { s * 4.4, k.y + 11, -0.5 }, "#2A1A1A", { role = "detail", rot = { 0, 0, -s * 25 } })
			c:box("Head", { 1.1, 2, 1.1 }, { s * 5.6, k.y + 12.8, -0.5 }, "#2A1A1A", { role = "detail", rot = { 0, 0, -s * 5 } })
		end
		for i = -1, 1 do c:box("Head", { 2, 3.5 - math.abs(i), 2 }, { i * 2.2, k.y + 11.2, 0 }, (i == 0) and "#FFE14D" or LAVA2, { neon = true, rot = { 0, 45, 0 } }) end
		-- Brazos con brazaletes dorados
		local bracelet = function(c, bone, f) c:box(bone, { 3, 1, 3 }, { 0, 1.6, 0 }, "#FFD34D", { frame = f, role = "detail" }) end
		c:arm("ArmL", "Body", { -6.5, k.y + 2.5, 0 }, 2.6, 6, skin, { hand = "#FF8A3D", fingers = true, out = 25, item = bracelet })
		c:arm("ArmR", "Body", { 6.5, k.y + 2.5, 0 }, 2.6, 6, skin, { hand = "#FF8A3D", fingers = true, out = 25, item = bracelet })
		c:box("Body", { 11.4, 1.4, 7.4 }, { 0, k.y - 3.2, 0 }, "#FFD34D", { role = "detail" })
		-- Cola de llama hacia abajo
		c:tail("Tail", "Body", { 0, k.y - 4, 0 }, {
			{ { 8, 2.4, 6 }, { 0, -1.2, 0 }, LAVA, neon = true },
			{ { 6, 2.4, 4.6 }, { 0, -3.4, 0.4 }, LAVA2, neon = true },
			{ { 4, 2.2, 3.4 }, { 0, -5.4, 1 }, "#FFE14D", neon = true },
			{ { 2, 2, 2 }, { 0, -7.2, 1.8 }, "#FFF6B0", neon = true },
		}, LAVA)
	end },

	["Titán Magma"] = { rarity = "Mitico", anim = "biped", build = function(c, A, B)
		local k = A.biped(c, { col = "#1B1717", tileCol = "#2A2222", bw = 13, bh = 14, bd = 9, legH = 5, legW = 3.6, foot = "#2A2222", toes = false,
			armW = 3.4, armLen = 9, armOut = 20, hand = LAVA, shoulder = 0.7,
			face = { brow = 1, mouth = "teeth", mouthW = 4.4, eye = 2.6, spacing = 2.8, white = Color3.fromRGB(255, 230, 90), glowWhite = true, iris = false, pupilColor = Color3.fromRGB(200, 40, 0) } })
		-- Grietas de lava
		for _, g in ipairs({ { -4, 5, 25, 5 }, { 4, 4, -20, 4 }, { 0, 7.5, 90, 3 }, { -2, 2.5, -60, 3 } }) do
			c:box("Body", { 0.7, g[4], 0.4 }, { g[1], k.hip + g[2], k.fz - 0.2 }, LAVA, { neon = true, rot = { 0, 0, g[3] } })
		end
		-- Volcanes en los hombros
		for _, s in ipairs({ -1, 1 }) do
			local x = s * (k.bw / 2 - 1.5)
			c:box("Body", { 5, 2, 5 }, { x, k.top + 1, 0 }, "#2A2222", { role = "detail" })
			c:box("Body", { 3.6, 1.8, 3.6 }, { x, k.top + 2.8, 0 }, "#2A2222", { role = "detail" })
			c:box("Body", { 2.2, 0.8, 2.2 }, { x, k.top + 3.8, 0 }, LAVA, { neon = true })
		end
		-- Corona de fuego
		for i = -2, 2 do
			c:box("Body", { 1.4, 3 - math.abs(i) * 0.6, 1.4 }, { i * 1.8, k.top + 1.6 - math.abs(i) * 0.3, -1 }, (i % 2 == 0) and LAVA2 or LAVA, { neon = true, rot = { 0, 45, 0 } })
		end
	end },
}
