--!strict
-- Things from the inventory that are held in the hand and are no weapon: a Tool with the attribute ItemId. It exists only
-- while it is held.

local HandItems = {}

local function piece(
	tool: Tool,
	handle: BasePart,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	shape: Enum.PartType?
)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CFrame = handle.CFrame * at
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = handle, p
	weld.Parent = p
	p.Parent = tool
end

local BUILD: { [string]: (Tool, Part) -> () } = {
	bandage = function(tool, handle)
		local cloth, core, red =
			Color3.fromRGB(244, 239, 228), Color3.fromRGB(196, 186, 166), Color3.fromRGB(214, 48, 44)
		handle.Size = Vector3.new(0.75, 0.75, 0.75)
		handle.Transparency = 1
		piece(tool, handle, "Roll", Vector3.new(0.7, 0.72, 0.72), CFrame.new(), cloth, Enum.PartType.Cylinder)
		piece(tool, handle, "Core", Vector3.new(0.73, 0.24, 0.24), CFrame.new(), core, Enum.PartType.Cylinder)
		piece(
			tool,
			handle,
			"Tail",
			Vector3.new(0.68, 0.05, 0.7),
			CFrame.new(0, -0.35, -0.3) * CFrame.Angles(math.rad(-14), 0, 0),
			cloth
		)
		piece(tool, handle, "CrossA", Vector3.new(0.34, 0.04, 0.11), CFrame.new(0, 0.35, 0), red)
		piece(tool, handle, "CrossB", Vector3.new(0.11, 0.045, 0.34), CFrame.new(0, 0.35, 0), red)
		tool.Grip = CFrame.new(0, 0, 0.2)
	end,
}

function HandItems.has(id: string): boolean
	return BUILD[id] ~= nil
end

function HandItems.held(character: Model): string?
	local tool = character:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("ItemId") else nil
	return if type(id) == "string" then id else nil
end

-- Takes one out: whatever else was in the hand goes away first.
function HandItems.take(player: Player, id: string)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local backpack = player:FindFirstChildOfClass("Backpack")
	local build = BUILD[id]
	if character == nil or humanoid == nil or backpack == nil or build == nil or HandItems.held(character) == id then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = id
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool:SetAttribute("ItemId", id)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide, handle.CanQuery, handle.CanTouch, handle.Massless = false, false, false, true
	handle.Parent = tool
	build(tool, handle)
	tool.Parent = backpack
	humanoid:EquipTool(tool)
	tool.Unequipped:Once(function()
		task.defer(tool.Destroy, tool)
	end)
end

-- Puts it away.
function HandItems.drop(player: Player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character ~= nil and humanoid ~= nil and HandItems.held(character) ~= nil then
		humanoid:UnequipTools()
	end
end

return HandItems
