-- Latest state snapshot from the server + change signal.

local Store = {}

Store.state = nil :: any
Store.receivedAt = 0
local changed = Instance.new("BindableEvent")
Store.changed = changed.Event

function Store.set(state: any)
	Store.state = state
	Store.receivedAt = os.clock()
	changed:Fire(state)
end

return Store
