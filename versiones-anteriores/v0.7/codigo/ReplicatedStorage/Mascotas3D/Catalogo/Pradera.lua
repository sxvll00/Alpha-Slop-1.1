-- Mascotas de la Pradera. Cada entrada: rarity, anim, build(c, A, B).
local W = Color3.new(1, 1, 1)
return {
	["Conejo"] = { rarity = "Comun", anim = "hop", build = function(c, A, B)
		local k = A.quad(c, { col = "#EFE8DF", tileCol = "#FFFFFF", legH = 2.6, bw = 8, bh = 7, bl = 8, hw = 9, hh = 8, hl = 7,
			ears = "long", earIn = "#FFB3C1", earX = 0.22, tail = "cotton", snout = "#FFFFFF", snoutL = 1.4, snoutW = 0.45, nose = "#FF7FA0",
			iris = Color3.fromRGB(120, 75, 45), face = { mouth = "w", blush = true, brow = 0.1 } })
		c:box("Head", { 1.6, 1.2, 0.4 }, { 0, k.hy - 3.6, k.snoutZ - 0.1 }, W, { role = "face" }) -- dientes
	end },

	["Pollito"] = { rarity = "Comun", anim = "waddle", build = function(c, A, B)
		local k = A.bird(c, { col = "#FFD43B", tileCol = "#FFE680", wingCol = "#F5BE1E", bw = 9, bh = 9, bd = 8,
			face = { brow = 0.1, blush = true, iris = Color3.fromRGB(40, 40, 40) } })
		-- Plumitas en la cabeza
		local top = k.by + k.bh / 2
		c:box("Head", { 1, 2.2, 1 }, { 0, top + 1, -1 }, "#FFC21A", { rot = { 0, 0, 10 } })
		c:box("Head", { 1, 1.6, 1 }, { 1, top + 0.7, -0.5 }, "#FFC21A", { rot = { 0, 0, -25 } })
		-- Media cáscara de huevo en el culete
		c:box("Body", { k.bw + 0.6, 2.6, k.bd + 0.6 }, { 0, k.by - k.bh / 2 + 1, 0 }, "#FFF8EE", { role = "detail" })
		for i = -1, 1 do
			c:box("Body", { 1.6, 1.2, k.bd + 0.6 }, { i * 3, k.by - k.bh / 2 + 2.6, 0 }, "#FFF8EE", { role = "detail", rot = { 0, 0, 45 } })
		end
	end },

	["Zorro"] = { rarity = "Raro", anim = "walk4", build = function(c, A, B)
		A.quad(c, { col = "#F07A2A", tileCol = "#FF9A4D", belly = "#FFF3E6", legH = 3.6, bw = 8, bh = 7, bl = 11, hw = 8.5, hh = 7, hl = 7,
			snout = "#FFF3E6", snoutL = 3, ears = "pointy", earIn = "#FFF3E6", legCol = "#3A2C2C", foot = "#2A1F1F",
			tail = "bushy", tailTip = "#FFFFFF", iris = Color3.fromRGB(255, 170, 0), face = { brow = 0.7, mouth = "w" } })
	end },

	["Ciervo"] = { rarity = "Epico", anim = "walk4", build = function(c, A, B)
		local k = A.quad(c, { col = "#B9773E", tileCol = "#C98A50", belly = "#F2DEC4", legH = 6, bw = 8, bh = 7, bl = 12, neck = 3, hw = 7.5, hh = 7, hl = 7,
			snout = "#F2DEC4", snoutL = 2.6, ears = "pointy", earIn = "#F2DEC4", hoof = "#3A2A20", tail = "short", tailTip = W,
			iris = Color3.fromRGB(90, 55, 30), face = { brow = 0.2, mouth = "smile", mouthW = 2 } })
		-- Manchas blancas
		for _, s in ipairs({ { -1, 1, -2 }, { -1, -0.5, 2 }, { 1, 1, 0 }, { 1, -0.6, 3 } }) do
			c:box("Body", { 0.5, 1.4, 1.4 }, { s[1] * (k.bw / 2 + 0.5), k.by + s[2], s[3] }, W, { role = "detail" })
		end
		for _, z in ipairs({ -3, 0, 3 }) do c:box("Body", { 1.4, 0.5, 1.4 }, { (z == 0) and 1.5 or -1.5, k.by + k.bh / 2 + 0.5, z }, W, { role = "detail" }) end
		-- Cuernas ramificadas
		local ty = k.hy + k.hh / 2
		local ant = "#7A5230"
		for _, s in ipairs({ -1, 1 }) do
			local x = s * 2.2
			c:box("Head", { 1, 5, 1 }, { x, ty + 2.5, k.hz + 1 }, ant, { role = "detail", rot = { 0, 0, -s * 12 } })
			c:box("Head", { 3, 1, 1 }, { x + s * 1.8, ty + 3, k.hz + 1 }, ant, { role = "detail" })
			c:box("Head", { 1, 2.4, 1 }, { x + s * 3.2, ty + 4.2, k.hz + 1 }, ant, { role = "detail" })
			c:box("Head", { 2.4, 1, 1 }, { x + s * 0.6, ty + 5.4, k.hz + 1 }, ant, { role = "detail" })
			c:box("Head", { 1, 2, 1 }, { x + s * 1.6, ty + 6.4, k.hz + 1 }, ant, { role = "detail" })
		end
	end },

	["Unicornio"] = { rarity = "Legendario", anim = "walk4", build = function(c, A, B)
		local rainbow = { "#FF5A7A", "#FFA43B", "#FFE14D", "#5EE07A", "#4BB8FF", "#9D6BFF" }
		local k = A.quad(c, { col = "#FFFFFF", tileCol = "#F3EEFF", belly = "#FBF4FF", legH = 6, bw = 8, bh = 7.5, bl = 12, neck = 3.5, hw = 7.5, hh = 7.5, hl = 7.5,
			snout = "#FFE6F2", snoutL = 2.6, nose = "#FF9EC4", ears = "pointy", earIn = "#FFB3D9", hoof = "#FFCB3D",
			iris = Color3.fromRGB(176, 92, 255), face = { brow = 0.1, blush = true, mouth = "smile", mouthW = 2.2 } })
		-- Cuerno en espiral dorado
		c:horn("Head", { 0, k.hy + k.hh / 2 - 0.3, k.fz + 2.5 }, 6, 2, "#FFD34D", { c2 = "#FFF2A8", tilt = { -15, 0, 0 }, n = 6, mat = Enum.Material.SmoothPlastic })
		-- Crin arcoíris por la nuca y el cuello
		for i, cc in ipairs(rainbow) do
			c:box("Head", { 2.2, 2.2, 2 }, { 0, k.hy + k.hh / 2 + 0.6 - i * 1.4, k.hz + k.hl / 2 + 0.2 + i * 0.35 }, cc, { role = "detail" })
		end
		c:box("Head", { 2.4, 2, 2.2 }, { 0, k.hy + k.hh / 2 + 0.2, k.fz + 1.2 }, rainbow[1], { role = "detail" })
		-- Cola arcoíris
		local segs = {}
		for i, cc in ipairs(rainbow) do
			table.insert(segs, { { 2.6, 2.2, 1.8 }, { 0, 0.6 - i * 0.9, 0.8 + i * 1.3 }, cc })
		end
		c:tail("Tail", "Body", { 0, k.by + k.bh * 0.3, k.bl / 2 }, segs, rainbow[1])
	end },

	["Trébol Vivo"] = { rarity = "Mitico", anim = "biped", build = function(c, A, B)
		local g, g2, gd = "#3DBB4A", "#62D96E", "#2A8A35"
		local k = A.biped(c, { col = g, tileCol = g2, bw = 10, bh = 11, bd = 6, legH = 5, legCol = gd, shoe = "#D62839", armCol = gd, hand = "#F2D7B6",
			face = { brow = 0.7, mouth = "grin", mouthW = 3.6, iris = Color3.fromRGB(255, 200, 40) },
			itemR = function(c, bone, f) -- moneda dorada
				c:box(bone, { 3, 3, 0.8 }, { 0, -1.5, -1 }, "#FFC83D", { frame = f, role = "detail", refl = 0.2 })
				c:box(bone, { 1, 1.8, 0.9 }, { 0, -1.5, -1.1 }, "#FFE58A", { frame = f, role = "detail" })
			end })
		-- 4 hojas en forma de corazón alrededor del cuerpo
		local cy = k.by
		for _, s in ipairs({ { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } }) do
			local x, y = s[1] * 6, cy + s[2] * 4.5
			c:rbox("Body", { 6.5, 6.5, 4.6 }, { x, y, 0.4 }, g, { tiles = { faces = "F", step = 2.2, color = g2 } })
			c:box("Body", { 0.6, 4.5, 0.4 }, { x, y, -2 }, gd, { rot = { 0, 0, s[1] * s[2] * 45 }, role = "detail" })
		end
		-- Tallo en la cabeza con un brillo dorado
		c:box("Body", { 1, 3.5, 1 }, { 0.8, k.top + 1.6, 0 }, gd, { rot = { 0, 0, -15 } })
		c:box("Body", { 1.6, 1.6, 1.6 }, { 1.4, k.top + 3.6, 0 }, "#FFE14D", { neon = true })
	end },
}
