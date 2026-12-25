--!strict
-- Client: where this player's gun points right now. WeaponController moves the barrel (a damped spring after the camera,
-- with sway and recoil) and writes it here every frame. AnimController turns the arms and the gun to it by `raised`; at
-- rest the gun is in its carry pose. The ring follows this direction, and so does a bullet once the gun is up; before
-- that a bullet goes from the muzzle to what the ring lies on.

local AimState = {
	on = false, -- a gun that aims is out
	dir = Vector3.new(0, 0, -1), -- unit, world
	yaw = 0, -- radians, Roblox yaw
	pitch = 0,
	raised = 0, -- written by AnimController: 0 the gun rests in its carry pose, 1 the arms hold it along the barrel
}

return AimState
