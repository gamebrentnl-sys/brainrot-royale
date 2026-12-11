--!strict
-- Ontwerpen (poppetjes) van de nieuwe kaarten. Werkt precies zoals CharacterModels.luau:
-- elk ontwerp bouwt het poppetje uit simpele onderdelen, de voorkant kijkt naar -Z en de voeten staan op Y = 0.
-- CharacterModels geeft zijn tekengereedschap ("kit") mee, zodat we hier dezelfde functies gebruiken.

type Ctx = {
	Model: Model,
	K: number,
}

type Design = {
	Height: number,
	Build: (ctx: Ctx, color: Color3) -> (),
}

export type Kit = {
	part: (
		ctx: Ctx,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		shape: Enum.PartType?,
		material: Enum.Material?
	) -> Part,
	ball: (ctx: Ctx, diameter: number, position: Vector3, color: Color3, material: Enum.Material?) -> Part,
	blob: (ctx: Ctx, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?) -> Part,
	vcyl: (
		ctx: Ctx,
		diameter: number,
		height: number,
		position: Vector3,
		color: Color3,
		material: Enum.Material?
	) -> Part,
	xcyl: (ctx: Ctx, diameter: number, length: number, position: Vector3, color: Color3) -> Part,
	eyes: (ctx: Ctx, y: number, z: number, spacing: number, size: number) -> (),
	angryBrows: (ctx: Ctx, y: number, z: number, spacing: number, size: number) -> (),
	mouth: (ctx: Ctx, position: Vector3, width: number) -> (),
	shade: (color: Color3, amount: number) -> Color3,
	tint: (color: Color3, amount: number) -> Color3,
	INK: Color3,
	WHITE: Color3,
	METAL: Color3,
	RED: Color3,
}

return function(designs: { [string]: Design }, kit: Kit)
	local part, ball, blob, vcyl, xcyl = kit.part, kit.ball, kit.blob, kit.vcyl, kit.xcyl
	local INK, WHITE, METAL = kit.INK, kit.WHITE, kit.METAL
	local HALF_PI = math.pi / 2

	-- Staafje van punt a naar punt b (zoals een stukje draad).
	local function segment(
		ctx: Ctx,
		a: Vector3,
		b: Vector3,
		diameter: number,
		color: Color3,
		material: Enum.Material?
	): Part
		local length = (b - a).Magnitude
		local mid = (a + b) / 2
		return part(
			ctx,
			Vector3.new(length + diameter * 0.5, diameter, diameter),
			CFrame.lookAt(mid, b) * CFrame.Angles(0, HALF_PI, 0),
			color,
			Enum.PartType.Cylinder,
			material
		)
	end

	-- Boogje in het platte vlak voor het poppetje (X-Y), van hoek `from` tot `to` (radialen).
	local function arc(
		ctx: Ctx,
		center: Vector3,
		radius: number,
		from: number,
		to: number,
		steps: number,
		diameter: number,
		color: Color3,
		material: Enum.Material?
	)
		local previous = center + Vector3.new(math.cos(from), math.sin(from), 0) * radius
		for i = 1, steps do
			local angle = from + (to - from) * i / steps
			local point = center + Vector3.new(math.cos(angle), math.sin(angle), 0) * radius
			segment(ctx, previous, point, diameter, color, material)
			previous = point
		end
	end

	-- Clippini: boze paperclip die op zijn punt huppelt.
	designs.Clippini = {
		Height = 4.2,
		Build = function(ctx, color)
			local wire = color
			local d = 0.32
			-- Buitenste lus.
			segment(ctx, Vector3.new(-0.85, 0.9, 0), Vector3.new(-0.85, 3.3, 0), d, wire, Enum.Material.Metal)
			segment(ctx, Vector3.new(0.85, 0.9, 0), Vector3.new(0.85, 2.8, 0), d, wire, Enum.Material.Metal)
			arc(ctx, Vector3.new(0, 3.3, 0), 0.85, 0, math.pi, 6, d, wire, Enum.Material.Metal)
			arc(ctx, Vector3.new(0, 0.9, 0), 0.85, math.pi, math.pi * 2, 6, d, wire, Enum.Material.Metal)
			-- Binnenste lus.
			segment(ctx, Vector3.new(-0.4, 1.3, 0.05), Vector3.new(-0.4, 2.8, 0.05), d, wire, Enum.Material.Metal)
			segment(ctx, Vector3.new(0.4, 1.3, 0.05), Vector3.new(0.4, 2.3, 0.05), d, wire, Enum.Material.Metal)
			arc(ctx, Vector3.new(0, 1.3, 0.05), 0.4, math.pi, math.pi * 2, 4, d, wire, Enum.Material.Metal)
			arc(ctx, Vector3.new(0.85 - 0.45 / 2 - 0.2, 2.8, 0.03), 0.42, 0, math.pi, 4, d, wire, Enum.Material.Metal)
			-- Gezicht op de draad.
			kit.eyes(ctx, 2.95, -0.25, 0.42, 0.75)
			kit.angryBrows(ctx, 3.4, -0.3, 0.42, 0.75)
			kit.mouth(ctx, Vector3.new(0, 2.35, -0.25), 0.55)
			-- Twee kleine voetjes.
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.55, 0.3, 0.8), CFrame.new(sideX * 0.45, 0.15, -0.15), INK)
			end
		end,
	}

	-- Buzzini: mug met een propellerpetje en een lange steeksnuit.
	designs.Buzzini = {
		Height = 3.6,
		Build = function(ctx, color)
			local body = color
			local stripe = kit.shade(color, 0.35)
			-- Achterlijf met streepjes.
			blob(ctx, Vector3.new(1.0, 1.0, 1.9), CFrame.new(0, 1.6, 0.9) * CFrame.Angles(math.rad(-15), 0, 0), body)
			for i = 0, 1 do
				blob(
					ctx,
					Vector3.new(1.05, 1.05, 0.25),
					CFrame.new(0, 1.62 + i * 0.1, 0.65 + i * 0.5) * CFrame.Angles(math.rad(-15), 0, 0),
					stripe
				)
			end
			-- Borststuk en hoofd.
			ball(ctx, 1.1, Vector3.new(0, 1.7, -0.1), body)
			ball(ctx, 1.4, Vector3.new(0, 2.3, -0.75), kit.tint(color, 0.15))
			kit.eyes(ctx, 2.45, -1.35, 0.33, 0.62)
			kit.angryBrows(ctx, 2.8, -1.38, 0.33, 0.62)
			-- Steeksnuit.
			segment(ctx, Vector3.new(0, 2.05, -1.35), Vector3.new(0, 1.55, -2.4), 0.12, INK)
			-- Doorzichtige vleugels.
			for _, sideX in { -1, 1 } do
				local wing = blob(
					ctx,
					Vector3.new(1.6, 0.08, 0.7),
					CFrame.new(sideX * 0.95, 2.2, 0.15) * CFrame.Angles(0, math.rad(-20) * sideX, math.rad(25) * sideX),
					Color3.fromRGB(210, 240, 255),
					Enum.Material.Glass
				)
				wing.Transparency = 0.45
				-- Dunne pootjes.
				segment(ctx, Vector3.new(sideX * 0.3, 1.4, -0.2), Vector3.new(sideX * 0.8, 0.35, -0.5), 0.08, INK)
				segment(ctx, Vector3.new(sideX * 0.3, 1.4, 0.1), Vector3.new(sideX * 0.85, 0.35, 0.4), 0.08, INK)
			end
			-- Propellerpetje.
			local capColor = Color3.fromRGB(255, 205, 60)
			blob(ctx, Vector3.new(1.15, 0.55, 1.15), CFrame.new(0, 2.95, -0.75), capColor)
			blob(ctx, Vector3.new(0.6, 0.12, 0.5), CFrame.new(0, 2.78, -1.35), Color3.fromRGB(70, 140, 255))
			vcyl(ctx, 0.12, 0.45, Vector3.new(0, 3.35, -0.75), INK)
			part(
				ctx,
				Vector3.new(1.4, 0.06, 0.26),
				CFrame.new(0, 3.58, -0.75) * CFrame.Angles(0, math.rad(30), 0),
				kit.RED
			)
			part(
				ctx,
				Vector3.new(1.4, 0.06, 0.26),
				CFrame.new(0, 3.58, -0.75) * CFrame.Angles(0, math.rad(120), 0),
				Color3.fromRGB(70, 140, 255)
			)
		end,
	}

	-- Pentolino: steelpannetje met een hete deksel en een lange steel.
	designs.Pentolino = {
		Height = 3.8,
		Build = function(ctx, color)
			local inside = kit.shade(color, 0.35)
			for _, sideX in { -1, 1 } do
				vcyl(ctx, 0.35, 0.5, Vector3.new(sideX * 0.55, 0.25, 0), INK)
				blob(ctx, Vector3.new(0.6, 0.3, 0.85), CFrame.new(sideX * 0.55, 0.12, -0.15), INK)
			end
			-- De pan zelf.
			vcyl(ctx, 2.5, 1.9, Vector3.new(0, 1.45, 0), color, Enum.Material.Metal)
			vcyl(ctx, 2.65, 0.18, Vector3.new(0, 2.4, 0), kit.tint(color, 0.25), Enum.Material.Metal)
			vcyl(ctx, 2.3, 0.05, Vector3.new(0, 2.38, 0), inside)
			-- Steel naar achteren.
			segment(ctx, Vector3.new(0, 1.9, 1.2), Vector3.new(0, 2.5, 2.7), 0.35, Color3.fromRGB(45, 35, 40))
			-- Scheve deksel met knopje, en wat stoom.
			local lid = CFrame.new(0.15, 2.75, 0) * CFrame.Angles(math.rad(-12), 0, math.rad(8))
			part(
				ctx,
				Vector3.new(0.18, 2.6, 2.6),
				lid * CFrame.Angles(0, 0, HALF_PI),
				METAL,
				Enum.PartType.Cylinder,
				Enum.Material.Metal
			)
			ball(ctx, 0.5, (lid * CFrame.new(0, 0.3, 0)).Position, kit.RED)
			for i, spot in { Vector3.new(-0.9, 3.0, 0.4), Vector3.new(-1.2, 3.4, 0.2), Vector3.new(-1.0, 3.75, 0.5) } do
				local puff = ball(ctx, 0.4 + i * 0.1, spot, WHITE)
				puff.Transparency = 0.35
			end
			-- Gezicht op de voorkant.
			kit.eyes(ctx, 1.75, -1.15, 0.45, 0.75)
			kit.angryBrows(ctx, 2.18, -1.2, 0.45, 0.75)
			kit.mouth(ctx, Vector3.new(0, 1.1, -1.18), 0.65)
		end,
	}

	-- Cannoncino: kanonnetje van gebundelde soepstengels op twee wieltjes.
	designs.Cannoncino = {
		Height = 3.2,
		Build = function(ctx, color)
			local wood = Color3.fromRGB(150, 95, 55)
			-- Onderstel en wieltjes.
			part(ctx, Vector3.new(1.8, 0.5, 2.4), CFrame.new(0, 0.55, 0.3), wood)
			for _, sideX in { -1, 1 } do
				xcyl(ctx, 1.4, 0.35, Vector3.new(sideX * 1.1, 0.7, 0.2), kit.shade(wood, 0.25))
				xcyl(ctx, 0.45, 0.4, Vector3.new(sideX * 1.1, 0.7, 0.2), METAL)
			end
			-- Loop: een bundel soepstengels die schuin naar voren wijst.
			local aim = CFrame.new(0, 1.65, -0.2) * CFrame.Angles(math.rad(12), 0, 0)
			for _, offset in
				{
					Vector2.new(0, 0),
					Vector2.new(0.42, 0.25),
					Vector2.new(-0.42, 0.25),
					Vector2.new(0.42, -0.25),
					Vector2.new(-0.42, -0.25),
					Vector2.new(0, 0.5),
					Vector2.new(0, -0.5),
				}
			do
				local stick = aim * CFrame.new(offset.X, offset.Y, 0)
				part(
					ctx,
					Vector3.new(3.0, 0.42, 0.42),
					stick * CFrame.Angles(0, HALF_PI, 0),
					kit.tint(color, (offset.X + offset.Y) * 0.15 + 0.05),
					Enum.PartType.Cylinder
				)
			end
			-- Rood lintje om de bundel.
			part(
				ctx,
				Vector3.new(0.3, 1.5, 1.5),
				aim * CFrame.new(0, 0, 0.3) * CFrame.Angles(0, HALF_PI, 0),
				kit.RED,
				Enum.PartType.Cylinder
			)
			-- Donkere monding met een broodkorst erin.
			ball(ctx, 0.7, (aim * CFrame.new(0, 0, -1.5)).Position, Color3.fromRGB(110, 60, 30))
			-- Oogjes bovenop, achter het lintje.
			kit.eyes(ctx, 2.55, 0.0, 0.35, 0.62)
			kit.angryBrows(ctx, 2.92, -0.05, 0.35, 0.62)
		end,
	}
end
