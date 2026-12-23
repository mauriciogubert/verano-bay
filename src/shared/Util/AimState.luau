--!strict
-- Client: where this player's gun points right now. WeaponController moves the barrel (a damped spring after the camera,
-- with sway and recoil) and writes it here every frame; AnimController turns the arms and the gun to it; the ring on the
-- screen and every bullet follow the same direction.

local AimState = {
	on = false, -- a gun that aims is out
	dir = Vector3.new(0, 0, -1), -- unit, world
	yaw = 0, -- radians, Roblox yaw
	pitch = 0,
}

return AimState
