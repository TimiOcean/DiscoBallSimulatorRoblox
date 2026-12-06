--[[
	Authoritative game logic. Every player runs their own night in the shared club:
	own Hype, own rentals, own dirt, own effects. Visuals are rendered per player on the client.

	Night loop:  spin ball → Hype → rent at the bar → reach drops → Last Call
	Last Call:   drops pay out $ → night resets → permanent upgrade screen → "Open the club"
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Rules = require(Shared.Rules)
local Format = require(Shared.Format)
local DataService = require(script.Parent.DataService)

local GameService = {}

type EffectState = { status: string, endsAt: number, nextTick: number }

type PlayerState = {
	profile: DataService.Profile,
	hype: number,
	nightHype: number,
	dirt: number,
	spin: number,
	drops: number,
	rentals: { [string]: boolean },
	effects: { [string]: EffectState },
	inShop: boolean,
	lastClick: number,
	dirty: boolean,
}

local states: { [Player]: PlayerState } = {}
local remotes: { [string]: RemoteEvent } = {}

local REMOTE_NAMES = { "State", "Popup", "Notify", "Drop", "OpenUpgrades", "BuyRental", "BuyAllRentals", "BuyPerma", "StartNight" }

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function notify(player: Player, text: string, kind: string?)
	remotes.Notify:FireClient(player, text, kind or "info")
end

-- ─────────────────────────────────────────────────────────────── night setup

local function freshNight(state: PlayerState)
	local perma = state.profile.perma
	state.hype = 0
	state.nightHype = 0
	state.spin = 0
	state.drops = 0
	state.dirt = if Rules.permaLevel(perma, "freshStart") > 0 then 0 else Config.Dirt.startDirt
	state.rentals = {}
	if Rules.permaLevel(perma, "startSponge") > 0 then
		state.rentals.sponge = true
	end
	state.effects = {}
	for _, key in Config.EffectOrder do
		state.effects[key] = { status = "locked", endsAt = 0, nextTick = 0 }
	end
	state.dirty = true
end

local function effectActive(state: PlayerState, key: string): boolean
	return state.effects[key].status == "active"
end

local function totalMult(state: PlayerState): number
	local m = Rules.rentalMult(state.rentals)
	if effectActive(state, "Fog") then
		m *= Config.Effects.Fog.hypeMult * Rules.effectRentalMult(state.rentals, "Fog")
	end
	if effectActive(state, "Strobe") then
		m *= Config.Effects.Strobe.hypeMult * Rules.effectRentalMult(state.rentals, "Strobe")
	end
	return m
end

-- ─────────────────────────────────────────────────────────────── hype

local function grantHype(player: Player, state: PlayerState, amount: number, tier: string, source: string)
	if amount <= 0 then
		return
	end
	state.hype += amount
	state.nightHype += amount
	state.dirty = true
	remotes.Popup:FireClient(player, amount, tier, source)

	local drops = Rules.dropsFor(state.nightHype)
	if drops > state.drops then
		for n = state.drops + 1, drops do
			remotes.Drop:FireClient(player, n, Rules.dropPayout(n, state.profile.perma))
		end
		state.drops = drops
	end
end

local function rollCrit(state: PlayerState): (number, string)
	local perma = state.profile.perma
	if math.random() < Rules.critChance(perma, effectActive(state, "Laser")) then
		if math.random() < Rules.superCritChance(perma) then
			return Rules.critMultiplier(perma) * Config.Ball.superCritMultiplier, "supercrit"
		end
		return Rules.critMultiplier(perma), "crit"
	end
	return 1, "normal"
end

function GameService.spin(player: Player)
	local state = states[player]
	if not state or state.inShop then
		return
	end
	local t = os.clock()
	if t - state.lastClick < Config.Ball.clickCooldown then
		return
	end
	state.lastClick = t

	local ball = Config.Ball
	state.spin = math.min(ball.maxSpin, state.spin + ball.spinImpulse)
	local perma = state.profile.perma
	local amount = ball.baseHypePerSpin
		* state.spin ^ ball.hypeExponent
		* totalMult(state)
		* Rules.dirtHypeFactor(state.dirt)
		* (1 + Rules.permaValue(perma, "spinPower"))
		* (1 + (math.random() * 2 - 1) * ball.modifierRange)
	local critMult, tier = rollCrit(state)
	grantHype(player, state, amount * critMult, tier, "spin")
end

function GameService.scrub(player: Player)
	local state = states[player]
	if not state or state.inShop then
		return
	end
	if not state.rentals.sponge then
		notify(player, "Rent the Cleaning Sponge at the bar first!", "bad")
		return
	end
	state.dirt = math.max(0, state.dirt - Config.Dirt.scrubStrength)
	state.dirty = true
	remotes.Popup:FireClient(player, math.floor((1 - state.dirt) * 100), "clean", "scrub")
end

-- ─────────────────────────────────────────────────────────────── effects

function GameService.useEffect(player: Player, key: string)
	local state = states[player]
	if not state or state.inShop then
		return
	end
	local def = Config.Effects[key]
	local effect = state.effects[key]
	if not def or not effect then
		return
	end
	if not state.rentals[def.rental] then
		local rental = Rules.rentalById[def.rental]
		notify(player, ("Rent the %s at the bar first (%s Hype)"):format(rental.name, Format.compact(rental.cost)), "bad")
		return
	end
	if effect.status == "charged" then
		effect.status = "active"
		effect.endsAt = now() + Rules.effectDuration(state.profile.perma, key)
		effect.nextTick = now() + 1
	elseif effect.status == "empty" then
		effect.status = "charged"
		notify(player, def.displayName .. " is ready again!", "good")
	end
	state.dirty = true
end

-- ─────────────────────────────────────────────────────────────── shops

local function buyRental(player: Player, state: PlayerState, id: string, silent: boolean?): boolean
	local def = Rules.rentalById[id]
	if not def or state.rentals[id] or not Rules.rentalUnlocked(state.rentals, id) then
		return false
	end
	if state.hype < def.cost then
		if not silent then
			notify(player, "Not enough Hype!", "bad")
		end
		return false
	end
	state.hype -= def.cost
	state.rentals[id] = true
	for _, key in Config.EffectOrder do
		if Config.Effects[key].rental == id and state.effects[key].status == "locked" then
			state.effects[key].status = "charged"
		end
	end
	state.dirty = true
	return true
end

local function onBuyRental(player: Player, id: any)
	local state = states[player]
	if not state or state.inShop or type(id) ~= "string" then
		return
	end
	if buyRental(player, state, id) then
		notify(player, "Rented: " .. Rules.rentalById[id].name, "good")
	end
end

local function onBuyAllRentals(player: Player)
	local state = states[player]
	if not state or state.inShop or Rules.permaLevel(state.profile.perma, "shoppingCart") == 0 then
		return
	end
	local count = 0
	-- Config.Rentals is sorted by cost, so cheapest first
	for _, def in Config.Rentals do
		if buyRental(player, state, def.id, true) then
			count += 1
		end
	end
	notify(player, if count > 0 then ("Rented %d items"):format(count) else "Nothing affordable yet", if count > 0 then "good" else "bad")
end

local function onBuyPerma(player: Player, id: any)
	local state = states[player]
	if not state or not state.inShop or type(id) ~= "string" then
		return
	end
	local profile = state.profile
	local cost = Rules.permaNextCost(profile.perma, id)
	if not cost or not Rules.permaUnlocked(profile.perma, id) then
		return
	end
	if profile.dollars < cost then
		notify(player, "Not enough $!", "bad")
		return
	end
	profile.dollars -= cost
	profile.perma[id] = Rules.permaLevel(profile.perma, id) + 1
	state.dirty = true
end

-- ─────────────────────────────────────────────────────────────── prestige

function GameService.lastCall(player: Player)
	local state = states[player]
	if not state or state.inShop then
		return
	end
	if state.drops == 0 then
		notify(player, ("Reach your first drop (%s Hype) before Last Call!"):format(Format.compact(Rules.dropThreshold(1))), "bad")
		return
	end
	local payout = Rules.nightPayout(state.drops, state.profile.perma)
	local summary = { payout = payout, drops = state.drops, nightHype = state.nightHype }
	local profile = state.profile
	profile.dollars += payout
	profile.nights += 1
	profile.bestDrops = math.max(profile.bestDrops, state.drops)
	freshNight(state)
	state.inShop = true
	remotes.OpenUpgrades:FireClient(player, summary)
	task.spawn(DataService.save, player, profile)
end

local function onStartNight(player: Player)
	local state = states[player]
	if not state or not state.inShop then
		return
	end
	freshNight(state)
	state.inShop = false
	task.spawn(DataService.save, player, state.profile)
end

-- ─────────────────────────────────────────────────────────────── snapshot

local function snapshot(state: PlayerState)
	local effects = {}
	for key, e in state.effects do
		effects[key] = { status = e.status, endsAt = e.endsAt }
	end
	local perma = state.profile.perma
	return {
		hype = state.hype,
		nightHype = state.nightHype,
		dollars = state.profile.dollars,
		dirt = state.dirt,
		spin = state.spin,
		drops = state.drops,
		payout = Rules.nightPayout(state.drops, perma),
		rentals = state.rentals,
		perma = perma,
		effects = effects,
		mult = totalMult(state),
		critChance = Rules.critChance(perma, effectActive(state, "Laser")),
		inShop = state.inShop,
		nights = state.profile.nights,
	}
end

-- ─────────────────────────────────────────────────────────────── tick

local function tick(dt: number)
	local t = now()
	for player, state in states do
		if state.inShop then
			continue
		end
		-- spin decays, motor keeps a floor
		state.spin *= math.exp(-Config.Ball.spinDecay * dt)
		if effectActive(state, "Motor") then
			state.spin = math.max(state.spin, Config.Effects.Motor.motorSpin)
		end
		-- dirt builds up
		state.dirt = math.min(1, state.dirt + dt / Config.Dirt.secondsToFullyDirty * Rules.dirtRate(state.rentals))

		for key, e in state.effects do
			if e.status ~= "active" then
				continue
			end
			if t >= e.endsAt then
				e.status = "empty"
				state.dirty = true
				continue
			end
			if t >= e.nextTick then
				e.nextTick += 1
				if key == "Motor" then
					local m = Config.Effects.Motor
					local amount = Config.Ball.baseHypePerSpin
						* m.motorSpin ^ Config.Ball.hypeExponent
						* totalMult(state)
						* Rules.dirtHypeFactor(state.dirt)
						* (1 + Rules.permaValue(state.profile.perma, "motorPower"))
						* Rules.effectRentalMult(state.rentals, "Motor")
					grantHype(player, state, amount, "normal", "motor")
				elseif key == "Laser" then
					local l = Config.Effects.Laser
					local amount = l.flatHypePerBeamPerSecond * l.beams * totalMult(state) * Rules.effectRentalMult(state.rentals, "Laser")
					grantHype(player, state, amount, "normal", "laser")
				end
			end
		end
	end
end

-- ─────────────────────────────────────────────────────────────── setup

local function onPlayerAdded(player: Player)
	local profile = DataService.load(player)
	if not player.Parent then
		return
	end
	local state = {
		profile = profile,
		inShop = false,
		lastClick = 0,
	} :: any
	freshNight(state)
	states[player] = state
	if profile.nights == 0 then
		task.delay(3, function()
			if player.Parent then
				notify(player, "Click the disco ball to spin it!", "info")
			end
		end)
	end
end

local function onPlayerRemoving(player: Player)
	local state = states[player]
	states[player] = nil
	if state then
		DataService.save(player, state.profile)
	end
end

local function hook(prompt: Instance?, fn: (Player) -> ())
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(fn)
	end
end

function GameService.start(club: Model)
	local folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in REMOTE_NAMES do
		local r = folder:FindFirstChild(name) or Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
		remotes[name] = r :: RemoteEvent
	end
	folder.Parent = ReplicatedStorage

	remotes.BuyRental.OnServerEvent:Connect(onBuyRental)
	remotes.BuyAllRentals.OnServerEvent:Connect(onBuyAllRentals)
	remotes.BuyPerma.OnServerEvent:Connect(onBuyPerma)
	remotes.StartNight.OnServerEvent:Connect(onStartNight)

	-- Wire the club
	local ball = club:WaitForChild("DiscoBall")
	local click = ball:FindFirstChildWhichIsA("ClickDetector", true)
	if click then
		click.MouseClick:Connect(GameService.spin)
	end
	local ballPrompts = club:WaitForChild("BallPrompts")
	hook(ballPrompts:FindFirstChild("Spin"), GameService.spin)
	hook(ballPrompts:FindFirstChild("Scrub"), GameService.scrub)

	local stations = club:WaitForChild("Stations")
	for _, key in Config.EffectOrder do
		local st = stations:FindFirstChild(key)
		if st then
			hook(st:FindFirstChild("Interact", true), function(player)
				GameService.useEffect(player, key)
			end)
		else
			warn("[GameService] missing station Club.Stations." .. key)
		end
	end
	local lastCall = stations:FindFirstChild("LastCall")
	if lastCall then
		hook(lastCall:FindFirstChild("Interact", true), GameService.lastCall)
	end
	-- (The Bar prompt only opens UI, handled on the client.)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end

	RunService.Heartbeat:Connect(tick)

	-- Send state to each client ~6x per second
	task.spawn(function()
		while true do
			task.wait(1 / 6)
			for player, state in states do
				remotes.State:FireClient(player, snapshot(state))
				state.dirty = false
			end
		end
	end)

	game:BindToClose(function()
		for player, state in states do
			task.spawn(DataService.save, player, state.profile)
		end
		task.wait(3)
	end)
end

return GameService
