-- Compact numbers like the Unity build's CompactNumber: 1.2K, 34M, 5.6B …

local Format = {}

local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

function Format.compact(n: number): string
	if n ~= n then
		return "0"
	end
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		return sign .. tostring(math.floor(n))
	end
	local tier = math.min(math.floor(math.log10(n) / 3), #suffixes - 1)
	local scaled = n / 10 ^ (tier * 3)
	local text
	if scaled >= 100 then
		text = string.format("%d", math.floor(scaled))
	elseif scaled >= 10 then
		text = string.format("%.1f", math.floor(scaled * 10) / 10)
	else
		text = string.format("%.2f", math.floor(scaled * 100) / 100)
	end
	-- trim trailing zeros: 1.50K → 1.5K, 2.00M → 2M
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return sign .. text .. suffixes[tier + 1]
end

function Format.money(n: number): string
	return "$" .. Format.compact(n)
end

function Format.percent(fraction: number): string
	local value = fraction * 100
	if value == math.floor(value) then
		return string.format("%d%%", value)
	end
	return string.format("%.1f%%", value)
end

return Format
