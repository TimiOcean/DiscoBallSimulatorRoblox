--[[
	Colour palettes taken 1:1 from the Unity build (Assets/Materials/DiscoPalette.asset).
	Level 0 is greyscale: the club starts colourless and gains colour with every drop,
	exactly like the original's per-level palette shift.

	Each palette has 9 slots (same order as the Unity asset):
	  1 void · 2 wall · 3 coolAccent · 4 mid · 5 shadow · 6 warmAccent · 7 brightAccent · 8 highlight · 9 white
]]

local Palette = {}

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local raw = {
	{ "000000", "545454", "747474", "595959", "3D3D3D", "BCBCBC", "D7D7D7", "FFFFFF", "FFFFFF" },
	{ "201626", "2B3840", "385C71", "514C63", "2B3840", "7C6687", "BA8DAD", "EFB5DF", "EFB5DF" },
	{ "000000", "2D4A54", "0C7374", "484C59", "3C2B3D", "BC4A9B", "D7909D", "FFD8BA", "FFFFFF" },
	{ "151311", "34683C", "8AA754", "312772", "1D1440", "BF6A1F", "FFBF01", "FFF3BC", "FFFFFF" },
	{ "0D0D15", "282245", "6B50EB", "352B68", "290E1C", "F27027", "F19B02", "FFE2C9", "FFFFFF" },
	{ "280000", "570000", "45330E", "B10F2E", "280000", "983E30", "EF854E", "FDFFFF", "FFFFFF" },
	{ "0D0D15", "452241", "EB50DF", "682B60", "290E1C", "469D1E", "6CD15E", "C9FF89", "FFFFFF" },
	{ "000000", "8C1EFF", "4C1B7F", "560CA4", "1A082D", "D50054", "FF901F", "FFD319", "FFFFFF" },
}

export type Swatch = {
	void: Color3,
	wall: Color3,
	coolAccent: Color3,
	mid: Color3,
	shadow: Color3,
	warmAccent: Color3,
	brightAccent: Color3,
	highlight: Color3,
	white: Color3,
}

Palette.Levels = {} :: { Swatch }
for _, row in raw do
	table.insert(Palette.Levels, {
		void = hex(row[1]),
		wall = hex(row[2]),
		coolAccent = hex(row[3]),
		mid = hex(row[4]),
		shadow = hex(row[5]),
		warmAccent = hex(row[6]),
		brightAccent = hex(row[7]),
		highlight = hex(row[8]),
		white = hex(row[9]),
	})
end

-- UI colours: the "neon night" palette (level 2) as a stable base for menus.
Palette.UI = {
	background = hex("140E1A"),
	panel = hex("201626"),
	panelLight = hex("3C2B3D"),
	text = hex("FFD8BA"),
	textDim = hex("D7909D"),
	accent = hex("BC4A9B"),
	accent2 = hex("0C7374"),
	gold = hex("F19B02"),
	good = hex("6CD15E"),
	bad = hex("D50054"),
	crit = hex("FFBF01"),
	superCrit = hex("EB50DF"),
}

--- Palette for a drop level (0-based). Levels past the last palette reuse the last one.
function Palette.forLevel(level: number): Swatch
	local index = math.clamp(level + 1, 1, #Palette.Levels)
	return Palette.Levels[index]
end

--- Colour list used for dance floor tiles and light beams at this level.
function Palette.accents(level: number): { Color3 }
	local p = Palette.forLevel(level)
	return { p.coolAccent, p.warmAccent, p.brightAccent, p.highlight, p.mid }
end

return Palette
