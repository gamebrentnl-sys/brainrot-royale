--!strict
-- De vorm van de arena, gedeeld door server en client.
-- Het speelveld werkt met "tegels": X loopt van 0 (links) tot 18 (rechts),
-- Y loopt van 0 (jouw kant, onder) tot 32 (kant van de tegenstander, boven).
-- Side 1 = blauw (onder), side 2 = rood (boven).

local ArenaLayout = {}

ArenaLayout.Width = 18
ArenaLayout.Length = 32
ArenaLayout.TileSize = 3 -- studs per tegel
ArenaLayout.GroundHeight = 0.6 -- bovenkant van het gras, in studs boven de oorsprong

ArenaLayout.RiverMinY = 15
ArenaLayout.RiverMaxY = 17
ArenaLayout.BridgeXs = { 3.5, 14.5 }
ArenaLayout.BridgeHalfWidth = 1.5 -- bruggen zijn 3 tegels breed, recht voor de zijtorens (kolommen 2-4 en 13-15)

-- Waar je mag neerzetten op je eigen helft (in Y, gezien vanaf je eigen kant).
ArenaLayout.DeployMaxY = 14.5
-- Na het vernietigen van een vijandelijke zijtoren mag je in die baan verder naar voren.
ArenaLayout.PocketMaxY = 21

export type TowerSpot = {
	Id: string,
	Side: number,
	IsKing: boolean,
	X: number,
	Y: number,
	Lane: "Left" | "Right" | "Center",
}

ArenaLayout.Towers = {
	{ Id = "B_King", Side = 1, IsKing = true, X = 9, Y = 3, Lane = "Center" },
	{ Id = "B_Left", Side = 1, IsKing = false, X = 3.5, Y = 6.5, Lane = "Left" },
	{ Id = "B_Right", Side = 1, IsKing = false, X = 14.5, Y = 6.5, Lane = "Right" },
	{ Id = "R_King", Side = 2, IsKing = true, X = 9, Y = 29, Lane = "Center" },
	{ Id = "R_Left", Side = 2, IsKing = false, X = 3.5, Y = 25.5, Lane = "Left" },
	{ Id = "R_Right", Side = 2, IsKing = false, X = 14.5, Y = 25.5, Lane = "Right" },
} :: { TowerSpot }

-- Tegel-positie naar een plek in de 3D-wereld.
-- De arena ligt langs de Z-as: Y = 0 ligt aan de +Z kant (dicht bij de camera van blauw).
function ArenaLayout.toWorld(origin: Vector3, x: number, y: number, height: number?): Vector3
	local t = ArenaLayout.TileSize
	return origin
		+ Vector3.new(
			(x - ArenaLayout.Width / 2) * t,
			ArenaLayout.GroundHeight + (height or 0),
			-(y - ArenaLayout.Length / 2) * t
		)
end

-- Plek in de 3D-wereld naar tegel-positie.
function ArenaLayout.fromWorld(origin: Vector3, position: Vector3): (number, number)
	local t = ArenaLayout.TileSize
	local rel = position - origin
	return rel.X / t + ArenaLayout.Width / 2, -rel.Z / t + ArenaLayout.Length / 2
end

-- Troepen staan altijd midden op een tegel (net als in andere spellen van dit genre),
-- zodat je precies kunt kiezen waar ze komen. Geeft het midden van de tegel onder (x, y).
function ArenaLayout.snapToTile(x: number, y: number): (number, number)
	local tx = math.clamp(math.floor(x), 0, ArenaLayout.Width - 1) + 0.5
	local ty = math.clamp(math.floor(y), 0, ArenaLayout.Length - 1) + 0.5
	return tx, ty
end

function ArenaLayout.isInBounds(x: number, y: number): boolean
	return x >= 0.5 and x <= ArenaLayout.Width - 0.5 and y >= 0.5 and y <= ArenaLayout.Length - 0.5
end

function ArenaLayout.isInRiver(y: number): boolean
	return y > ArenaLayout.RiverMinY and y < ArenaLayout.RiverMaxY
end

function ArenaLayout.nearestBridgeX(x: number): number
	local best = ArenaLayout.BridgeXs[1]
	for _, bx in ArenaLayout.BridgeXs do
		if math.abs(bx - x) < math.abs(best - x) then
			best = bx
		end
	end
	return best
end

-- Zet een Y om naar "gezien vanaf deze kant": voor rood draaien we het veld om.
function ArenaLayout.localY(side: number, y: number): number
	if side == 1 then
		return y
	end
	return ArenaLayout.Length - y
end

function ArenaLayout.towerRadius(isKing: boolean): number
	return if isKing then 2 else 1.5
end

-- Mag `side` hier een troep neerzetten? `destroyed` bevat de Id's van vernietigde torens.
function ArenaLayout.canDeploy(side: number, x: number, y: number, destroyed: { [string]: boolean }): boolean
	if not ArenaLayout.isInBounds(x, y) then
		return false
	end

	-- Niet bovenop een toren die nog staat.
	for _, tower in ArenaLayout.Towers do
		if not destroyed[tower.Id] then
			local r = ArenaLayout.towerRadius(tower.IsKing)
			if math.abs(x - tower.X) < r and math.abs(y - tower.Y) < r then
				return false
			end
		end
	end

	local ly = ArenaLayout.localY(side, y)
	if ly <= ArenaLayout.DeployMaxY then
		return true
	end

	-- Extra ruimte als de vijandelijke zijtoren in die baan weg is.
	if ly <= ArenaLayout.PocketMaxY and not ArenaLayout.isInRiver(y) then
		local enemyPrefix = if side == 1 then "R_" else "B_"
		local lane = if x < ArenaLayout.Width / 2 then "Left" else "Right"
		if destroyed[enemyPrefix .. lane] then
			return true
		end
	end
	return false
end

-- Rechthoeken (in tegels) waar `side` mag neerzetten, voor de groene markering op het scherm.
export type Rect = { MinX: number, MaxX: number, MinY: number, MaxY: number }

function ArenaLayout.deployRects(side: number, destroyed: { [string]: boolean }): { Rect }
	local rects: { Rect } = {}
	local function add(minX: number, maxX: number, minLy: number, maxLy: number)
		local y1 = ArenaLayout.localY(side, minLy)
		local y2 = ArenaLayout.localY(side, maxLy)
		table.insert(rects, { MinX = minX, MaxX = maxX, MinY = math.min(y1, y2), MaxY = math.max(y1, y2) })
	end
	add(0.5, ArenaLayout.Width - 0.5, 0.5, ArenaLayout.DeployMaxY)
	local enemyPrefix = if side == 1 then "R_" else "B_"
	if destroyed[enemyPrefix .. "Left"] then
		add(0.5, ArenaLayout.Width / 2, ArenaLayout.RiverMaxY, ArenaLayout.PocketMaxY)
	end
	if destroyed[enemyPrefix .. "Right"] then
		add(ArenaLayout.Width / 2, ArenaLayout.Width - 0.5, ArenaLayout.RiverMaxY, ArenaLayout.PocketMaxY)
	end
	return rects
end

return ArenaLayout
