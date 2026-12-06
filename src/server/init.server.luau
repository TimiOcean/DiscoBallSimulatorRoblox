-- Disco Ball Simulator 2000 – Roblox edition: server entry point.
local ClubBuilder = require(script.ClubBuilder)
local GameService = require(script.GameService)

local club = ClubBuilder.build()
GameService.start(club)
