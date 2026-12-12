--!strict
-- GEGENEREERD door tools/blender3d/make_rigs_lua.py: niet met de hand aanpassen.
-- Per 3D-model de bewegende delen: draaipunt (Hinge) en as (Axis), als deel van de modelhoogte,
-- gemeten vanaf midden-onder van het model. Role zegt hoe het deel beweegt (zie Juice).

export type Part = { Role: string, Hinge: Vector3, Axis: Vector3, Phase: number }

local ModelRigs: { [string]: { [string]: Part } } = {
	PolpoPizzaiolo = {
		Tentacle1 = {
			Role = "Walk",
			Hinge = Vector3.new(0.1766, 0.2562, 0.0412),
			Axis = Vector3.new(-0.342, 0.0, -0.9397),
			Phase = 0,
		},
		Tentacle2 = {
			Role = "Walk",
			Hinge = Vector3.new(0.1063, 0.2562, -0.0292),
			Axis = Vector3.new(-0.9397, 0.0, -0.342),
			Phase = 1,
		},
		Tentacle3 = {
			Role = "Walk",
			Hinge = Vector3.new(0.0072, 0.2562, -0.0205),
			Axis = Vector3.new(-0.866, 0.0, 0.5),
			Phase = 2,
		},
		Tentacle4 = {
			Role = "Walk",
			Hinge = Vector3.new(-0.0476, 0.2562, 0.051),
			Axis = Vector3.new(-0.2588, 0.0, 0.9659),
			Phase = 3,
		},
		Tentacle5 = {
			Role = "Walk",
			Hinge = Vector3.new(-0.0359, 0.2562, 0.1403),
			Axis = Vector3.new(0.5, 0.0, 0.866),
			Phase = 4,
		},
		Tentacle6 = {
			Role = "Walk",
			Hinge = Vector3.new(0.1562, 0.2562, 0.1571),
			Axis = Vector3.new(0.6428, 0.0, -0.766),
			Phase = 5,
		},
		Arm = { Role = "Throw", Hinge = Vector3.new(-0.1222, 0.3739, 0.0579), Axis = Vector3.new(-1, 0, 0), Phase = 0 },
	},
}

return ModelRigs
