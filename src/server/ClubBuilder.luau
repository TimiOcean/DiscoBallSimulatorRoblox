--[[
	Builds the placeholder nightclub at runtime.

	If Workspace already contains a model/folder named "Club", nothing is built and your
	hand-made club is used instead. Easiest workflow to customise the map:
	  1. Press Play once, select Workspace.Club, copy it (Ctrl+C).
	  2. Stop, paste it into Workspace (Ctrl+V) and rebuild/move whatever you like.
	The game only cares about these names inside Club:
	  DiscoBall (Model, PrimaryPart = Core)      · BallPrompts (Part with ProximityPrompts "Spin"/"Scrub")
	  Stations/Fog|Laser|Strobe|Motor|Bar|LastCall (each with a part holding ProximityPrompt "Interact")
	  DanceFloor (parts with attribute DanceTile)  · Props/<PropName>  · Crowd  · StrobeLamp · LaserTargets
	Any part with a string attribute "PaletteRole" (void, wall, coolAccent, mid, shadow,
	warmAccent, brightAccent, highlight, white) is recoloured on every drop.
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local ClubBuilder = {}

local ROOM_W, ROOM_D, ROOM_H = 80, 60, 24
local BALL_CENTER = Vector3.new(0, 12, 0)
local BALL_RADIUS = 3
local MAX_BEAMS = 16

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CastShadow = false
	local role = props.PaletteRole
	props.PaletteRole = nil
	local parent = props.Parent
	props.Parent = nil
	for k, v in props do
		(p :: any)[k] = v
	end
	if role then
		p:SetAttribute("PaletteRole", role)
	end
	p.Parent = parent
	return p
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function prompt(parent: Instance, name: string, action: string, object: string, key: Enum.KeyCode, hold: number): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = key
	pp.HoldDuration = hold
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

local function label(p: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Config.Font
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = gui
	gui.Parent = p
end

local function buildRoom(club: Model)
	local room = folder("Room", club)
	part({ Name = "Floor", Size = Vector3.new(ROOM_W, 1, ROOM_D), Position = Vector3.new(0, -0.5, 0), PaletteRole = "void", Material = Enum.Material.Concrete, Parent = room })
	part({ Name = "Ceiling", Size = Vector3.new(ROOM_W, 1, ROOM_D), Position = Vector3.new(0, ROOM_H + 0.5, 0), PaletteRole = "void", Parent = room })
	local walls = {
		{ "WallBack", Vector3.new(ROOM_W, ROOM_H, 1), Vector3.new(0, ROOM_H / 2, -ROOM_D / 2 - 0.5) },
		{ "WallFront", Vector3.new(ROOM_W, ROOM_H, 1), Vector3.new(0, ROOM_H / 2, ROOM_D / 2 + 0.5) },
		{ "WallLeft", Vector3.new(1, ROOM_H, ROOM_D), Vector3.new(-ROOM_W / 2 - 0.5, ROOM_H / 2, 0) },
		{ "WallRight", Vector3.new(1, ROOM_H, ROOM_D), Vector3.new(ROOM_W / 2 + 0.5, ROOM_H / 2, 0) },
	}
	for _, w in walls do
		part({ Name = w[1], Size = w[2], Position = w[3], PaletteRole = "wall", Material = Enum.Material.Brick, Parent = room })
	end
	-- LED strips along the floor and ceiling edges
	local strips = folder("LedStrips", room)
	for _, y in { 0.3, ROOM_H - 0.3 } do
		local role = if y < 1 then "coolAccent" else "warmAccent"
		part({ Name = "Strip", Size = Vector3.new(ROOM_W, 0.4, 0.3), Position = Vector3.new(0, y, -ROOM_D / 2 + 0.15), Material = Enum.Material.Neon, PaletteRole = role, Parent = strips })
		part({ Name = "Strip", Size = Vector3.new(ROOM_W, 0.4, 0.3), Position = Vector3.new(0, y, ROOM_D / 2 - 0.15), Material = Enum.Material.Neon, PaletteRole = role, Parent = strips })
		part({ Name = "Strip", Size = Vector3.new(0.3, 0.4, ROOM_D), Position = Vector3.new(-ROOM_W / 2 + 0.15, y, 0), Material = Enum.Material.Neon, PaletteRole = role, Parent = strips })
		part({ Name = "Strip", Size = Vector3.new(0.3, 0.4, ROOM_D), Position = Vector3.new(ROOM_W / 2 - 0.15, y, 0), Material = Enum.Material.Neon, PaletteRole = role, Parent = strips })
	end
	-- Stage + DJ booth at the back
	part({ Name = "Stage", Size = Vector3.new(34, 2, 10), Position = Vector3.new(0, 1, -25), PaletteRole = "mid", Material = Enum.Material.WoodPlanks, Parent = room })
	part({ Name = "StageEdge", Size = Vector3.new(34, 0.3, 0.3), Position = Vector3.new(0, 2, -19.9), PaletteRole = "brightAccent", Material = Enum.Material.Neon, Parent = room })
	local booth = part({ Name = "DJBooth", Size = Vector3.new(8, 3.5, 3), Position = Vector3.new(0, 3.75, -24), PaletteRole = "shadow", Parent = room })
	label(booth, Enum.NormalId.Front, "DJ", Color3.new(1, 1, 1))
	part({ Name = "DJBoothTrim", Size = Vector3.new(8.2, 0.3, 3.2), Position = Vector3.new(0, 5.6, -24), PaletteRole = "warmAccent", Material = Enum.Material.Neon, Parent = room })
	-- Spawn near the entrance, looking at the dance floor
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "Spawn"
	spawnLocation.Anchored = true
	spawnLocation.Size = Vector3.new(6, 0.2, 6)
	spawnLocation.CFrame = CFrame.new(0, 0.1, 24)
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	local decal = spawnLocation:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawnLocation.Parent = room
end

local function buildDanceFloor(club: Model)
	local floor = folder("DanceFloor", club)
	local tiles, size = 8, 5
	local offset = (tiles - 1) * size / 2
	for x = 0, tiles - 1 do
		for z = 0, tiles - 1 do
			local t = part({
				Name = "Tile",
				Size = Vector3.new(size - 0.15, 0.2, size - 0.15),
				Position = Vector3.new(x * size - offset, 0.1, z * size - offset),
				Material = Enum.Material.Neon,
				Color = Color3.fromRGB(60, 60, 60),
				Parent = floor,
			})
			t:SetAttribute("DanceTile", true)
			t:SetAttribute("TileX", x)
			t:SetAttribute("TileZ", z)
		end
	end
end

local function buildDiscoBall(club: Model)
	local ball = model("DiscoBall", club)
	local core = part({
		Name = "Core",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (BALL_RADIUS * 2 - 0.3),
		Position = BALL_CENTER,
		Color = Color3.fromRGB(40, 40, 40),
		CanCollide = false,
		Parent = ball,
	})
	ball.PrimaryPart = core

	-- Mirror facets: rings of small square tiles around the sphere
	local facets = folder("Facets", ball)
	local rings = 12
	local tileSize = 2 * math.pi * BALL_RADIUS / 24
	local greys = { Color3.fromHex("BCBCBC"), Color3.fromHex("D7D7D7"), Color3.fromHex("FFFFFF"), Color3.fromHex("747474") }
	local index = 0
	for i = 1, rings - 1 do
		local lat = -math.pi / 2 + i * math.pi / rings
		local count = math.max(6, math.floor(2 * math.pi * BALL_RADIUS * math.cos(lat) / tileSize))
		for j = 0, count - 1 do
			index += 1
			local lon = j * 2 * math.pi / count
			local cf = CFrame.new(BALL_CENTER) * CFrame.Angles(0, lon, 0) * CFrame.Angles(lat, 0, 0) * CFrame.new(0, 0, -BALL_RADIUS)
			local f = part({
				Name = "Facet",
				Size = Vector3.new(tileSize * 0.9, tileSize * 0.9, 0.2),
				CFrame = cf,
				Color = greys[(index % #greys) + 1],
				Reflectance = 0.35,
				Material = Enum.Material.Glass,
				CanCollide = false,
				Parent = facets,
			})
			f:SetAttribute("BaseColor", f.Color)
		end
	end

	-- Light beams: spotlights + visible beams (beams only show in fog, like the haze shader)
	for i = 1, MAX_BEAMS do
		local lon = i * 2.39996
		local y = -0.85 + 0.95 * ((i * 0.618034) % 1)
		local r = math.sqrt(1 - y * y)
		local dir = Vector3.new(math.cos(lon) * r, y, math.sin(lon) * r)
		local a0 = Instance.new("Attachment")
		a0.Name = "Beam" .. i
		a0.CFrame = CFrame.lookAt(dir * BALL_RADIUS, dir * (BALL_RADIUS + 1))
		a0.Parent = core
		local a1 = Instance.new("Attachment")
		a1.Name = "BeamEnd" .. i
		a1.Position = dir * 45
		a1.Parent = core
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Angle = 14
		light.Range = 45
		light.Brightness = 6
		light.Shadows = false
		light.Enabled = false
		light.Parent = a0
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = 0.25
		beam.Width1 = 3
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new(0.55, 1)
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = a0
	end

	-- Chain + motor housing on the ceiling
	part({ Name = "Chain", Shape = Enum.PartType.Cylinder, Size = Vector3.new(ROOM_H - BALL_CENTER.Y - BALL_RADIUS, 0.25, 0.25), CFrame = CFrame.new(0, (ROOM_H + BALL_CENTER.Y + BALL_RADIUS) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromHex("595959"), Material = Enum.Material.Metal, CanCollide = false, Parent = club })
	part({ Name = "MotorHousing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 2.5, 2.5), CFrame = CFrame.new(0, ROOM_H - 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2), PaletteRole = "shadow", Material = Enum.Material.Metal, Parent = club })

	-- Prompts live on an invisible part under the ball so they are reachable from the floor
	local promptPart = part({ Name = "BallPrompts", Size = Vector3.new(1, 1, 1), Position = Vector3.new(0, 4.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = club })
	local spin = prompt(promptPart, "Spin", "Spin", "Disco Ball", Enum.KeyCode.E, 0)
	spin.MaxActivationDistance = Config.Ball.interactDistance
	local scrub = prompt(promptPart, "Scrub", "Scrub", "Disco Ball", Enum.KeyCode.F, Config.Dirt.scrubHoldSeconds)
	scrub.MaxActivationDistance = Config.Ball.interactDistance
	scrub.UIOffset = Vector2.new(0, 70)

	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = Config.Ball.interactDistance + 12
	click.Parent = ball
end

local function station(stations: Folder, name: string, objectText: string, actionText: string, hold: number): Model
	local m = model(name, stations)
	m:SetAttribute("ObjectText", objectText)
	return m
end

local function buildStations(club: Model)
	local stations = folder("Stations", club)

	-- Fog machine (stage left)
	local fog = station(stations, "Fog", "Fog Machine", "Activate", 0)
	local fogBody = part({ Name = "Body", Size = Vector3.new(4, 2.5, 3), Position = Vector3.new(-12, 3.25, -23), PaletteRole = "shadow", Material = Enum.Material.Metal, Parent = fog })
	part({ Name = "Nozzle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 1, 1), CFrame = CFrame.new(-12, 3.5, -20.9) * CFrame.Angles(0, math.pi / 2, 0), Color = Color3.fromHex("3D3D3D"), Material = Enum.Material.Metal, Parent = fog })
	part({ Name = "Tank", Size = Vector3.new(0.6, 1.8, 2.6), Position = Vector3.new(-14.2, 3.25, -23), Material = Enum.Material.Neon, PaletteRole = "coolAccent", Parent = fog })
	fog.PrimaryPart = fogBody
	prompt(fogBody, "Interact", "Activate", "Fog Machine", Enum.KeyCode.E, 0)
	local fogOut = Instance.new("Attachment")
	fogOut.Name = "FogOut"
	fogOut.Position = Vector3.new(0, 0.25, 2.2)
	fogOut.Parent = fogBody
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = 0
	smoke.Lifetime = NumberRange.new(5, 8)
	smoke.Speed = NumberRange.new(6, 10)
	smoke.SpreadAngle = Vector2.new(25, 15)
	smoke.Acceleration = Vector3.new(0, 0.6, 0)
	smoke.Drag = 0.6
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 14) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(1, 1) })
	smoke.Color = ColorSequence.new(Color3.fromHex("D7909D"))
	smoke.LightInfluence = 0.6
	smoke.EmissionDirection = Enum.NormalId.Front
	smoke.Enabled = true
	smoke.Parent = fogOut

	-- Laser (stage right)
	local laser = station(stations, "Laser", "Laser", "Activate", 0)
	local laserBody = part({ Name = "Body", Size = Vector3.new(3, 2, 3), Position = Vector3.new(12, 3, -23), PaletteRole = "shadow", Material = Enum.Material.Metal, Parent = laser })
	part({ Name = "Lens", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.2, 1.2), CFrame = CFrame.new(12, 3.2, -21.4) * CFrame.Angles(0, math.pi / 2, 0), Material = Enum.Material.Neon, PaletteRole = "brightAccent", Parent = laser })
	laser.PrimaryPart = laserBody
	prompt(laserBody, "Interact", "Activate", "Laser", Enum.KeyCode.E, 0)
	local origin = Instance.new("Attachment")
	origin.Name = "Origin"
	origin.Position = Vector3.new(0, 0.2, 1.8)
	origin.Parent = laserBody
	local targets = part({ Name = "LaserTargets", Size = Vector3.new(1, 1, 1), Position = Vector3.new(0, 10, ROOM_D / 2 - 1), Transparency = 1, CanCollide = false, CanQuery = false, Parent = club })
	for i = 1, Config.Effects.Laser.beams do
		local t = Instance.new("Attachment")
		t.Name = "Target" .. i
		t.Parent = targets
		local beam = Instance.new("Beam")
		beam.Name = "LaserBeam" .. i
		beam.Attachment0 = origin
		beam.Attachment1 = t
		beam.Width0 = 0.12
		beam.Width1 = 0.2
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new(0.1)
		beam.Enabled = false
		beam.Parent = laserBody
	end

	-- Strobe (left wall, on a stand)
	local strobe = station(stations, "Strobe", "Strobe", "Activate", 0)
	part({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5, 0.4, 0.4), CFrame = CFrame.new(-28, 2.5, -8) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromHex("3D3D3D"), Material = Enum.Material.Metal, Parent = strobe })
	local lamp = part({ Name = "Lamp", Size = Vector3.new(3, 2, 1.5), Position = Vector3.new(-28, 5.8, -8), PaletteRole = "shadow", Material = Enum.Material.Metal, Parent = strobe })
	part({ Name = "Face", Size = Vector3.new(2.6, 1.6, 0.2), Position = Vector3.new(-28, 5.8, -7.2), Material = Enum.Material.Neon, Color = Color3.fromHex("FFFFFF"), Transparency = 0.6, Parent = strobe })
	strobe.PrimaryPart = lamp
	prompt(lamp, "Interact", "Activate", "Strobe", Enum.KeyCode.E, 0)
	local strobeLamp = part({ Name = "StrobeLamp", Size = Vector3.new(2, 0.4, 2), Position = Vector3.new(0, ROOM_H - 0.3, 8), Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Transparency = 0.8, Parent = club })
	local strobeLight = Instance.new("PointLight")
	strobeLight.Name = "Flash"
	strobeLight.Range = 60
	strobeLight.Brightness = 0
	strobeLight.Shadows = false
	strobeLight.Parent = strobeLamp

	-- Disco Motor battery dock (right side of the dance floor)
	local motor = station(stations, "Motor", "Disco Motor", "Start", 0)
	local dock = part({ Name = "Dock", Size = Vector3.new(3, 4, 2), Position = Vector3.new(26, 2, -8), PaletteRole = "shadow", Material = Enum.Material.Metal, Parent = motor })
	part({ Name = "Battery", Size = Vector3.new(1.6, 2.6, 0.3), Position = Vector3.new(26, 2.2, -6.9), Material = Enum.Material.Neon, PaletteRole = "brightAccent", Parent = motor })
	motor.PrimaryPart = dock
	prompt(dock, "Interact", "Start", "Disco Motor", Enum.KeyCode.E, 0)
	local cable = part({ Name = "Cable", Size = Vector3.new(0.2, ROOM_H - 4, 0.2), Position = Vector3.new(26, 4 + (ROOM_H - 4) / 2, -8.9), Color = Color3.fromHex("151311"), Parent = motor })
	cable.CanCollide = false

	-- Bar (right wall): rental shop
	local bar = station(stations, "Bar", "Bar", "Rent upgrades", 0)
	local counter = part({ Name = "Counter", Size = Vector3.new(3, 4, 20), Position = Vector3.new(33, 2, 14), PaletteRole = "mid", Material = Enum.Material.Wood, Parent = bar })
	part({ Name = "CounterTop", Size = Vector3.new(3.4, 0.3, 20.4), Position = Vector3.new(33, 4.15, 14), PaletteRole = "warmAccent", Material = Enum.Material.Neon, Parent = bar })
	part({ Name = "Shelf", Size = Vector3.new(1.5, 0.3, 18), Position = Vector3.new(39.2, 7, 14), PaletteRole = "shadow", Parent = bar })
	bar.PrimaryPart = counter
	prompt(counter, "Interact", "Rent upgrades", "Bar", Enum.KeyCode.E, 0)

	-- Last Call (by the entrance): the deliberate prestige trigger
	local lastCall = station(stations, "LastCall", "Last Call", "Close the club", 1.5)
	local stand = part({ Name = "Stand", Size = Vector3.new(2, 3, 2), Position = Vector3.new(-30, 1.5, 26), PaletteRole = "shadow", Material = Enum.Material.Metal, Parent = lastCall })
	local button = part({ Name = "Button", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 1.6, 1.6), CFrame = CFrame.new(-30, 3.3, 26) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Neon, Color = Color3.fromHex("D50054"), Parent = lastCall })
	lastCall.PrimaryPart = stand
	local lc = prompt(button, "Interact", "Close the club", "Last Call", Enum.KeyCode.E, 1.5)
	lc.MaxActivationDistance = 8
	local sign = part({ Name = "Sign", Size = Vector3.new(8, 2.4, 0.3), Position = Vector3.new(-30, 9, ROOM_D / 2 - 0.2), Material = Enum.Material.Neon, Color = Color3.fromHex("570000"), Parent = lastCall })
	label(sign, Enum.NormalId.Front, "LAST CALL", Color3.fromHex("FF901F"))
end

local function buildProps(club: Model)
	local props = folder("Props", club)

	local barSign = model("BarSign", props)
	local s = part({ Name = "Sign", Size = Vector3.new(0.3, 3, 12), Position = Vector3.new(39.6, 13, 14), Material = Enum.Material.Neon, PaletteRole = "shadow", Parent = barSign })
	label(s, Enum.NormalId.Left, "DISCO BAR", Color3.fromHex("FFD8BA"))

	local garlands = model("Garlands", props)
	for i = 0, 15 do
		local x = -36 + i * 4.8
		part({ Name = "Flag", Size = Vector3.new(1.2, 1.4, 0.1), CFrame = CFrame.new(x, 19 - math.abs(math.sin(i * 0.8)) * 0.8, -29.5) * CFrame.Angles(0, 0, math.pi / 4), Material = Enum.Material.Neon, PaletteRole = if i % 2 == 0 then "warmAccent" else "coolAccent", Parent = garlands })
		part({ Name = "Flag", Size = Vector3.new(1.2, 1.4, 0.1), CFrame = CFrame.new(x, 19 - math.abs(math.sin(i * 0.8)) * 0.8, 29.5) * CFrame.Angles(0, 0, math.pi / 4), Material = Enum.Material.Neon, PaletteRole = if i % 2 == 0 then "brightAccent" else "highlight", Parent = garlands })
	end

	local bottles = model("Bottles", props)
	for i = 0, 11 do
		part({ Name = "Bottle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 0.5, 0.5), CFrame = CFrame.new(39.2, 7.85, 6.5 + i * 1.35) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Glass, Transparency = 0.2, PaletteRole = ({ "coolAccent", "warmAccent", "brightAccent" })[(i % 3) + 1], Parent = bottles })
	end

	local posters = model("Posters", props)
	for i, text in { "DISCO", "FUNK", "2000" } do
		local p = part({ Name = "Poster", Size = Vector3.new(0.2, 6, 4.5), Position = Vector3.new(-39.8, 9, -14 + i * 8), PaletteRole = "warmAccent", Parent = posters })
		label(p, Enum.NormalId.Right, text, Color3.fromHex("1A082D"))
	end

	local fan = model("CeilingFan", props)
	local hub = part({ Name = "Hub", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 1.2, 1.2), CFrame = CFrame.new(20, ROOM_H - 1, 12) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromHex("595959"), Material = Enum.Material.Metal, Parent = fan })
	hub:SetAttribute("Spinner", true)
	for i = 0, 3 do
		local blade = part({ Name = "Blade", Size = Vector3.new(5, 0.15, 1), CFrame = CFrame.new(20, ROOM_H - 1.3, 12) * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(2.8, 0, 0), Color = Color3.fromHex("BCBCBC"), Parent = fan })
		blade:SetAttribute("Spinner", true)
	end

	local speakers = model("Speakers", props)
	for _, x in { -19, 19 } do
		part({ Name = "Cabinet", Size = Vector3.new(4, 8, 3), Position = Vector3.new(x, 6, -25), Color = Color3.fromHex("151311"), Parent = speakers })
		for _, y in { 4, 8 } do
			local cone = part({ Name = "Cone", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2.6, 2.6), CFrame = CFrame.new(x, y, -23.4) * CFrame.Angles(0, math.pi / 2, 0), Material = Enum.Material.Neon, PaletteRole = "coolAccent", Parent = speakers })
			cone:SetAttribute("Pump", true)
		end
	end
end

local function buildCrowd(club: Model)
	local crowd = folder("Crowd", club)
	local count = 18
	for i = 1, count do
		local angle = i / count * math.pi * 2
		local radius = 11 + (i % 3) * 4
		local pos = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius + 2)
		local dancer = model("Dancer", crowd)
		local body = part({ Name = "Body", Size = Vector3.new(1.8, 2.8, 1), CFrame = CFrame.lookAt(pos + Vector3.new(0, 1.6, 0), Vector3.new(0, 1.6, 0)), PaletteRole = ({ "coolAccent", "warmAccent", "brightAccent", "mid", "highlight" })[(i % 5) + 1], CanCollide = false, Parent = dancer })
		part({ Name = "Head", Size = Vector3.new(1.3, 1.3, 1.3), CFrame = body.CFrame * CFrame.new(0, 2.1, 0), Color = Color3.fromHex("FFD8BA"), CanCollide = false, Parent = dancer })
		dancer.PrimaryPart = body
		dancer:SetAttribute("DancerIndex", i)
	end
end

local function setupLighting()
	Lighting.Ambient = Color3.fromRGB(26, 20, 32)
	Lighting.OutdoorAmbient = Color3.fromRGB(14, 10, 18)
	Lighting.Brightness = 0
	Lighting.ClockTime = 0
	Lighting.EnvironmentDiffuseScale = 0.2
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.2
	atmosphere.Offset = 0
	atmosphere.Haze = 0
	atmosphere.Glare = 0
	atmosphere.Color = Color3.fromHex("201626")
	atmosphere.Decay = Color3.fromHex("201626")
	atmosphere.Parent = Lighting

	local bloom = Lighting:FindFirstChild("DiscoBloom") or Instance.new("BloomEffect")
	bloom.Name = "DiscoBloom"
	;(bloom :: BloomEffect).Intensity = 1.2
	;(bloom :: BloomEffect).Size = 30
	;(bloom :: BloomEffect).Threshold = 0.85
	bloom.Parent = Lighting

	local cc = Lighting:FindFirstChild("DiscoColor") or Instance.new("ColorCorrectionEffect")
	cc.Name = "DiscoColor"
	;(cc :: ColorCorrectionEffect).Saturation = 0.15
	;(cc :: ColorCorrectionEffect).Contrast = 0.1
	cc.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky:Destroy()
	end
end

function ClubBuilder.build(): Model
	setupLighting()
	local existing = Workspace:FindFirstChild("Club")
	if existing then
		return existing :: Model
	end
	local club = Instance.new("Model")
	club.Name = "Club"
	club.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	buildRoom(club)
	buildDanceFloor(club)
	buildDiscoBall(club)
	buildStations(club)
	buildProps(club)
	buildCrowd(club)
	club.Parent = Workspace
	return club
end

return ClubBuilder
