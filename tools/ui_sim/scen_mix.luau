SCEN = { daily = false, gifts = 6, trophies = 36, free = 2, crowns = 3, chests = function(now)
	return { { Kind = "Golden", Arena = 1, UnlockAt = now - 5 }, { Kind = "Snack", Arena = 1, UnlockAt = now + 9660 }, { Kind = "", Arena = 0, UnlockAt = 0 }, { Kind = "", Arena = 0, UnlockAt = 0 } }
end }
