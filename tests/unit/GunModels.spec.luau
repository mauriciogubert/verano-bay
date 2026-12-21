--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local GunModels = loadShared("Config/GunModels")
	local Weapons = loadShared("Config/Weapons")

	-- Every gun but the grenade, as { id, def }.
	local function guns(): { { id: string, def: any } }
		local list = {}
		for _, def in Weapons.list do
			if def.class ~= "grenade" then
				table.insert(list, { id = def.id, def = def })
			end
		end
		return list
	end

	return {
		["every gun has a blocky model as long as its handle"] = function()
			for _, g in guns() do
				local model = GunModels[g.id]
				expect.truthy(model ~= nil, `no model for {g.id}`)
				expect.truthy(math.abs(model.length - g.def.size.Z) < 1e-6, `{g.id} model length ~= handle length`)
			end
		end,
		["every box stays inside the handle's length"] = function()
			for id, model in GunModels do
				local half = model.length / 2 + 0.05
				for _, box in model.boxes do
					local front = box.pos.Z - box.size.Z / 2
					local back = box.pos.Z + box.size.Z / 2
					expect.truthy(front >= -half and back <= half, `{id}.{box.name} runs past the gun's ends`)
				end
			end
		end,
		["a box reaches the muzzle end"] = function()
			for id, model in GunModels do
				local front = math.huge
				for _, box in model.boxes do
					front = math.min(front, box.pos.Z - box.size.Z / 2)
				end
				expect.truthy(math.abs(front + model.length / 2) < 0.05, `{id} stops short of its muzzle`)
			end
		end,
		["a grip sits under the hand"] = function()
			for _, g in guns() do
				-- The hand in handle space: (0, -0.3 height, 0.2 length). Plain numbers, so it runs without Vector3.
				local hx, hy, hz = 0, -0.3 * g.def.size.Y, 0.2 * g.def.size.Z
				local found = false
				for _, box in GunModels[g.id].boxes do
					local dx, dy, dz = box.pos.X - hx, box.pos.Y - hy, box.pos.Z - hz
					if box.name == "Grip" and math.sqrt(dx * dx + dy * dy + dz * dz) < 0.35 then
						found = true
					end
				end
				expect.truthy(found, `{g.id}: no Grip within 0.35 of the hand`)
			end
		end,
	}
end

return makeTests()
