-- Disco Ball Simulator 2000 – Roblox edition: client entry point.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Store = require(script.Store)
local Hud = require(script.Hud)
local RentalShop = require(script.RentalShop)
local UpgradeScreen = require(script.UpgradeScreen)
local ClubVisuals = require(script.ClubVisuals)

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
local club = Workspace:WaitForChild("Club") :: Model

Hud.init(club)
RentalShop.init(club, remotes)
UpgradeScreen.init(remotes, function(open)
	Hud.setVisible(not open)
	if open then
		RentalShop.close()
	end
end)
ClubVisuals.init(club)

local function event(name: string): RemoteEvent
	return remotes:WaitForChild(name) :: RemoteEvent
end

event("State").OnClientEvent:Connect(Store.set)
event("Popup").OnClientEvent:Connect(Hud.popup)
event("Notify").OnClientEvent:Connect(Hud.toast)
event("Drop").OnClientEvent:Connect(Hud.drop)
