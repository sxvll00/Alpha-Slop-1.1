-- Quimeras: fusiones de dos animales del juego. Propuesta para un "Huevo Quimera" (ver nota 60 en Obsidian).
local W = Color3.new(1, 1, 1)
local RAINBOW = { "#FF5A7A", "#FFA43B", "#FFE14D", "#5EE07A", "#4BB8FF", "#9D6BFF" }
local LAVA, LAVA2 = "#FF6A1A", "#FFB21E"
return {
	["Conejicornio"] = { rarity = "Quimera", fusion = "Conejo + Unicornio", anim = "hop", build = function(c, A, B)
		local k = A.quad(c, { col = "#FFFFFF", tileCol = "#F3EEFF", legH = 3, bw = 8, bh = 7, bl = 8, hw = 9, hh = 8, hl = 7,
			ears = "long", earIn = "#FFB3D9", earX = 0.22, snout = "#FFE6F2", snoutL = 1.4, snoutW = 0.45, nose = "#FF7FA0", hoof = "#FFCB3D",
			iris = Color3.fromRGB(176, 92, 255), face = { mouth = "w", blush = true, brow = 0.1 } })
		c:horn("Head", { 0, k.hy + k.hh / 2 - 0.3, k.fz + 2 }, 5, 1.8, "#FFD34D", { c2 = "#FFF2A8", tilt = { -15, 0, 0 }, n = 5 })
		local segs = {}
		for i, cc in ipairs(RAINBOW) do table.insert(segs, { { 3.2 - i * 0.3, 1.2, 3 }, { 0, 2 - i * 0.7, 1.4 }, cc }) end
		c:tail("Tail", "Body", { 0, k.by + 1, k.bl / 2 }, segs, RAINBOW[1])
	end },

	["Dragopollo"] = { rarity = "Quimera", fusion = "Pollito + Dragón Rojo", anim = "fly", fly = true, build = function(c, A, B)
		local k = A.bird(c, { col = "#FFD43B", tileCol = "#FFE680", wingCol = "#F5BE1E", wingLen = 1, wingRows = 1, bw = 9, bh = 9, bd = 8,
			face = { brow = 0.9, mouth = false, iris = Color3.fromRGB(255, 80, 30) } })
		local wo = { len = 8, rows = 3, up = 30, membrane = true, spar = "#7A0F15", c2 = "#B21E26" }
		c:wing("DWingL", "Body", { -k.bw / 2 + 0.5, k.by + 2, 0 }, -1, "#D7262E", wo)
		c:wing("DWingR", "Body", { k.bw / 2 - 0.5, k.by + 2, 0 }, 1, "#D7262E", wo)
		for _, s in ipairs({ -1, 1 }) do c:box("Head", { 1.2, 2.6, 1.2 }, { s * 2.4, k.by + k.bh / 2 + 1, 0 }, "#FFF1D0", { role = "detail", rot = { -20, 0, -s * 15 } }) end
		for i = 0, 2 do c:box("Body", { 1, 1.6, 1.4 }, { 0, k.by + k.bh / 2 + 0.4 - i * 0.4, 0.5 + i * 2 }, "#D7262E", { role = "detail", rot = { 45, 0, 0 } }) end
		c:box("Head", { 1.2, 1.2, 1.2 }, { 0, k.fy - 2.6, k.fz - 3 }, LAVA2, { neon = true }) -- chispa de fuego del pico
	end },

	["Zorropión"] = { rarity = "Quimera", fusion = "Zorro + Escorpión", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#F07A2A", tileCol = "#FF9A4D", belly = "#FFF3E6", legH = 3.6, bw = 8, bh = 7, bl = 11, hw = 8.5, hh = 7, hl = 7,
			snout = "#FFF3E6", snoutL = 3, ears = "pointy", earIn = "#FFF3E6", legCol = "#3A2C2C", foot = "#2A1F1F",
			iris = Color3.fromRGB(255, 60, 60), face = { brow = 0.9, mouth = "fangs" } })
		c:tail("Tail", "Body", { 0, k.by + 1, k.bl / 2 }, {
			{ { 2.6, 2.6, 2.6 }, { 0, 0.4, 1.2 }, "#D9A55B" }, { { 2.4, 2.4, 2.4 }, { 0, 2.6, 2.4 }, "#D9A55B" },
			{ { 2.2, 2.4, 2.2 }, { 0, 4.8, 2.4 }, "#D9A55B" }, { { 2, 2, 2 }, { 0, 6.6, 1.2 }, "#D9A55B" },
			{ { 1.4, 1.4, 2 }, { 0, 6.8, -0.8 }, "#8C1D2A" }, { { 0.8, 1.6, 0.8 }, { 0, 5.8, -1.6 }, "#3A1015" },
		}, "#D9A55B")
		for _, s in ipairs({ -1, 1 }) do
			c:box("LegF" .. (s < 0 and "L" or "R"), { 3, 2.2, 2.6 }, { s * (k.bw / 2 - 1.6), 1.2, -k.bl / 2 - 0.6 }, "#C98F45", { role = "detail" })
		end
	end },

	["Camello Volcán"] = { rarity = "Quimera", fusion = "Camello + Titán Magma", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#3A3433", tileCol = "#4A4240", legH = 6, bw = 8, bh = 7, bl = 12, neck = 4, hw = 7, hh = 6, hl = 8,
			snout = "#4A4240", snoutL = 2, snoutW = 0.75, ears = "round", earX = 0.38, hoof = LAVA, tail = "thin", tailTip = LAVA,
			face = { brow = 0.6, mouth = "smile", mouthW = 3, white = Color3.fromRGB(255, 220, 90), glowWhite = true, iris = false } })
		for _, z in ipairs({ -2.4, 3 }) do
			c:box("Body", { 5, 2, 4.4 }, { 0, k.by + k.bh / 2 + 0.8, z }, "#2A2222", { role = "detail" })
			c:box("Body", { 3.6, 1.8, 3.2 }, { 0, k.by + k.bh / 2 + 2.6, z }, "#2A2222", { role = "detail" })
			c:box("Body", { 2.2, 0.8, 2 }, { 0, k.by + k.bh / 2 + 3.6, z }, LAVA, { neon = true })
		end
		c:box("Body", { 0.6, 3, 0.4 }, { -k.bw / 2 - 0.2, k.by, 0 }, LAVA, { neon = true, rot = { 30, 0, 0 } })
	end },

	["Pingüifénix"] = { rarity = "Quimera", fusion = "Pingüino + Fénix de Hielo", anim = "fly", fly = true, build = function(c, A, B)
		local k = A.bird(c, { col = "#24262E", tileCol = "#33363F", belly = "#DFF8FF", wingCol = "#5CC8F0", wingCol2 = "#C9F4FF", wingLen = 8, wingRows = 3, wingUp = 20, wingNeon = true,
			legH = 1.6, bw = 9, bh = 10, bd = 8, browCol = Color3.fromRGB(10, 10, 10), face = { brow = 0.4, iris = Color3.fromRGB(0, 230, 255), glow = true } })
		for i = -1, 1 do
			c:box("Head", { 1, 3 - math.abs(i), 1 }, { i * 1.2, k.by + k.bh / 2 + 1.4, -1 + math.abs(i) }, "#A8F4FF", { neon = true, rot = { -20, 0, -i * 15 } })
		end
	end },

	["Lobo Cometa"] = { rarity = "Quimera", fusion = "Lobo Ártico + Cometa", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#2B3A6B", tileCol = "#3D4F8A", belly = "#9BD7FF", legH = 4.2, bw = 8, bh = 7.5, bl = 12, hw = 8.5, hh = 7.5, hl = 7,
			snout = "#9BD7FF", snoutL = 3.2, ears = "pointy", earIn = "#7FF6FF", foot = "#1E2A50",
			iris = Color3.fromRGB(127, 246, 255), face = { brow = 0.8, mouth = "fangs", mouthW = 2.4, glow = true } })
		local trail = { "#7FF6FF", "#4FC3FF", "#6A7BFF", "#A35CFF" }
		local segs = {}
		for i, cc in ipairs(trail) do table.insert(segs, { { 5 - i, 5 - i, 3 }, { 0, 1 + i * 0.5, 1.5 + i * 2.6 }, cc, neon = true, alpha = 0.08 * (i - 1) }) end
		c:tail("Tail", "Body", { 0, k.by + 1, k.bl / 2 }, segs, trail[1])
		c:box("Head", { 1.6, 1.6, 0.4 }, { 0, k.hy + 2.6, k.fz - 0.2 }, "#FFF6B0", { neon = true, rot = { 0, 0, 45 } })
	end },

	["Mamut Alado"] = { rarity = "Quimera", fusion = "Mamut Eterno + Fénix de Hielo", anim = "fly", fly = true, build = function(c, A, B)
		local fur = "#6B4A3A"
		local k = A.quad(c, { col = fur, tileCol = "#7E5A47", legH = 4, legW = 3, bw = 10, bh = 8, bl = 11, hw = 9.5, hh = 8.5, hl = 6,
			foot = "#4A3226", toes = true, tail = "thin", iris = Color3.fromRGB(80, 220, 255), face = { brow = 0.2, mouth = false, blush = true } })
		c:bone("Trunk", "Head", { 0, k.hy - 1.5, k.fz })
		c:box("Trunk", { 2.6, 2.6, 2 }, { 0, k.hy - 2, k.fz - 1 }, fur)
		c:box("Trunk", { 2.2, 2.6, 2 }, { 0, k.hy - 4.2, k.fz - 1.4 }, fur)
		c:box("Trunk", { 2, 1.8, 2.4 }, { 0, k.hy - 5.6, k.fz - 2.6 }, "#5A3C2E")
		for _, s in ipairs({ -1, 1 }) do c:box("Head", { 1.2, 1.2, 3 }, { s * 2.6, k.hy - 3.6, k.fz - 1.2 }, "#F2E6D0", { role = "detail", rot = { -30, 0, 0 } }) end
		local wo = { len = 9, rows = 3, up = 28, c2 = "#C9F4FF", neon = true }
		c:wing("WingL", "Body", { -k.bw / 2 + 0.5, k.by + k.bh / 2 - 1, -1 }, -1, "#5CC8F0", wo)
		c:wing("WingR", "Body", { k.bw / 2 - 0.5, k.by + k.bh / 2 - 1, -1 }, 1, "#5CC8F0", wo)
	end },

	["Yeti Alien"] = { rarity = "Quimera", fusion = "Yeti + Alien", anim = "biped", build = function(c, A, B)
		local skin = "#7CE07A"
		local k = A.biped(c, { col = "#F2F6FA", tileCol = "#FFFFFF", tileStep = 2.2, bw = 12, bh = 13, bd = 9, legH = 4, legW = 3.2, foot = skin, toes = true,
			armW = 3, armLen = 8.5, armOut = 18, hand = skin, shoulder = 0.7, face = false })
		c:rbox("Body", { 8.4, 7, 1 }, { 0, k.fy - 0.6, k.fz - 0.3 }, skin, { bevel = 0.4 })
		c:face("Body", { y = k.fy + 0.6, z = k.fz - 0.8, spacing = 2.6, eye = 1.9, brow = false, mouth = "grin", mouthW = 3.6, white = Color3.fromRGB(16, 16, 24), iris = false, pupil = false })
		c:eye("Body", 0, k.fy + 2.4, k.fz - 0.8, 1.6, { white = Color3.fromRGB(16, 16, 24), iris = false, pupil = false })
		for _, s in ipairs({ -1, 1 }) do
			c:box("Body", { 0.8, 3.4, 0.8 }, { s * 3, k.top + 1.6, 0 }, "#5CC85A", { rot = { 0, 0, -s * 15 } })
			c:box("Body", { 1.6, 1.6, 1.6 }, { s * 3.6, k.top + 3.4, 0 }, "#B6FF5C", { neon = true })
		end
	end },
}
