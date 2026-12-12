MODULES["client/Audio"] = function() return { play = function() end } end
MODULES["client/CharacterModels"] = function() return { showInViewport = function(vp, id) vp:SetAttribute("Card", id) end } end
MODULES["client/Petals"] = function() return { start = function() return function() end end } end
MODULES["client/ProfileClient"] = function()
	local P = {}
	P.Data = nil
	function P.get() return P.Data end
	function P.now() return NOW end
	function P.dailyReady() return SCEN.daily end
	function P.giftStatus() return SCEN.gifts, 2, 538 end
	function P.formatLeft(seconds)
		local s = math.max(0, math.ceil(seconds))
		if s >= 3600 then return string.format("%du %02dm", s // 3600, (s % 3600) // 60)
		elseif s >= 60 then return string.format("%dm %02ds", s // 60, s % 60) end
		return `{s}s`
	end
	function P.formatDuration(seconds)
		if seconds >= 3600 then local h = seconds / 3600 return if h % 1 == 0 then `{h}u` else string.format("%.1fu", h)
		elseif seconds >= 60 then return `{math.floor(seconds / 60)}m` end
		return `{math.floor(seconds)}s`
	end
	return P
end
