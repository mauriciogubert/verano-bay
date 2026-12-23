--!strict
-- Written by ServerStorage.Tools.BuildCrowd; do not edit. groups: role|anim x y z yaw|...  walk: x y z links
local out = { groups = {} :: { string }, walk = {} :: { string } }
for _, child in script:GetChildren() do
	local list = if string.find(child.Name, "^Walk") then out.walk else out.groups
	for line in string.gmatch((require :: any)(child), "[^\n]+") do
		table.insert(list, line)
	end
end
return out
