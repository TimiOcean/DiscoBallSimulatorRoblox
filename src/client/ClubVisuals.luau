--[[
	Everything that moves, glows or changes colour in the club. Runs per player, so every
	player sees their own night: own palette level, own props, own fog/laser/strobe.
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Palette = require(Shared.Palette)
local Rules = require(Shared.Rules)
local Format = require(Shared.Format)

local Store = require(script.Parent.Store)

local ClubVisuals = {}

local club: Model
local ball: Model
local ballBase: CFrame
local ballAngle = 0
local ballScale = 1
local visualSpin = 0
local facets: { BasePart } = {}
local beams: { { light: SpotLight, beam: Beam } } = {}
local tiles: { BasePart } = {}
local paletteParts: { BasePart } = {}
local dancers: { { model: Model, base: CFrame, index: number } } = {}
local spinners: { { part: BasePart, offset: CFrame } } = {}
local spinnerCenter: Vector3? = nil
local pumps: { { part: BasePart, size: Vector3 } } = {}
local laserBeams: { Beam } = {}
local laserTargets: { Attachment } = {}
local strobeFlash: PointLight?
local strobeLamp: BasePart?
local smoke: ParticleEmitter?
local battery: BasePart?
local music: Sound?
local musicFilter: EqualizerSoundEffect?

local currentLevel = -1
local lastDirt = -1
local fogAmount = 0
local hiddenProps: { [string]: boolean } = {}

local DIRT_COLOR = Color3.fromHex("45330E")
local DANCE_COLOR_ROLES = { "coolAccent", "warmAccent", "brightAccent", "highlight", "mid" }

-- Which rental lights up which prop (prop = model name inside Club.Props)
local propRental: { [string]: string } = {}
for _, def in Config.Rentals do
	if def.prop then
		propRental[def.prop] = def.id
	end
end

-- ─────────────────────────────────────────────────────────────── helpers

local function active(key: string): boolean
	local s = Store.state
	return s ~= nil and s.effects[key] ~= nil and s.effects[key].status == "active"
end

local function beatInfo(): (number, number)
	local bpm = Config.Music.bpm
	local t = if music and music.IsPlaying then music.TimePosition else os.clock()
	local beats = t * bpm / 60
	return math.floor(beats), beats % 1
end

local function setPropVisible(propModel: Instance, visible: boolean)
	for _, d in propModel:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("BaseTransparency") == nil then
				d:SetAttribute("BaseTransparency", d.Transparency)
			end
			d.Transparency = if visible then d:GetAttribute("BaseTransparency") :: number else 1
			d.CanCollide = false
		elseif d:IsA("SurfaceGui") then
			d.Enabled = visible
		end
	end
end

-- ─────────────────────────────────────────────────────────────── palette

local function applyPalette(level: number, instant: boolean)
	local swatch = Palette.forLevel(level) :: any
	local info = TweenInfo.new(if instant then 0 else 1.2, Enum.EasingStyle.Sine)
	for _, p in paletteParts do
		local role = p:GetAttribute("PaletteRole")
		local color = swatch[role]
		if color then
			if instant then
				p.Color = color
			else
				TweenService:Create(p, info, { Color = color }):Play()
			end
		end
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		TweenService:Create(atmosphere, info, { Color = swatch.shadow, Decay = swatch.void }):Play()
	end
	for i, b in beams do
		local c = swatch[DANCE_COLOR_ROLES[(i % #DANCE_COLOR_ROLES) + 1]]
		b.light.Color = c
		b.beam.Color = ColorSequence.new(c)
	end
	local laserColor = ColorSequence.new(swatch.brightAccent, swatch.coolAccent)
	for _, lb in laserBeams do
		lb.Color = laserColor
	end
	if smoke then
		smoke.Color = ColorSequence.new(swatch.highlight)
	end
	Lighting.Ambient = swatch.shadow:Lerp(Color3.new(0, 0, 0), 0.3)
end

local function collectPaletteParts()
	for _, d in club:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("PaletteRole") then
			table.insert(paletteParts, d)
		end
	end
end

-- ─────────────────────────────────────────────────────────────── setup

local function setup()
	ball = club:WaitForChild("DiscoBall") :: Model
	ballBase = ball:GetPivot()
	local core = ball.PrimaryPart or ball:WaitForChild("Core") :: BasePart
	for _, d in ball:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Facet" then
			table.insert(facets, d)
		end
	end
	local i = 1
	while true do
		local a = core:FindFirstChild("Beam" .. i)
		if not a then
			break
		end
		local light = a:FindFirstChildOfClass("SpotLight")
		local beam = a:FindFirstChildOfClass("Beam")
		if light and beam then
			table.insert(beams, { light = light, beam = beam })
		end
		i += 1
	end

	local floor = club:FindFirstChild("DanceFloor")
	if floor then
		for _, t in floor:GetChildren() do
			if t:IsA("BasePart") and t:GetAttribute("DanceTile") then
				table.insert(tiles, t)
			end
		end
	end

	local crowd = club:FindFirstChild("Crowd")
	if crowd then
		for _, m in crowd:GetChildren() do
			if m:IsA("Model") then
				table.insert(dancers, { model = m, base = m:GetPivot(), index = m:GetAttribute("DancerIndex") or #dancers + 1 })
			end
		end
	end

	local props = club:FindFirstChild("Props")
	if props then
		for _, prop in props:GetChildren() do
			setPropVisible(prop, false)
			hiddenProps[prop.Name] = true
		end
		local fan = props:FindFirstChild("CeilingFan")
		if fan then
			for _, p in fan:GetDescendants() do
				if p:IsA("BasePart") and p:GetAttribute("Spinner") then
					if p.Name == "Hub" then
						spinnerCenter = p.Position
					end
				end
			end
			for _, p in fan:GetDescendants() do
				if p:IsA("BasePart") and p:GetAttribute("Spinner") and spinnerCenter then
					table.insert(spinners, { part = p, offset = CFrame.new(spinnerCenter):Inverse() * p.CFrame })
				end
			end
		end
		for _, p in props:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("Pump") then
				table.insert(pumps, { part = p, size = p.Size })
			end
		end
	end

	local stations = club:WaitForChild("Stations")
	local laserStation = stations:FindFirstChild("Laser")
	if laserStation then
		for _, d in laserStation:GetDescendants() do
			if d:IsA("Beam") then
				table.insert(laserBeams, d)
			end
		end
	end
	local targets = club:FindFirstChild("LaserTargets")
	if targets then
		for _, a in targets:GetChildren() do
			if a:IsA("Attachment") then
				table.insert(laserTargets, a)
			end
		end
	end
	local fog = stations:FindFirstChild("Fog")
	if fog then
		smoke = fog:FindFirstChildWhichIsA("ParticleEmitter", true)
	end
	local motor = stations:FindFirstChild("Motor")
	if motor then
		battery = motor:FindFirstChild("Battery") :: BasePart?
	end
	strobeLamp = club:FindFirstChild("StrobeLamp") :: BasePart?
	if strobeLamp then
		strobeFlash = strobeLamp:FindFirstChildOfClass("PointLight")
	end

	collectPaletteParts()

	if Config.Music.soundId ~= "" then
		local sound = Instance.new("Sound")
		sound.Name = "DiscoLoop"
		sound.SoundId = Config.Music.soundId
		sound.Looped = true
		sound.Volume = Config.Music.volume
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = 0
		eq.MidGain = 0
		eq.HighGain = 0
		eq.Parent = sound
		sound.Parent = SoundService
		sound:Play()
		music = sound
		musicFilter = eq
	end
end

-- ─────────────────────────────────────────────────────────────── per snapshot

local function onState(s: any)
	visualSpin = math.max(visualSpin, s.spin)

	if s.drops ~= currentLevel then
		applyPalette(s.drops, currentLevel == -1)
		currentLevel = s.drops
	end

	-- dirt tint on the facets
	if math.abs(s.dirt - lastDirt) > 0.02 then
		lastDirt = s.dirt
		for _, f in facets do
			local base = f:GetAttribute("BaseColor") :: Color3? or f.Color
			f.Color = base:Lerp(DIRT_COLOR, s.dirt * 0.85)
			f.Reflectance = 0.35 * (1 - s.dirt)
		end
	end

	-- ball size from rentals
	local scale = Rules.ballScale(s.rentals)
	if scale ~= ballScale then
		ballScale = scale
		ball:ScaleTo(scale)
	end

	-- props appear when rented
	local props = club:FindFirstChild("Props")
	if props then
		for _, prop in props:GetChildren() do
			local rental = propRental[prop.Name]
			local visible = rental ~= nil and s.rentals[rental] == true
			if hiddenProps[prop.Name] == visible then
				setPropVisible(prop, visible)
				hiddenProps[prop.Name] = not visible
			end
		end
	end

	-- dancers: the crowd grows with every drop and rental
	local rentalCount = 0
	for _ in s.rentals do
		rentalCount += 1
	end
	local crowdSize = math.min(#dancers, 3 + s.drops * 3 + rentalCount)
	for _, d in dancers do
		local show = d.index <= crowdSize
		for _, p in d.model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = if show then 0 else 1
			end
		end
	end

	-- light beams: more facets → more beams
	local beamCount = Rules.beamCount(s.rentals)
	for i, b in beams do
		b.light.Enabled = i <= beamCount
	end

	-- music muffled between nights (like the Unity soundtrack low-pass)
	if musicFilter then
		local target = if s.inShop then -40 else 0
		musicFilter.HighGain = target
		musicFilter.MidGain = if s.inShop then -15 else 0
	end
end

-- ─────────────────────────────────────────────────────────────── prompts

local function updatePrompts()
	local s = Store.state
	if not s then
		return
	end
	local stations = club:FindFirstChild("Stations")
	if not stations then
		return
	end
	for _, key in Config.EffectOrder do
		local st = stations:FindFirstChild(key)
		local prompt = st and st:FindFirstChild("Interact", true) :: ProximityPrompt?
		local effect = s.effects[key]
		if prompt and effect then
			local def = Config.Effects[key]
			if effect.status == "locked" then
				local rental = Rules.rentalById[def.rental]
				prompt.ActionText = ("Rent at bar (%s)"):format(Format.compact(rental.cost))
				prompt.HoldDuration = 0
			elseif effect.status == "charged" then
				prompt.ActionText = if key == "Motor" then "Start motor" else "Activate"
				prompt.HoldDuration = 0
			elseif effect.status == "active" then
				local remaining = math.max(0, effect.endsAt - Workspace:GetServerTimeNow())
				prompt.ActionText = ("Running %ds"):format(math.ceil(remaining))
				prompt.HoldDuration = 0
			else
				prompt.ActionText = if key == "Motor" then "Charge battery" else "Refill"
				prompt.HoldDuration = Rules.effectRefillSeconds(s.perma, key)
			end
		end
	end
	local lastCall = stations:FindFirstChild("LastCall")
	local lcPrompt = lastCall and lastCall:FindFirstChild("Interact", true) :: ProximityPrompt?
	if lcPrompt then
		lcPrompt.ActionText = if s.drops > 0 then ("Close club, cash out %s"):format(Format.money(s.payout)) else "Reach a drop first"
	end
	local ballPrompts = club:FindFirstChild("BallPrompts")
	local scrub = ballPrompts and ballPrompts:FindFirstChild("Scrub") :: ProximityPrompt?
	if scrub then
		scrub.Enabled = s.rentals.sponge == true and s.dirt > 0.01
	end
end

-- ─────────────────────────────────────────────────────────────── per frame

local glintTimer = 0
local lastBeat = -1

local function step(dt: number)
	local s = Store.state
	local t = os.clock()
	local beat, phase = beatInfo()
	local motorOn = active("Motor")

	-- Disco ball rotation (local simulation between server snapshots)
	visualSpin *= math.exp(-Config.Ball.spinDecay * dt)
	if motorOn then
		visualSpin = math.max(visualSpin, Config.Effects.Motor.motorSpin)
	end
	ballAngle = (ballAngle + visualSpin * dt * 0.6) % (math.pi * 2)
	ball:PivotTo(ballBase * CFrame.Angles(0, ballAngle, 0))

	-- Facet glints while spinning
	glintTimer -= dt
	if glintTimer <= 0 and visualSpin > 0.3 and #facets > 0 then
		glintTimer = 0.12 / math.clamp(visualSpin / 3, 0.3, 3)
		local f = facets[math.random(1, #facets)]
		local before = f.Color
		local beforeMat = f.Material
		f.Color = Color3.new(1, 1, 1)
		f.Material = Enum.Material.Neon
		task.delay(0.12, function()
			if f.Material == Enum.Material.Neon then
				f.Color = before
				f.Material = beforeMat
			end
		end)
	end

	-- Light beams: brighter with spin, visible shafts only in fog
	local energy = math.clamp(visualSpin / 5, 0, 1)
	local fogTarget = if active("Fog") then 1 else 0
	fogAmount += (fogTarget - fogAmount) * math.min(1, dt * 1.5)
	for _, b in beams do
		b.light.Brightness = 1.5 + 6 * energy
		b.beam.Enabled = b.light.Enabled and fogAmount > 0.05
		b.beam.Transparency = NumberSequence.new(1 - 0.5 * fogAmount, 1)
	end

	-- Fog
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = 0.2 + 0.35 * fogAmount
		atmosphere.Haze = 2.5 * fogAmount
	end
	if smoke then
		smoke.Rate = if fogTarget > 0 then 30 else 0
	end

	-- Laser sweep
	local laserOn = active("Laser")
	for _, lb in laserBeams do
		lb.Enabled = laserOn
	end
	if laserOn then
		for i, a in laserTargets do
			a.Position = Vector3.new(math.sin(t * 1.1 + i * 1.7) * 32, math.sin(t * 0.8 + i * 2.3) * 7, 0)
		end
	end

	-- Strobe (kept slow and soft on purpose)
	if strobeFlash and strobeLamp then
		if active("Strobe") then
			local freq = Config.Effects.Strobe.flashesPerSecond
			local on = (t * freq) % 1 < 0.25
			strobeFlash.Brightness = if on then 6 else 0
			strobeLamp.Transparency = if on then 0 else 0.8
		else
			strobeFlash.Brightness = 0
			strobeLamp.Transparency = 0.8
		end
	end

	-- Motor battery glow
	if battery then
		local status = s and s.effects.Motor and s.effects.Motor.status or "locked"
		battery.Transparency = if status == "active" then 0.1 + 0.3 * phase elseif status == "charged" then 0 else 0.75
	end

	-- Dance floor: new pattern every beat, intensity follows spin
	if beat ~= lastBeat and s then
		lastBeat = beat
		local swatch = Palette.forLevel(s.drops) :: any
		local pattern = math.floor(beat / 8) % 4
		local intensity = 0.25 + 0.75 * math.max(energy, if motorOn then 0.6 else 0)
		for _, tile in tiles do
			local x = tile:GetAttribute("TileX") :: number? or 0
			local z = tile:GetAttribute("TileZ") :: number? or 0
			local lit
			if pattern == 0 then
				lit = (x + z + beat) % 2 == 0
			elseif pattern == 1 then
				lit = (x + beat) % 4 == 0 or (z + beat) % 4 == 0
			elseif pattern == 2 then
				local ring = math.max(math.abs(x - 3.5), math.abs(z - 3.5))
				lit = (math.floor(ring) + beat) % 3 == 0
			else
				lit = math.random() < 0.4
			end
			local role = DANCE_COLOR_ROLES[((x + z + math.floor(beat / 2)) % #DANCE_COLOR_ROLES) + 1]
			local color = swatch[role] :: Color3
			tile.Color = if lit then color:Lerp(swatch.void, 1 - intensity) else swatch.void:Lerp(color, 0.12)
		end
	end

	-- Crowd bobbing on the beat
	for _, d in dancers do
		local offset = (d.index % 3) * 0.33
		local b = math.abs(math.sin((phase + offset) * math.pi))
		d.model:PivotTo(d.base * CFrame.new(0, b * 0.6 * (0.4 + energy), 0) * CFrame.Angles(0, 0, math.sin((beat + d.index) * 0.9) * 0.12))
	end

	-- Speaker cones pump
	for _, p in pumps do
		local k = 1 + 0.12 * (1 - phase)
		p.part.Size = Vector3.new(p.size.X, p.size.Y * k, p.size.Z * k)
	end

	-- Ceiling fan
	if spinnerCenter and not hiddenProps.CeilingFan then
		local rot = CFrame.new(spinnerCenter) * CFrame.Angles(0, t * 4, 0)
		for _, sp in spinners do
			sp.part.CFrame = rot * sp.offset
		end
	end

	updatePrompts()
end

function ClubVisuals.init(clubModel: Model)
	club = clubModel
	setup()
	Store.changed:Connect(onState)
	RunService.RenderStepped:Connect(step)
end

return ClubVisuals
