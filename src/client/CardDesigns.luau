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
	MOUTH: Color3,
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
	-- ============ Arena 2 ============

	-- Forkaroni: een vork met een boos gezichtje (valt als spreuk uit de lucht).
	designs.Forkaroni = {
		Height = 5.0,
		Build = function(ctx, color)
			segment(ctx, Vector3.new(0, 0.2, 0), Vector3.new(0, 2.7, 0), 0.45, color, Enum.Material.Metal)
			blob(ctx, Vector3.new(1.6, 1.0, 0.45), CFrame.new(0, 3.0, 0), color, Enum.Material.Metal)
			for _, x in { -0.6, -0.2, 0.2, 0.6 } do
				segment(ctx, Vector3.new(x, 3.2, 0), Vector3.new(x, 4.8, 0), 0.2, color, Enum.Material.Metal)
			end
			kit.eyes(ctx, 3.05, -0.25, 0.32, 0.55)
			kit.angryBrows(ctx, 3.38, -0.3, 0.32, 0.55)
			kit.mouth(ctx, Vector3.new(0, 2.6, -0.2), 0.4)
		end,
	}

	-- Ventolone: staande ventilator met boze wenkbrauwen.
	designs.Ventolone = {
		Height = 5.2,
		Build = function(ctx, color)
			vcyl(ctx, 2.4, 0.35, Vector3.new(0, 0.18, 0), kit.shade(color, 0.3))
			vcyl(ctx, 0.35, 2.4, Vector3.new(0, 1.5, 0), METAL, Enum.Material.Metal)
			ball(ctx, 1.4, Vector3.new(0, 3.4, 0.5), color)
			-- Rooster en drie bladen voor de motor.
			arc(ctx, Vector3.new(0, 3.4, -0.35), 1.6, 0, math.pi * 2, 14, 0.12, METAL, Enum.Material.Metal)
			for i = 0, 2 do
				local angle = i * math.pi * 2 / 3
				blob(
					ctx,
					Vector3.new(1.3, 0.6, 0.12),
					CFrame.new(0, 3.4, -0.2)
						* CFrame.Angles(0, 0, angle)
						* CFrame.new(0.75, 0, 0)
						* CFrame.Angles(0.3, 0, 0),
					kit.tint(color, 0.3)
				)
			end
			-- Gezicht op het middenstuk.
			ball(ctx, 0.9, Vector3.new(0, 3.4, -0.35), WHITE)
			kit.eyes(ctx, 3.5, -0.75, 0.2, 0.35)
			kit.angryBrows(ctx, 3.72, -0.78, 0.2, 0.35)
		end,
	}

	-- Staplerone: reuzennietmachine met een tandeloze grijns.
	designs.Staplerone = {
		Height = 3.0,
		Build = function(ctx, color)
			part(ctx, Vector3.new(1.8, 0.5, 3.6), CFrame.new(0, 0.25, 0), kit.shade(color, 0.45))
			part(ctx, Vector3.new(1.6, 0.25, 3.0), CFrame.new(0, 0.6, -0.2), METAL, nil, Enum.Material.Metal)
			-- Bovenarm schuin omhoog vanaf het scharnier achteraan.
			local arm = CFrame.new(0, 1.4, 0.2) * CFrame.Angles(math.rad(12), 0, 0)
			part(ctx, Vector3.new(1.9, 0.9, 3.6), arm, color)
			part(ctx, Vector3.new(1.95, 0.25, 3.0), arm * CFrame.new(0, 0.5, 0.1), kit.tint(color, 0.2))
			xcyl(ctx, 0.6, 2.0, Vector3.new(0, 1.0, 1.7), METAL)
			-- Gezicht op de neus van de arm, met nietjes als tanden.
			kit.eyes(ctx, 1.95, -1.6, 0.4, 0.6)
			kit.angryBrows(ctx, 2.3, -1.65, 0.4, 0.6)
			for _, x in { -0.4, 0, 0.4 } do
				part(ctx, Vector3.new(0.18, 0.35, 0.1), CFrame.new(x, 0.85, -1.75), WHITE)
			end
		end,
	}

	-- Cucumbo: komkommer met zonnebril en een lang geweer.
	designs.Cucumbo = {
		Height = 5.0,
		Build = function(ctx, color)
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.55, 0.3, 0.8), CFrame.new(sideX * 0.4, 0.15, -0.15), INK)
			end
			blob(ctx, Vector3.new(1.7, 4.4, 1.7), CFrame.new(0, 2.45, 0), color)
			for _, spot in
				{
					Vector3.new(-0.7, 1.4, -0.4),
					Vector3.new(0.75, 2.2, -0.3),
					Vector3.new(-0.6, 3.4, 0.4),
					Vector3.new(0.5, 1.0, 0.5),
				}
			do
				ball(ctx, 0.25, spot, kit.tint(color, 0.35))
			end
			-- Zonnebril.
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.6, 0.4, 0.15), CFrame.new(sideX * 0.33, 3.5, -0.82), INK)
			end
			part(ctx, Vector3.new(0.3, 0.08, 0.08), CFrame.new(0, 3.55, -0.85), INK)
			blob(ctx, Vector3.new(0.6, 0.2, 0.15), CFrame.new(0, 2.85, -0.82), kit.MOUTH)
			-- Geweer schuin vooruit.
			segment(ctx, Vector3.new(0.85, 2.2, 0.4), Vector3.new(0.85, 2.9, -1.9), 0.22, Color3.fromRGB(50, 45, 55))
			part(ctx, Vector3.new(0.3, 0.45, 0.9), CFrame.new(0.85, 2.15, 0.55), Color3.fromRGB(120, 75, 40))
			ball(ctx, 0.45, Vector3.new(0.85, 2.3, -0.2), kit.shade(color, 0.15))
		end,
	}

	-- ============ Arena 3 ============

	-- Zappa Zappa: grijnzend stopcontact.
	designs.ZappaZappa = {
		Height = 3.6,
		Build = function(ctx, color)
			part(ctx, Vector3.new(2.9, 3.4, 0.4), CFrame.new(0, 1.8, 0.3), Color3.fromRGB(225, 225, 215))
			blob(ctx, Vector3.new(2.6, 3.2, 0.9), CFrame.new(0, 1.8, 0), Color3.fromRGB(245, 245, 240))
			vcyl(ctx, 1.9, 0.25, Vector3.new(0, 1.6, -0.4), Color3.fromRGB(225, 225, 220)).CFrame *= CFrame.Angles(
				math.rad(90),
				0,
				0
			)
			-- Twee gaatjes als ogen, met boze wenkbrauwen.
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.35, 0.55, 0.2), CFrame.new(sideX * 0.4, 2.0, -0.55), INK)
			end
			kit.angryBrows(ctx, 2.55, -0.55, 0.4, 0.6)
			blob(ctx, Vector3.new(1.0, 0.3, 0.15), CFrame.new(0, 1.2, -0.55), kit.MOUTH)
			-- Bliksempjes.
			for _, sideX in { -1, 1 } do
				local zap = part(
					ctx,
					Vector3.new(0.15, 0.9, 0.15),
					CFrame.new(sideX * 1.25, 3.3, -0.3) * CFrame.Angles(0, 0, math.rad(25) * sideX),
					color,
					nil,
					Enum.Material.Neon
				)
				zap.CastShadow = false
			end
		end,
	}

	-- Fiammo: lucifer met een te groot vuurhoofd.
	designs.Fiammo = {
		Height = 4.4,
		Build = function(ctx, color)
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.4, 0.25, 0.6), CFrame.new(sideX * 0.25, 0.12, -0.1), INK)
			end
			vcyl(ctx, 0.6, 2.2, Vector3.new(0, 1.2, 0), Color3.fromRGB(235, 200, 140))
			blob(ctx, Vector3.new(1.6, 1.4, 1.5), CFrame.new(0, 2.8, 0), Color3.fromRGB(200, 40, 40))
			local flame = blob(ctx, Vector3.new(1.1, 1.6, 1.0), CFrame.new(0, 3.75, 0.1), color, Enum.Material.Neon)
			flame.Transparency = 0.1
			local core = blob(
				ctx,
				Vector3.new(0.6, 1.0, 0.6),
				CFrame.new(0, 3.7, 0.0),
				Color3.fromRGB(255, 230, 120),
				Enum.Material.Neon
			)
			core.Transparency = 0.1
			kit.eyes(ctx, 2.85, -0.7, 0.32, 0.55)
			kit.angryBrows(ctx, 3.2, -0.72, 0.32, 0.55)
		end,
	}

	-- Ditalini: kort pastabuisje met een legerhelmpje.
	designs.Ditalini = {
		Height = 3.0,
		Build = function(ctx, color)
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.45, 0.25, 0.65), CFrame.new(sideX * 0.35, 0.12, -0.1), INK)
			end
			vcyl(ctx, 1.6, 1.7, Vector3.new(0, 1.15, 0), color)
			for _, y in { 0.6, 1.0, 1.4, 1.8 } do
				vcyl(ctx, 1.65, 0.08, Vector3.new(0, y, 0), kit.shade(color, 0.12))
			end
			vcyl(ctx, 0.9, 0.05, Vector3.new(0, 2.0, 0), kit.shade(color, 0.5))
			-- Helmpje.
			blob(ctx, Vector3.new(1.8, 1.1, 1.8), CFrame.new(0, 2.3, 0.05), Color3.fromRGB(90, 120, 60))
			vcyl(ctx, 2.0, 0.1, Vector3.new(0, 2.05, 0.05), Color3.fromRGB(70, 95, 45))
			kit.eyes(ctx, 1.4, -0.8, 0.33, 0.55)
			kit.mouth(ctx, Vector3.new(0, 0.85, -0.78), 0.4)
		end,
	}

	-- Valigio: koffer met riemen, een handvat en een ondeugende grijns.
	designs.Valigio = {
		Height = 3.6,
		Build = function(ctx, color)
			part(ctx, Vector3.new(3.0, 2.4, 1.2), CFrame.new(0, 1.5, 0), color)
			for _, x in { -0.8, 0.8 } do
				part(ctx, Vector3.new(0.3, 2.45, 1.25), CFrame.new(x, 1.5, 0), Color3.fromRGB(90, 55, 35))
			end
			for _, sx in { -1, 1 } do
				for _, sy in { 0.35, 2.65 } do
					ball(ctx, 0.35, Vector3.new(sx * 1.45, sy, -0.55), METAL)
				end
			end
			arc(ctx, Vector3.new(0, 2.7, 0), 0.55, 0, math.pi, 5, 0.22, INK)
			-- Plakkers en gezicht.
			blob(ctx, Vector3.new(0.6, 0.5, 0.1), CFrame.new(-1.05, 0.7, -0.62), Color3.fromRGB(80, 170, 220))
			kit.eyes(ctx, 1.9, -0.62, 0.38, 0.6)
			kit.angryBrows(ctx, 2.25, -0.65, 0.38, 0.6)
			kit.mouth(ctx, Vector3.new(0, 1.2, -0.6), 0.7)
		end,
	}

	-- ============ Arena 4 ============

	-- Bulloni: moer-en-bout-boefje met een snor.
	designs.Bulloni = {
		Height = 3.8,
		Build = function(ctx, color)
			-- Draadeind als beentjes.
			for _, sideX in { -1, 1 } do
				vcyl(ctx, 0.4, 0.9, Vector3.new(sideX * 0.4, 0.45, 0), kit.shade(color, 0.2), Enum.Material.Metal)
			end
			-- Moer als lijf (zeskant benaderd met een cilinder en vlakjes).
			vcyl(ctx, 2.2, 1.1, Vector3.new(0, 1.45, 0), color, Enum.Material.Metal)
			for i = 0, 5 do
				local angle = i * math.pi / 3
				part(
					ctx,
					Vector3.new(1.1, 1.1, 0.1),
					CFrame.new(math.sin(angle) * 1.05, 1.45, math.cos(angle) * 1.05) * CFrame.Angles(0, angle, 0),
					kit.tint(color, 0.15),
					nil,
					Enum.Material.Metal
				)
			end
			-- Boutkop als hoofd.
			vcyl(ctx, 1.6, 1.2, Vector3.new(0, 2.65, 0), kit.tint(color, 0.1), Enum.Material.Metal)
			vcyl(ctx, 1.65, 0.15, Vector3.new(0, 3.3, 0), kit.shade(color, 0.25), Enum.Material.Metal)
			kit.eyes(ctx, 2.85, -0.75, 0.33, 0.55)
			kit.angryBrows(ctx, 3.2, -0.78, 0.33, 0.55)
			for _, sideX in { -1, 1 } do
				blob(
					ctx,
					Vector3.new(0.65, 0.28, 0.3),
					CFrame.new(sideX * 0.3, 2.35, -0.82) * CFrame.Angles(0, 0, math.rad(15) * sideX),
					INK
				)
			end
		end,
	}

	-- Stirella: gloeiend strijkijzer dat stoom blaast.
	designs.Stirella = {
		Height = 3.0,
		Build = function(ctx, color)
			-- Gloeiende zool.
			local sole = blob(ctx, Vector3.new(2.4, 0.3, 3.4), CFrame.new(0, 0.2, 0), color, Enum.Material.Neon)
			sole.Transparency = 0.05
			part(ctx, Vector3.new(2.2, 0.15, 2.6), CFrame.new(0, 0.42, 0.3), METAL, nil, Enum.Material.Metal)
			-- Lijf: puntig naar voren.
			blob(ctx, Vector3.new(2.3, 1.4, 3.3), CFrame.new(0, 1.0, 0), Color3.fromRGB(70, 150, 230))
			blob(ctx, Vector3.new(1.6, 0.6, 2.2), CFrame.new(0, 1.65, 0.3), WHITE)
			-- Handvat.
			segment(ctx, Vector3.new(0, 1.9, 1.1), Vector3.new(0, 2.7, 0.6), 0.35, INK)
			segment(ctx, Vector3.new(0, 2.7, 0.6), Vector3.new(0, 2.6, -0.6), 0.35, INK)
			segment(ctx, Vector3.new(0, 2.6, -0.6), Vector3.new(0, 1.9, -0.8), 0.35, INK)
			-- Stoomwolkjes en gezicht.
			for i, spot in { Vector3.new(-0.9, 0.6, -1.6), Vector3.new(0.9, 0.7, -1.5), Vector3.new(0, 0.9, -1.9) } do
				local puff = ball(ctx, 0.45 + i * 0.08, spot, WHITE)
				puff.Transparency = 0.4
			end
			kit.eyes(ctx, 1.2, -1.35, 0.35, 0.55)
			kit.angryBrows(ctx, 1.55, -1.4, 0.35, 0.55)
		end,
	}

	-- Donutino: vliegende donut (rechtop, zodat je het gat ziet) met glazuur en vleugeltjes.
	designs.Donutino = {
		Height = 3.0,
		Build = function(ctx, color)
			local dough = Color3.fromRGB(215, 160, 95)
			local center = Vector3.new(0, 1.5, 0)
			-- Ring van bolletjes rond een gat, met glazuur aan de voorkant.
			for i = 0, 13 do
				local angle = i / 14 * math.pi * 2
				local pos = center + Vector3.new(math.cos(angle) * 1.0, math.sin(angle) * 1.0, 0)
				ball(ctx, 1.0, pos, dough)
				ball(ctx, 0.85, pos + Vector3.new(0, 0, -0.2), color)
			end
			-- Hagelslag op het glazuur.
			local sprinkles = { kit.RED, Color3.fromRGB(80, 170, 255), Color3.fromRGB(255, 230, 80), WHITE }
			for i = 0, 11 do
				local angle = i / 12 * math.pi * 2 + 0.25
				part(
					ctx,
					Vector3.new(0.3, 0.09, 0.09),
					CFrame.new(center + Vector3.new(math.cos(angle) * 1.0, math.sin(angle) * 1.0, -0.6))
						* CFrame.Angles(0, 0, angle * 3),
					sprinkles[i % 4 + 1]
				)
			end
			-- Vleugeltjes opzij.
			for _, sideX in { -1, 1 } do
				blob(
					ctx,
					Vector3.new(1.3, 0.7, 0.15),
					CFrame.new(sideX * 1.9, 2.0, 0.2) * CFrame.Angles(0, math.rad(20) * sideX, math.rad(-25) * sideX),
					WHITE
				)
			end
			-- Gezicht bovenop de ring.
			kit.eyes(ctx, 2.55, -0.6, 0.32, 0.55)
			kit.angryBrows(ctx, 2.9, -0.62, 0.32, 0.55)
		end,
	}

	-- Strega Pasta: heks met een vergiet als hoed en spaghettihaar.
	designs.StregaPasta = {
		Height = 5.4,
		Build = function(ctx, color)
			local pasta = Color3.fromRGB(250, 220, 120)
			-- Gewaad van steeds smallere schijven.
			vcyl(ctx, 2.4, 0.8, Vector3.new(0, 0.4, 0), kit.shade(color, 0.2))
			vcyl(ctx, 2.0, 0.8, Vector3.new(0, 1.15, 0), color)
			vcyl(ctx, 1.6, 0.8, Vector3.new(0, 1.9, 0), kit.shade(color, 0.1))
			-- Hoofd.
			ball(ctx, 1.7, Vector3.new(0, 3.0, 0), Color3.fromRGB(190, 235, 160))
			kit.eyes(ctx, 3.1, -0.72, 0.33, 0.5)
			kit.mouth(ctx, Vector3.new(0, 2.6, -0.7), 0.4)
			ball(ctx, 0.35, Vector3.new(0, 2.85, -0.85), Color3.fromRGB(150, 200, 120))
			-- Spaghettihaar.
			for i = 0, 7 do
				local angle = math.rad(-60 + i * 30)
				local top = Vector3.new(math.sin(angle) * 0.8, 3.5, math.cos(angle) * 0.75)
				segment(ctx, top, top + Vector3.new(math.sin(angle) * 0.4, -1.7, math.cos(angle) * 0.2), 0.12, pasta)
			end
			-- Vergiet als hoed, met gaatjes.
			blob(ctx, Vector3.new(2.0, 1.2, 2.0), CFrame.new(0, 3.85, 0), METAL, Enum.Material.Metal)
			vcyl(ctx, 2.6, 0.12, Vector3.new(0, 3.4, 0), METAL, Enum.Material.Metal)
			for i = 0, 5 do
				local angle = i / 6 * math.pi * 2
				ball(ctx, 0.18, Vector3.new(math.cos(angle) * 0.75, 4.05, math.sin(angle) * 0.75), INK)
			end
			-- Pollepel als toverstaf.
			segment(ctx, Vector3.new(1.0, 1.7, -0.3), Vector3.new(1.4, 3.2, -0.6), 0.16, Color3.fromRGB(150, 100, 55))
			ball(ctx, 0.5, Vector3.new(1.45, 3.35, -0.62), Color3.fromRGB(150, 100, 55))
		end,
	}

	-- ============ Arena 5 ============

	-- Mortadellona: katapult met een plak mortadella vol olijven.
	designs.Mortadellona = {
		Height = 3.2,
		Build = function(ctx, color)
			local wood = Color3.fromRGB(145, 95, 55)
			part(ctx, Vector3.new(2.2, 0.6, 2.6), CFrame.new(0, 0.6, 0), wood)
			for _, sx in { -1, 1 } do
				for _, sz in { -0.9, 0.9 } do
					xcyl(ctx, 0.8, 0.3, Vector3.new(sx * 1.2, 0.45, sz), kit.shade(wood, 0.3))
				end
			end
			-- Werparm met de mortadella-schijf als bakje.
			segment(ctx, Vector3.new(0, 1.0, 0.8), Vector3.new(0, 2.4, -0.4), 0.3, kit.shade(wood, 0.15))
			local slice = CFrame.new(0, 2.6, -0.5) * CFrame.Angles(math.rad(-30), 0, 0)
			part(
				ctx,
				Vector3.new(0.25, 1.9, 1.9),
				slice * CFrame.Angles(0, 0, math.pi / 2),
				color,
				Enum.PartType.Cylinder
			)
			for _, offset in { Vector2.new(0.4, 0.3), Vector2.new(-0.5, -0.1), Vector2.new(0.1, -0.5) } do
				ball(ctx, 0.22, (slice * CFrame.new(offset.X, 0.14, offset.Y)).Position, WHITE)
			end
			ball(ctx, 0.5, (slice * CFrame.new(0, 0.35, 0)).Position, Color3.fromRGB(80, 110, 40))
			ball(ctx, 0.45, (slice * CFrame.new(0.35, 0.3, 0.2)).Position, Color3.fromRGB(60, 90, 30))
			-- Gezicht op de voorkant van de kar.
			kit.eyes(ctx, 0.75, -1.35, 0.4, 0.5)
			kit.angryBrows(ctx, 1.05, -1.38, 0.4, 0.5)
		end,
	}

	-- Missilasagna: lasagne met een raketneus, vinnen en een vlam.
	designs.Missilasagna = {
		Height = 5.0,
		Build = function(ctx, color)
			local layers = {
				Color3.fromRGB(245, 215, 120),
				color,
				Color3.fromRGB(250, 245, 230),
				color,
				Color3.fromRGB(245, 215, 120),
			}
			for i, c in layers do
				part(ctx, Vector3.new(1.8, 0.45, 1.8), CFrame.new(0, 0.9 + i * 0.45, 0), c)
			end
			blob(ctx, Vector3.new(1.8, 1.6, 1.8), CFrame.new(0, 3.65, 0), kit.RED)
			for _, angle in { 0, math.pi / 2, math.pi, math.pi * 1.5 } do
				part(
					ctx,
					Vector3.new(0.12, 0.9, 0.8),
					CFrame.Angles(0, angle, 0) * CFrame.new(0, 1.3, 1.1),
					METAL,
					nil,
					Enum.Material.Metal
				)
			end
			local flame = blob(
				ctx,
				Vector3.new(1.0, 1.3, 1.0),
				CFrame.new(0, 0.6, 0),
				Color3.fromRGB(255, 160, 40),
				Enum.Material.Neon
			)
			flame.Transparency = 0.15
			kit.eyes(ctx, 2.25, -0.95, 0.35, 0.55)
			kit.angryBrows(ctx, 2.6, -0.98, 0.35, 0.55)
		end,
	}

	-- Granita: beker met een ijsbol en een rietje.
	designs.Granita = {
		Height = 4.2,
		Build = function(ctx, color)
			local cup = vcyl(ctx, 1.9, 2.2, Vector3.new(0, 1.1, 0), Color3.fromRGB(230, 245, 255), Enum.Material.Glass)
			cup.Transparency = 0.25
			vcyl(ctx, 1.7, 1.9, Vector3.new(0, 1.05, 0), color, Enum.Material.Ice)
			blob(ctx, Vector3.new(2.2, 1.4, 2.2), CFrame.new(0, 2.5, 0), kit.tint(color, 0.3), Enum.Material.Ice)
			segment(ctx, Vector3.new(0.3, 2.4, 0.2), Vector3.new(0.7, 4.1, 0.5), 0.18, kit.RED)
			kit.eyes(ctx, 1.35, -0.95, 0.35, 0.55)
			kit.mouth(ctx, Vector3.new(0, 0.8, -0.93), 0.45)
		end,
	}

	-- Mozzaloon: mozzarella-luchtballon met een mandje tomaten.
	designs.Mozzaloon = {
		Height = 6.0,
		Build = function(ctx, color)
			ball(ctx, 3.6, Vector3.new(0, 4.0, 0), color)
			blob(
				ctx,
				Vector3.new(1.2, 0.3, 0.7),
				CFrame.new(0.3, 5.75, 0) * CFrame.Angles(0, 0.5, 0.3),
				Color3.fromRGB(60, 160, 60)
			)
			kit.eyes(ctx, 4.2, -1.6, 0.5, 0.8)
			kit.angryBrows(ctx, 4.7, -1.65, 0.5, 0.8)
			kit.mouth(ctx, Vector3.new(0, 3.5, -1.65), 0.6)
			-- Touwtjes naar het mandje.
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					segment(ctx, Vector3.new(sx * 0.9, 2.5, sz * 0.9), Vector3.new(sx * 0.6, 1.1, sz * 0.6), 0.08, INK)
				end
			end
			part(ctx, Vector3.new(1.5, 0.9, 1.5), CFrame.new(0, 0.6, 0), Color3.fromRGB(150, 95, 50))
			for _, spot in { Vector3.new(-0.3, 1.15, -0.2), Vector3.new(0.35, 1.2, 0.2), Vector3.new(0.1, 1.15, -0.4) } do
				ball(ctx, 0.55, spot, kit.RED)
			end
		end,
	}

	-- ============ Arena 6 ============

	-- Armadio Armato: kledingkast in harnas met een kleerhanger als zwaard.
	designs.ArmadioArmato = {
		Height = 5.6,
		Build = function(ctx, color)
			for _, sideX in { -1, 1 } do
				part(ctx, Vector3.new(0.6, 0.6, 0.6), CFrame.new(sideX * 0.8, 0.3, 0), METAL, nil, Enum.Material.Metal)
			end
			part(ctx, Vector3.new(2.8, 4.0, 1.8), CFrame.new(0, 2.6, 0), color)
			-- Twee deuren met knopjes.
			for _, sideX in { -1, 1 } do
				part(ctx, Vector3.new(1.25, 3.6, 0.1), CFrame.new(sideX * 0.67, 2.6, -0.92), kit.tint(color, 0.12))
				ball(ctx, 0.25, Vector3.new(sideX * 0.15, 2.6, -1.0), Color3.fromRGB(255, 210, 70))
				-- Schouderstukken.
				blob(ctx, Vector3.new(1.3, 0.7, 2.0), CFrame.new(sideX * 1.4, 4.4, 0), METAL, Enum.Material.Metal)
			end
			-- Helm met vizier.
			vcyl(ctx, 1.8, 0.9, Vector3.new(0, 5.05, 0), METAL, Enum.Material.Metal)
			part(ctx, Vector3.new(1.4, 0.25, 0.1), CFrame.new(0, 5.05, -0.92), INK)
			ball(ctx, 0.5, Vector3.new(0, 5.6, 0), kit.RED)
			kit.eyes(ctx, 3.7, -0.97, 0.45, 0.6)
			kit.angryBrows(ctx, 4.05, -1.0, 0.45, 0.6)
			-- Kleerhanger-zwaard.
			segment(ctx, Vector3.new(1.6, 2.2, -0.6), Vector3.new(2.0, 4.6, -1.4), 0.2, METAL, Enum.Material.Metal)
			arc(ctx, Vector3.new(2.15, 4.85, -1.45), 0.25, -math.pi / 2, math.pi, 5, 0.12, METAL, Enum.Material.Metal)
		end,
	}

	-- Maestro Tempo: metronoom in rokkostuum met een dirigeerstokje.
	designs.MaestroTempo = {
		Height = 5.4,
		Build = function(ctx, color)
			local wood = Color3.fromRGB(130, 80, 45)
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.5, 0.3, 0.75), CFrame.new(sideX * 0.45, 0.15, -0.1), INK)
			end
			-- Piramidevormig lijf van houten blokjes.
			for i, w in { 2.2, 1.9, 1.6, 1.3, 1.0 } do
				part(
					ctx,
					Vector3.new(w, 0.8, w * 0.8),
					CFrame.new(0, 0.3 + i * 0.75, 0),
					if i % 2 == 0 then wood else kit.shade(wood, 0.12)
				)
			end
			-- Slinger met gewichtje.
			segment(ctx, Vector3.new(0, 1.2, -0.95), Vector3.new(0.5, 4.6, -0.95), 0.12, METAL, Enum.Material.Metal)
			part(ctx, Vector3.new(0.45, 0.35, 0.2), CFrame.new(0.32, 3.4, -0.98), Color3.fromRGB(255, 210, 70))
			-- Rokkostuum: panden en strikje.
			for _, sideX in { -1, 1 } do
				blob(ctx, Vector3.new(0.5, 1.6, 0.3), CFrame.new(sideX * 0.9, 1.3, 0.75), INK)
			end
			blob(ctx, Vector3.new(0.9, 0.35, 0.2), CFrame.new(0, 2.6, -0.85), color)
			kit.eyes(ctx, 3.4, -0.7, 0.3, 0.5)
			kit.angryBrows(ctx, 3.75, -0.72, 0.3, 0.5)
			-- Dirigeerstokje.
			ball(ctx, 0.4, Vector3.new(1.3, 2.5, -0.5), WHITE)
			segment(ctx, Vector3.new(1.3, 2.5, -0.5), Vector3.new(1.9, 3.6, -0.9), 0.08, WHITE)
		end,
	}

	-- Telescopino: telescoopje op drie pootjes.
	designs.Telescopino = {
		Height = 3.6,
		Build = function(ctx, color)
			local brass = color
			for i = 0, 2 do
				local angle = i / 3 * math.pi * 2
				segment(
					ctx,
					Vector3.new(0, 1.7, 0.2),
					Vector3.new(math.sin(angle) * 1.0, 0.05, 0.2 + math.cos(angle) * 1.0),
					0.15,
					Color3.fromRGB(120, 80, 50)
				)
			end
			-- Buis schuin omhoog, van dik (achter) naar dun (voor).
			segment(
				ctx,
				Vector3.new(0, 1.9, 1.0),
				Vector3.new(0, 2.4, -0.3),
				1.1,
				kit.shade(brass, 0.2),
				Enum.Material.Metal
			)
			segment(ctx, Vector3.new(0, 2.4, -0.3), Vector3.new(0, 2.9, -1.4), 0.8, brass, Enum.Material.Metal)
			local lens = ball(ctx, 0.7, Vector3.new(0, 2.95, -1.5), Color3.fromRGB(160, 220, 255), Enum.Material.Glass)
			lens.Transparency = 0.2
			-- Oogjes bovenop de buis, met een sterretje erboven.
			kit.eyes(ctx, 3.2, -0.85, 0.25, 0.45)
			ball(ctx, 0.4, Vector3.new(0, 3.3, 0.5), Color3.fromRGB(255, 235, 120), Enum.Material.Neon)
		end,
	}

	-- Sir Carrello: winkelkar-ridder met een stokbrood als lans.
	designs.SirCarrello = {
		Height = 4.6,
		Build = function(ctx, color)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					ball(ctx, 0.5, Vector3.new(sx * 0.85, 0.25, sz * 1.1), INK)
				end
			end
			part(ctx, Vector3.new(1.9, 0.15, 2.6), CFrame.new(0, 0.6, 0), color, nil, Enum.Material.Metal)
			-- Draadmand: dunne staafjes.
			for _, x in { -0.95, 0.95 } do
				segment(ctx, Vector3.new(x, 0.7, -1.25), Vector3.new(x, 2.3, -1.25), 0.1, color, Enum.Material.Metal)
				segment(ctx, Vector3.new(x, 0.7, 1.25), Vector3.new(x, 2.3, 1.25), 0.1, color, Enum.Material.Metal)
				segment(ctx, Vector3.new(x, 2.3, -1.25), Vector3.new(x, 2.3, 1.25), 0.1, color, Enum.Material.Metal)
			end
			for _, z in { -1.25, 1.25 } do
				segment(ctx, Vector3.new(-0.95, 2.3, z), Vector3.new(0.95, 2.3, z), 0.1, color, Enum.Material.Metal)
				for _, y in { 1.2, 1.75 } do
					segment(ctx, Vector3.new(-0.95, y, z), Vector3.new(0.95, y, z), 0.07, color, Enum.Material.Metal)
				end
			end
			-- Duwstang achteraan.
			segment(ctx, Vector3.new(-1.0, 2.8, 1.6), Vector3.new(1.0, 2.8, 1.6), 0.18, kit.RED)
			-- Helm met pluim, op de mand.
			ball(ctx, 1.6, Vector3.new(0, 3.0, -0.2), METAL, Enum.Material.Metal)
			part(ctx, Vector3.new(1.0, 0.2, 0.1), CFrame.new(0, 3.05, -1.0), INK)
			blob(ctx, Vector3.new(0.35, 1.0, 1.2), CFrame.new(0, 4.0, 0.0), kit.RED)
			kit.eyes(ctx, 1.7, -1.3, 0.4, 0.55)
			kit.angryBrows(ctx, 2.05, -1.32, 0.4, 0.55)
			-- Stokbrood-lans.
			segment(ctx, Vector3.new(0.9, 2.0, 0.3), Vector3.new(1.1, 2.2, -2.6), 0.4, Color3.fromRGB(215, 160, 80))
		end,
	}
end
