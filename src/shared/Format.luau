--!nocheck
-- Formatação de números (1.2K, 3.4M...) e tempo.
local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "Oc", "No", "Dc" }

local function trim(s: string): string
	if string.find(s, "%.") then
		s = (string.gsub(s, "0+$", ""))
		s = (string.gsub(s, "%.$", ""))
	end
	return s
end

function Format.Short(n: number): string
	n = tonumber(n) or 0
	local negative = n < 0
	n = math.abs(n)
	local prefix = negative and "-" or ""
	if n < 1000 then
		if n == math.floor(n) then
			return prefix .. tostring(math.floor(n))
		end
		return prefix .. trim(string.format("%.1f", n))
	end
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	-- a folga compensa o erro de ponto flutuante (2300 -> 2.3 * 100 = 229.99999 -> "2.29K")
	local s
	if n >= 100 then
		s = tostring(math.floor(n))
	elseif n >= 10 then
		s = trim(string.format("%.1f", math.floor(n * 10 + 1e-6) / 10))
	else
		s = trim(string.format("%.2f", math.floor(n * 100 + 1e-6) / 100))
	end
	return prefix .. s .. SUFFIXES[i]
end

function Format.Time(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local m = math.floor(seconds / 60)
	local s = seconds % 60
	return string.format("%d:%02d", m, s)
end

function Format.Percent(p: number): string
	if p >= 10 then
		return string.format("%d%%", math.floor(p + 0.5))
	elseif p >= 1 then
		return trim(string.format("%.1f", p)) .. "%"
	end
	return trim(string.format("%.2f", p)) .. "%"
end

return Format
