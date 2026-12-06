--[[
	Disco Ball Simulator 2000 – Roblox edition
	All tunable numbers live here. Change values, press Play, done.

	Currencies
	  Hype – earned during a night, spent on rentals at the bar. Resets on Last Call.
	  $    – earned from drops, paid out on Last Call, spent on permanent upgrades. Saved.
]]

local Config = {}

-- ─────────────────────────────────────────────────────────────── Disco ball
Config.Ball = {
	baseHypePerSpin = 5, -- hype per click at spin speed 1
	spinImpulse = 2.2, -- spin speed added per click (rad/s)
	maxSpin = 10, -- spin speed cap (rad/s)
	spinDecay = 0.45, -- exponential decay per second (higher = stops faster)
	hypeExponent = 1.2, -- hype ∝ spin ^ exponent (same curve as the Unity build)
	modifierRange = 0.15, -- random ±15 % per spin
	clickCooldown = 0.1, -- seconds between counted clicks per player
	critMultiplier = 5,
	superCritMultiplier = 20,
	interactDistance = 18, -- studs, for click + prompt
}

-- ─────────────────────────────────────────────────────────────── Dirt
Config.Dirt = {
	startDirt = 0.6, -- 0 = clean, 1 = filthy. "A Fresh Start" sets this to 0.
	secondsToFullyDirty = 120,
	dirtyHypeFactor = 0.05, -- fully dirty ball earns 5 % hype
	scrubStrength = 0.25, -- dirt removed per scrub
	scrubHoldSeconds = 0.6,
}

-- ─────────────────────────────────────────────────────────────── Drops ($)
-- Drop n is reached at firstDrop * dropFactor^(n-1) total hype this night.
-- Drop n pays (startingPayout * n + Better Drops bonus) $ – banked on Last Call.
Config.Drops = {
	firstDrop = 1000,
	dropFactor = 10,
	startingPayout = 1,
}

-- ─────────────────────────────────────────────────────────────── Effects
-- Each effect is a station in the club. Walk up and press the prompt.
--   charged → press to activate → active for `duration` seconds → empty
--   empty   → hold to refill (refillSeconds) → charged
-- An effect must be rented at the bar before it works.
Config.Effects = {
	Fog = {
		displayName = "Fog Machine",
		rental = "fog",
		duration = 20,
		refillSeconds = 3,
		hypeMult = 2, -- while active
	},
	Laser = {
		displayName = "Laser",
		rental = "laser",
		duration = 15,
		refillSeconds = 4,
		flatHypePerBeamPerSecond = 400, -- × all multipliers
		beams = 6,
		critChanceBonus = 0.1, -- while active
	},
	Strobe = {
		displayName = "Strobe",
		rental = "strobe",
		duration = 12,
		refillSeconds = 4,
		hypeMult = 1.5,
		flashesPerSecond = 3, -- kept low on purpose (photosensitivity)
	},
	Motor = {
		displayName = "Disco Motor",
		rental = "motor",
		duration = 30, -- battery lifetime
		refillSeconds = 3, -- battery charge time
		motorSpin = 3, -- minimum spin while running
		hypeTickSeconds = 1,
	},
}
Config.EffectOrder = { "Fog", "Laser", "Strobe", "Motor" }

-- ─────────────────────────────────────────────────────────────── Rentals (Hype, per night)
-- kind: "mult" multiplies all hype · "unlock" enables an effect / tool · "effectMult" boosts one effect
-- prop: name of a club prop that lights up when rented (see ClubBuilder)
Config.Rentals = {
	{ id = "sponge", name = "Cleaning Sponge", cost = 25, kind = "unlock", desc = "Hold F at the disco ball to scrub off dirt." },
	{ id = "barsign", name = "Bar Sign", cost = 250, kind = "mult", hypeMult = 1.5, prop = "BarSign", desc = "x1.5 Hype." },
	{ id = "ball1", name = "Bigger Disco Ball", cost = 750, kind = "mult", hypeMult = 2, ballScale = 1.25, desc = "x2 Hype. Bigger ball." },
	{ id = "fog", name = "Fog Machine", cost = 1300, kind = "unlock", desc = "Unlocks the fog machine: x2 Hype while foggy." },
	{ id = "decoration", name = "Party Decoration", cost = 1700, kind = "mult", hypeMult = 1.3, prop = "Garlands", desc = "x1.3 Hype." },
	{ id = "booze", name = "Restock Booze", cost = 3000, kind = "mult", hypeMult = 1.25, prop = "Bottles", desc = "x1.25 Hype." },
	{ id = "poster", name = "Poster", cost = 9000, kind = "mult", hypeMult = 1.3, prop = "Posters", desc = "x1.3 Hype." },
	{ id = "fan", name = "Ceiling Fan", cost = 12000, kind = "mult", hypeMult = 1.1, dirtFactor = 0.7, prop = "CeilingFan", desc = "x1.1 Hype. Dirt builds up slower." },
	{ id = "motor", name = "Disco Motor", cost = 15000, kind = "unlock", desc = "Unlocks the motor: the ball keeps spinning on its own." },
	{ id = "speakers", name = "Speakers", cost = 38000, kind = "mult", hypeMult = 1.5, prop = "Speakers", desc = "x1.5 Hype." },
	{ id = "facets1", name = "More Facets", cost = 40000, kind = "mult", hypeMult = 1.4, beams = 4, desc = "x1.4 Hype. More light beams." },
	{ id = "fog2", name = "Denser Fog Fluid", cost = 270000, kind = "effectMult", effect = "Fog", hypeMult = 2, requires = "fog", desc = "Fog bonus x2." },
	{ id = "facets2", name = "More Facets 2", cost = 300000, kind = "mult", hypeMult = 1.4, beams = 4, desc = "x1.4 Hype. Even more beams." },
	{ id = "laser", name = "Laser", cost = 400000, kind = "unlock", desc = "Unlocks the laser: flat Hype per beam and more crits." },
	{ id = "strobe", name = "Strobe", cost = 2000000, kind = "unlock", desc = "Unlocks the strobe: x1.5 Hype while flashing." },
	{ id = "motor2", name = "Advanced Motor", cost = 3000000, kind = "effectMult", effect = "Motor", hypeMult = 2, requires = "motor", desc = "Motor Hype x2." },
	{ id = "ball2", name = "Even Bigger Disco Ball", cost = 8000000, kind = "mult", hypeMult = 2, ballScale = 1.25, requires = "ball1", desc = "x2 Hype. Huge ball." },
	{ id = "laser2", name = "Better Lasers", cost = 10000000, kind = "effectMult", effect = "Laser", hypeMult = 2, requires = "laser", desc = "Laser Hype x2." },
	{ id = "facets3", name = "More Facets 3", cost = 32000000, kind = "mult", hypeMult = 1.4, beams = 4, desc = "x1.4 Hype. Maximum sparkle." },
}

-- ─────────────────────────────────────────────────────────────── Permanent upgrades ($, saved)
-- costs[i] is the price of level i. valuePerLevel is used by the game code per id.
Config.Perma = {
	{ id = "spinPower", name = "Spin Power", costs = { 3, 4, 8, 16 }, valuePerLevel = 0.25, desc = "Manual spins create +{value} Hype." , format = "percent" },
	{ id = "critChance", name = "Critical Spinner", costs = { 2, 3, 4, 12 }, valuePerLevel = 0.04, desc = "{value} chance for Critical Spins.", format = "percent" },
	{ id = "critMult", name = "Constructive Criticality", costs = { 3, 6, 10, 16 }, valuePerLevel = 1, desc = "Critical Spins: +{value}x multiplier.", requires = "critChance" },
	{ id = "superCrit", name = "Supercriticals", costs = { 8, 14, 22, 34 }, valuePerLevel = 0.02, desc = "{value} chance for Critical Spins to become Supercritical.", format = "percent", requires = "critChance" },
	{ id = "freshStart", name = "A Fresh Start", costs = { 11 }, valuePerLevel = 0, desc = "Start each night with a clean disco ball." },
	{ id = "startSponge", name = "Cleaning Enthusiast", costs = { 8 }, valuePerLevel = 0, desc = "Start each night with the sponge already rented." },
	{ id = "betterDrops", name = "Better Drops", costs = { 2, 3, 4, 8, 12, 20 }, valuePerLevel = 1, desc = "Each drop pays ${value} more." },
	{ id = "motorPower", name = "Motor Power", costs = { 5, 12, 20, 32 }, valuePerLevel = 0.2, desc = "Disco Motor creates +{value} Hype.", format = "percent" },
	{ id = "quickRefill", name = "Quick Refill", costs = { 6, 14, 26 }, valuePerLevel = 0.25, desc = "Effects refill {value} faster.", format = "percent" },
	{ id = "longerEffects", name = "Longer Effects", costs = { 6, 14, 26 }, valuePerLevel = 0.2, desc = "Effects last {value} longer.", format = "percent" },
	{ id = "shoppingCart", name = "Shopping Cart", costs = { 18 }, valuePerLevel = 0, desc = "Unlocks a button that rents everything you can afford." },
}

-- ─────────────────────────────────────────────────────────────── Look & feel
Config.Music = {
	-- Upload DiscoLoop.mp3 to Roblox (Creator Hub → Audio) and paste the id, e.g. "rbxassetid://123456".
	soundId = "",
	volume = 0.5,
	bpm = 120, -- dance floor + crowd pulse
}

Config.Font = Enum.Font.Arcade

Config.DataStoreName = "DiscoBallSim2000_v1"

return Config
