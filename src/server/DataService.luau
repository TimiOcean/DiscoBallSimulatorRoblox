--[[
	Saves the permanent progress ($, permanent upgrade levels, nights played).
	The night itself (Hype, rentals, dirt) is never saved, same as the Unity build.

	In Studio: Game Settings → Security → "Enable Studio Access to API Services" to test saving.
	Without it the game still runs, progress just isn't kept.
]]

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local DataService = {}

export type Profile = {
	dollars: number,
	perma: { [string]: number },
	nights: number,
	bestDrops: number,
}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStore unavailable, progress will not be saved:", result)
	end
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

function DataService.defaultProfile(): Profile
	return { dollars = 0, perma = {}, nights = 0, bestDrops = 0 }
end

local function sanitize(data: any): Profile
	local profile = DataService.defaultProfile()
	if type(data) ~= "table" then
		return profile
	end
	profile.dollars = tonumber(data.dollars) or 0
	profile.nights = tonumber(data.nights) or 0
	profile.bestDrops = tonumber(data.bestDrops) or 0
	if type(data.perma) == "table" then
		for id, level in data.perma do
			if type(id) == "string" and tonumber(level) then
				profile.perma[id] = tonumber(level) :: number
			end
		end
	end
	return profile
end

function DataService.load(player: Player): Profile
	if not store then
		return DataService.defaultProfile()
	end
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(keyFor(player))
		end)
		if ok then
			return sanitize(result)
		end
		warn(("[DataService] load failed (attempt %d): %s"):format(attempt, tostring(result)))
		task.wait(attempt)
	end
	return DataService.defaultProfile()
end

function DataService.save(player: Player, profile: Profile)
	if not store then
		return
	end
	local payload = {
		dollars = profile.dollars,
		perma = profile.perma,
		nights = profile.nights,
		bestDrops = profile.bestDrops,
	}
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			(store :: DataStore):SetAsync(keyFor(player), payload, { player.UserId })
		end)
		if ok then
			return
		end
		warn(("[DataService] save failed (attempt %d): %s"):format(attempt, tostring(err)))
		if RunService:IsStudio() and tostring(err):find("API Services") then
			return
		end
		task.wait(attempt)
	end
end

return DataService
