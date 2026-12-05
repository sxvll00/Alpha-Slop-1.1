-- Modelos 3D de los objetos lanzables (Config.Throwables). Miden unos 2 studs: caben en la mano.
-- Igual que las mascotas: vóxel = 0,2 studs, centrados en el origen.
local function egg(c, base, spot, extra)
	local layers = { 3.6, 5.6, 6.8, 7.4, 7.6, 7.4, 7, 6.2, 5, 3.4 }
	for i, w in ipairs(layers) do
		c:box("Root", { w, 1.05, w }, { 0, (i - 5.5) * 1, 0 }, base)
		c:box("Root", { w - 1.2, 1.05, w + 0.5 }, { 0, (i - 5.5) * 1, 0 }, base)
		c:box("Root", { w + 0.5, 1.05, w - 1.2 }, { 0, (i - 5.5) * 1, 0 }, base)
	end
	for _, s in ipairs({ { 2.6, 1.5, -3.3 }, { -2.4, -1.5, -3.2 }, { 3.6, -0.5, 1.4 }, { -3.4, 2, 1 }, { 0.4, 3.2, 2.6 }, { 0, -3, 3.4 } }) do
		local sx = math.abs(s[1]) > 3 and 0.5 or 1.8
		local sz = math.abs(s[1]) > 3 and 1.8 or 0.5
		c:box("Root", { sx, 1.6, sz }, { s[1], s[2], s[3] }, spot, { role = "detail", neon = extra })
	end
end

return {
	["Huevo"] = function(c, A, B)
		egg(c, "#FFF0C8", "#7FC8FF")
	end,
	["Caja"] = function(c, A, B)
		local wood, dark = "#A06E3C", "#6E4622"
		c:box("Root", { 8, 8, 8 }, { 0, 0, 0 }, wood)
		for _, ax in ipairs({ "x", "y", "z" }) do
			for _, a in ipairs({ -1, 1 }) do
				for _, b in ipairs({ -1, 1 }) do
					local p, s
					if ax == "x" then p, s = { 0, a * 3.7, b * 3.7 }, { 8.6, 1.2, 1.2 }
					elseif ax == "y" then p, s = { a * 3.7, 0, b * 3.7 }, { 1.2, 8.6, 1.2 }
					else p, s = { a * 3.7, b * 3.7, 0 }, { 1.2, 1.2, 8.6 } end
					c:box("Root", s, p, dark, { role = "detail" })
				end
			end
		end
		for _, f in ipairs({ { 0, 0, -4.1, 0 }, { 0, 0, 4.1, 0 }, { -4.1, 0, 0, 90 }, { 4.1, 0, 0, 90 } }) do
			c:box("Root", { 1, 9, 0.4 }, { f[1], f[2], f[3] }, dark, { role = "detail", rot = { 0, f[4], 45 } })
		end
	end,
	["Cofre"] = function(c, A, B)
		local wood, gold = "#8B3A1E", "#F2C230"
		c:box("Root", { 9, 5, 6.5 }, { 0, -1.5, 0 }, wood)
		c:rbox("Root", { 9, 3.6, 6.5 }, { 0, 2.6, 0 }, "#A4472A", { bevel = 1 })
		for _, x in ipairs({ -3.6, 3.6 }) do
			c:box("Root", { 1, 8.8, 6.9 }, { x, 0.4, 0 }, gold, { role = "detail" })
		end
		c:box("Root", { 9.3, 0.7, 6.9 }, { 0, 0.85, 0 }, gold, { role = "detail" })
		c:box("Root", { 2, 2.4, 0.8 }, { 0, 0.6, -3.5 }, gold, { role = "detail" })
		c:box("Root", { 0.7, 1, 0.9 }, { 0, 0.3, -3.6 }, "#2A1A10", { role = "detail" })
		c:box("Root", { 7, 1, 5 }, { 0, 4.3, 0 }, "#FFE58A", { neon = true, alpha = 0.3 })
	end,
	["Huevo Dorado"] = function(c, A, B)
		egg(c, "#FFC83D", "#FF3C5A", true)
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			c:box("Root", { 1.4, 1.4, 1.4 }, { math.cos(a) * 3.9, 0.5, math.sin(a) * 3.9 }, (i % 2 == 0) and "#50A0FF" or "#FFFFFF", { role = "detail", rot = { 0, -math.deg(a), 0 } })
		end
		for i = -1, 1 do c:box("Root", { 1, 2.2 - math.abs(i) * 0.6, 1 }, { i * 1.3, 5.6 - math.abs(i) * 0.3, 0 }, "#FFE14D", { role = "detail" }) end
	end,
	["Huevo Quimera"] = function(c, A, B)
		local layers = { 3.6, 5.6, 6.8, 7.4, 7.6, 7.4, 7, 6.2, 5, 3.4 }
		local bands = { "#3DBB4A", "#3DBB4A", "#E0B46A", "#E0B46A", "#8FE3FF", "#8FE3FF", "#FF6A1A", "#FF6A1A", "#8A5CFF", "#8A5CFF" }
		for i, w in ipairs(layers) do
			local y = (i - 5.5) * 1
			c:box("Root", { w, 1.05, w }, { 0, y, 0 }, bands[i])
			c:box("Root", { w - 1.2, 1.05, w + 0.5 }, { 0, y, 0 }, bands[i])
			c:box("Root", { w + 0.5, 1.05, w - 1.2 }, { 0, y, 0 }, bands[i])
		end
		-- Costura en zigzag y manchas de neón (como una hélice de ADN)
		for i = -3, 3 do
			c:box("Root", { 1.2, 0.8, 0.6 }, { i * 1.1, (i % 2 == 0) and 0.3 or -0.3, -3.9 }, "#FFFFFF", { role = "detail" })
		end
		for _, s in ipairs({ { 2.4, 2.6, -3.1, "#2BE0AA" }, { -2.2, -2.2, -3.2, "#FF4FD8" }, { 3.6, -1.2, 1.2, "#2BE0AA" }, { -3.5, 1.6, 1, "#FF4FD8" } }) do
			local side = math.abs(s[1]) > 3
			c:box("Root", { side and 0.5 or 1.4, 1.4, side and 1.4 or 0.5 }, { s[1], s[2], s[3] }, s[4], { neon = true })
		end
	end,
	["Meteorito"] = function(c, A, B)
		local rock = "#4A3A6B"
		c:rbox("Root", { 8, 7, 7.5 }, { 0, 0, 0 }, rock, { bevel = 1.5, tiles = { faces = "FBLRT", step = 2.2, color = "#5E4A85" } })
		c:rbox("Root", { 4, 4, 4 }, { 3, 2.4, -1 }, "#3A2D55", { bevel = 1 })
		c:rbox("Root", { 4, 3, 4 }, { -2.6, -2.6, 1.4 }, "#3A2D55", { bevel = 1 })
		for _, g in ipairs({ { -1, 1, -3.9, 30, 4 }, { 2, -1.4, -3.9, -40, 3 }, { -4.1, 0.6, 0, 80, 3.5 } }) do
			c:box("Root", { 0.6, g[5], 0.4 }, { g[1], g[2], g[3] }, "#B15CFF", { neon = true, rot = { 0, (math.abs(g[1]) > 4) and 90 or 0, g[4] } })
		end
		for i = 1, 3 do
			c:box("Root", { 4 - i, 4 - i, 2.2 }, { 0, 0.5 * i, 3.8 + i * 2 }, (i == 1) and "#FFB21E" or "#FF6A1A", { neon = true, alpha = 0.15 * i })
		end
	end,
}
