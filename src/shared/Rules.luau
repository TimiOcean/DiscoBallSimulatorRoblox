-- Pure game-rule helpers shared by server (authoritative) and client (UI previews).

local Config = require(script.Parent.Config)

local Rules = {}

Rules.rentalById = {} :: { [string]: any }
for _, def in Config.Rentals do
	Rules.rentalById[def.id] = def
end

Rules.permaById = {} :: { [string]: any }
for _, def in Config.Perma do
	Rules.permaById[def.id] = def
end

export type Rentals = { [string]: boolean }
export type PermaLevels = { [string]: number }

function Rules.permaLevel(levels: PermaLevels, id: string): number
	return levels[id] or 0
end

function Rules.permaValue(levels: PermaLevels, id: string): number
	local def = Rules.permaById[id]
	if not def then
		return 0
	end
	return Rules.permaLevel(levels, id) * def.valuePerLevel
end

--- Price of the next level, or nil when maxed.
function Rules.permaNextCost(levels: PermaLevels, id: string): number?
	local def = Rules.permaById[id]
	if not def then
		return nil
	end
	return def.costs[Rules.permaLevel(levels, id) + 1]
end

function Rules.permaUnlocked(levels: PermaLevels, id: string): boolean
	local def = Rules.permaById[id]
	if not def then
		return false
	end
	return def.requires == nil or Rules.permaLevel(levels, def.requires) > 0
end

function Rules.rentalUnlocked(rentals: Rentals, id: string): boolean
	local def = Rules.rentalById[id]
	return def ~= nil and (def.requires == nil or rentals[def.requires] == true)
end

--- Product of all owned "mult" rentals (props, ball, facets).
function Rules.rentalMult(rentals: Rentals): number
	local m = 1
	for id in rentals do
		local def = Rules.rentalById[id]
		if def and def.kind == "mult" and def.hypeMult then
			m *= def.hypeMult
		end
	end
	return m
end

--- Product of owned "effectMult" rentals for one effect (e.g. Denser Fog Fluid).
function Rules.effectRentalMult(rentals: Rentals, effect: string): number
	local m = 1
	for id in rentals do
		local def = Rules.rentalById[id]
		if def and def.kind == "effectMult" and def.effect == effect then
			m *= def.hypeMult
		end
	end
	return m
end

function Rules.beamCount(rentals: Rentals): number
	local n = 4
	for id in rentals do
		local def = Rules.rentalById[id]
		if def and def.beams then
			n += def.beams
		end
	end
	return n
end

function Rules.ballScale(rentals: Rentals): number
	local s = 1
	for id in rentals do
		local def = Rules.rentalById[id]
		if def and def.ballScale then
			s *= def.ballScale
		end
	end
	return s
end

function Rules.dirtRate(rentals: Rentals): number
	local r = 1
	for id in rentals do
		local def = Rules.rentalById[id]
		if def and def.dirtFactor then
			r *= def.dirtFactor
		end
	end
	return r
end

function Rules.dirtHypeFactor(dirt: number): number
	return 1 + (Config.Dirt.dirtyHypeFactor - 1) * math.clamp(dirt, 0, 1)
end

function Rules.effectDuration(levels: PermaLevels, effect: string): number
	return Config.Effects[effect].duration * (1 + Rules.permaValue(levels, "longerEffects"))
end

function Rules.effectRefillSeconds(levels: PermaLevels, effect: string): number
	return Config.Effects[effect].refillSeconds / (1 + Rules.permaValue(levels, "quickRefill"))
end

function Rules.critChance(levels: PermaLevels, laserActive: boolean): number
	local c = Rules.permaValue(levels, "critChance")
	if laserActive then
		c += Config.Effects.Laser.critChanceBonus
	end
	return math.clamp(c, 0, 1)
end

function Rules.critMultiplier(levels: PermaLevels): number
	return Config.Ball.critMultiplier + Rules.permaValue(levels, "critMult")
end

function Rules.superCritChance(levels: PermaLevels): number
	return math.clamp(Rules.permaValue(levels, "superCrit"), 0, 1)
end

--- Total hype needed for drop n (1-based).
function Rules.dropThreshold(n: number): number
	if n <= 0 then
		return 0
	end
	return Config.Drops.firstDrop * Config.Drops.dropFactor ^ (n - 1)
end

function Rules.dropsFor(nightHype: number): number
	local n = 0
	while nightHype >= Rules.dropThreshold(n + 1) do
		n += 1
		if n > 60 then
			break
		end
	end
	return n
end

function Rules.dropPayout(n: number, levels: PermaLevels): number
	return Config.Drops.startingPayout * n + Rules.permaValue(levels, "betterDrops")
end

--- $ paid out on Last Call for reaching `drops` drops.
function Rules.nightPayout(drops: number, levels: PermaLevels): number
	local total = 0
	for n = 1, drops do
		total += Rules.dropPayout(n, levels)
	end
	return math.floor(total)
end

return Rules
