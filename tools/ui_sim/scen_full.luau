SCEN = { daily = true, gifts = 3, trophies = 250, free = 1, crowns = 10, chests = function(now)
	return { { Kind = "Magic", Arena = 1, UnlockAt = 0 }, { Kind = "Giant", Arena = 1, UnlockAt = now + 400 }, { Kind = "Golden", Arena = 1, UnlockAt = 0 }, { Kind = "Snack", Arena = 1, UnlockAt = 0 } }
end }
