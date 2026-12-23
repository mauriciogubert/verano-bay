--!strict
-- WardrobeController: every window about what the player looks like, on the store window (Store.Panel).
--   "Closet"   everything they own to wear, clothes and armor (safehouses, stores)
--   "Barber"   hair, beards and faces for sale          "Clothes"  everything else to wear for sale
--   the creator, once, for a new player (attribute NeedsLook): the whole catalog, whatever their own Roblox avatar wears,
--   any Marketplace item by its id, all free, and no way out but through it
-- Hair and beards share one color, picked under the doll (free wherever hair can be changed); their pictures wear it too.
-- Things are shown as pictures, without a word. The line at the bottom takes a Marketplace id, in the creator and in stores.
-- The doll on the right tries on whatever is tapped. Things the player owns go on for real at once (LookWear).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Art = require(Shared.Config.Art)
local HairColors = require(Shared.Config.HairColors)
local Items = require(Shared.Config.Items)
local Inventory = require(Shared.Logic.Inventory)
local Look = require(Shared.Logic.Look)
local InventoryStore = require(Shared.Util.InventoryStore)
local Mannequin = require(Shared.Util.Mannequin)
local Outfit = require(Shared.Util.Outfit)
local WornGear = require(Shared.Util.WornGear)
local Net = require(Shared.Net.Net)
local Kit = require(script.Parent.Parent.Phone.Kit)
local Counters = require(script.Parent.Parent.Store.Counters)
local ItemInfo = require(script.Parent.Parent.Store.ItemInfo)
local Panel = require(script.Parent.Parent.Store.Panel)

local DOLL_HEIGHT = 396
local ID_LINE = 62
-- The part of Roblox's picture of a shirt or trousers that matters: the rest is a grey dummy.
local CROPS: { [string]: Rect } = { Shirt = Rect.new(24, 18, 126, 120), Pants = Rect.new(28, 52, 122, 146) }
local GEAR: { { slot: string, name: string, item: string } } = {
	{ slot = "head", name = "Helmets", item = "helmet1" },
	{ slot = "face", name = "Masks", item = "mask1" },
	{ slot = "chest", name = "Vests", item = "vest1" },
	{ slot = "arms", name = "Arm guards", item = "arms1" },
	{ slot = "legs", name = "Leg guards", item = "legs1" },
	{ slot = "hands", name = "Gloves", item = "gloves1" },
	{ slot = "feet", name = "Boots", item = "shoes1" },
}
local SORTS = {
	Closet = {
		title = "CLOSET",
		icon = Art.icons.shirt,
		accent = Color3.fromRGB(255, 196, 110),
		kinds = { "Shirt", "Pants", "Hat", "Hair", "Face", "Glasses", "Beard", "Neck", "Shoulder", "Waist", "Back" },
	},
	Barber = {
		title = "CUT ABOVE",
		icon = Art.icons.scissors,
		accent = Color3.fromRGB(255, 120, 110),
		kinds = { "Hair", "Beard", "Face" },
	},
	Clothes = {
		title = "THREADLINE",
		icon = Art.icons.shirt,
		accent = Color3.fromRGB(255, 130, 200),
		kinds = { "Shirt", "Pants", "Hat", "Glasses", "Neck", "Shoulder", "Waist", "Back" },
	},
	Creator = {
		title = "WHO ARE YOU?",
		icon = Art.icons.shirt,
		accent = Color3.fromRGB(120, 220, 255),
		kinds = { "Face", "Hair", "Beard", "Shirt", "Pants", "Hat", "Glasses", "Neck", "Shoulder", "Waist", "Back" },
	},
} :: { [string]: { title: string, icon: any, accent: Color3, kinds: { string } } }

local WardrobeController = {}

local player = Players.LocalPlayer
local saved: Look.Look = {} -- as the server has it
local clothes: { [string]: boolean } = {}
local customs: Look.Customs = {}
local draft: Look.Look = {} -- on the doll
local mode = "Closet"
local chosen: string? = nil -- a look key or a gear item id
local chosenKind: string? = nil
local ask = "" -- the id typed in
local problem: string? = nil -- why it can't be worn
local looking = false
local finds: { { id: number, kind: string } } = {} -- looked up by id since the window opened
local own: { items: { { id: number, k: string } }, skipped: number, skin: string? }? = nil -- what their avatar wears
local idButton: TextButton? = nil
local idNote: TextLabel? = nil
local doll: Mannequin.Doll? = nil
local dollBox: Frame
local turned = 0
local dragging: Vector2? = nil

local cuts: { [BasePart]: string } = {} -- the hair in the pictures, by key

local lookUp: () -> ()

local function selling(): boolean
	return mode == "Barber" or mode == "Clothes"
end

local function worn(): { [string]: string }
	local out = {}
	for _, slot in Inventory.WORN do
		local stack = InventoryStore.model[slot]
		if stack and Items.list[stack.id].kind == "gear" then
			out[slot] = stack.id
		end
	end
	return out
end

-- The doll --------------------------------------------------------------------------------------------------------------

local function dressDoll()
	local model = doll and doll.model
	if model == nil then
		return
	end
	Outfit.wear(model, draft :: any)
	-- Faces are easier to pick without a helmet in the way.
	WornGear.apply(model, if mode == "Closet" then worn() else {})
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == (doll :: Mannequin.Doll).root
		end
	end
end

local function buildDoll()
	dollBox = Kit.frame(Panel.detail, UDim2.new(), UDim2.new(1, 0, 0, DOLL_HEIGHT), Kit.CARD, 12)
	dollBox.Name = "Doll"
	dollBox.ClipsDescendants = true
	dollBox.Active = true
	dollBox:SetAttribute("Keep", true)
	local d = Mannequin.new(dollBox)
	doll = d
	local camera = d.view.CurrentCamera
	if camera then -- a little farther off than usual: room for tall hair and hats
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.25, -14.6), Vector3.new(0, 0.25, 0))
	end
	local character = player.Character
	if character then
		Mannequin.show(d, character)
	end
	dressDoll()
	turned = 0
	dollBox.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
end

local function dropDoll()
	if doll then
		Mannequin.clear(doll)
		doll = nil
		dollBox:Destroy()
	end
	dragging = nil
end

-- A crossed-out circle: nothing.
local function nothing(holder: Frame)
	local ring = Kit.frame(holder, UDim2.new(0.5, -28, 0.5, -28), UDim2.fromOffset(56, 56))
	Kit.round(ring, 30)
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = Kit.SOFT, 5
	stroke.Parent = ring
	local bar = Kit.frame(ring, UDim2.new(0.5, -28, 0.5, -2), UDim2.fromOffset(56, 5), Kit.SOFT)
	bar.Rotation = -45
end

-- Choosing --------------------------------------------------------------------------------------------------------------

local function send()
	Net.fireServer("LookWear", Look.encode(draft))
end

-- Puts a key on the doll, and on the player when it is theirs.
local function try(kind: string, key: string?)
	draft = if mode == "Creator" then draft else table.clone(saved)
	draft[kind] = key :: any
	chosen, chosenKind = key, kind
	dressDoll()
	if mode ~= "Creator" and (key == nil or clothes[key]) then
		saved = table.clone(draft)
		send()
	end
	Panel.refresh()
end

-- A head with that hair or beard on, in the color picked.
local function drawCut(holder: Frame, key: string)
	local part = Outfit.piece(key, draft.tint)
	if part == nil then
		return
	end
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient, view.LightColor = Color3.fromRGB(150, 150, 158), Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(0.6, -0.8, 1)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	camera.CFrame = CFrame.lookAt(Vector3.new(-4.6, 1.1, -9.2), Vector3.new(0, -0.2, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	local head = Instance.new("Part")
	head.Size = Vector3.new(2, 1, 1)
	head.Color = Color3.fromRGB(214, 178, 148)
	head.Material = Enum.Material.SmoothPlastic
	head.CFrame = CFrame.new()
	local shape = Instance.new("SpecialMesh")
	shape.MeshType = Enum.MeshType.Head
	shape.Scale = Vector3.one * 1.25
	shape.Parent = head
	head.Parent = view
	part.CFrame = part:GetAttribute("At") :: any
	part.Parent = view
	view.Parent = holder
	cuts[part] = key
	part.Destroying:Once(function()
		cuts[part] = nil
	end)
end

-- One thing to wear, as a picture. A dot: it is theirs.
local function lookCard(kind: string, key: string, id: number?): Panel.Card
	return {
		id = key,
		name = "",
		note = "",
		plain = true,
		thumb = id,
		late = if (kind == "Hair" or kind == "Beard") and Outfit.has(key)
			then function(holder: Frame)
				drawCut(holder, key)
			end
			else nil,
		crop = CROPS[kind],
		tag = if selling() and clothes[key] then "" else nil,
		on = draft[kind] == key,
		tap = function()
			try(kind, key)
		end,
	} :: Panel.Card
end

local function lookCards(kind: string): { Panel.Card }
	local cards: { Panel.Card } = {}
	if kind ~= "Face" then
		table.insert(cards, {
			id = `{kind}_none`,
			name = "",
			note = "",
			plain = true,
			draw = nothing,
			on = draft[kind] == nil,
			tap = function()
				try(kind, nil)
			end,
		} :: Panel.Card)
	end
	-- What they brought themselves comes first.
	local seen: { [string]: boolean } = {}
	local function add(key: string, id: number?)
		if not seen[key] then
			seen[key] = true
			table.insert(cards, lookCard(kind, key, id))
		end
	end
	for _, find in finds do
		if find.kind == kind and mode ~= "Closet" then
			add(Look.customKey(find.id), find.id)
		end
	end
	if mode == "Creator" then
		for _, item in if own then own.items else {} do
			if item.k == kind then
				add(Look.customKey(item.id), item.id)
			end
		end
	else
		for key, custom in customs do
			if custom.k == kind then
				add(key, Look.idOf(key))
			end
		end
	end
	for _, item in Look.catalog(kind) do
		if mode ~= "Closet" or clothes[item.key] then
			add(item.key, item.id)
		end
	end
	return cards
end

-- The hair colors, in two rows under the doll.
local function dye(tint: string)
	draft.tint = tint
	if mode ~= "Creator" then
		saved.tint = tint
		Net.fireServer("LookWear", Look.encode(saved))
	end
	for part, key in cuts do
		if not (tint == HairColors.OWN and string.sub(key, 1, 1) == "#") then
			Outfit.dye(part, if tint == HairColors.OWN then HairColors.DEFAULT else tint)
		end
	end
	dressDoll()
	Panel.refresh()
end

local function drawColors()
	local list: { string } = table.clone(HairColors.LIST)
	if string.sub(draft.Hair or "", 1, 1) == "#" or string.sub(draft.Beard or "", 1, 1) == "#" then
		table.insert(list, 1, HairColors.OWN)
	end
	local box = Kit.frame(Panel.detail, UDim2.fromOffset(2, DOLL_HEIGHT + 10), UDim2.fromOffset(294, 62))
	box.Name = "HairColors"
	for i, tint in list do
		local mixed = tint == HairColors.OWN
		local b = Instance.new("TextButton")
		b.Name = `Tint_{i}`
		b.Text = ""
		b.BackgroundColor3 = if mixed then Kit.WHITE else Color3.fromHex(tint)
		b.Position = UDim2.fromOffset((i - 1) % 9 * 33, (i - 1) // 9 * 33)
		b.Size = UDim2.fromOffset(27, 27)
		Kit.round(b, 14)
		if mixed then -- as it came: many colors
			local mix = Instance.new("UIGradient")
			mix.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 220, 90)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 150, 255)),
			})
			mix.Rotation = 45
			mix.Parent = b
		end
		local on = (draft.tint or HairColors.DEFAULT) == tint
		Panel.stroke(b, if on then Kit.WHITE else Kit.LINE, if on then 3 else 1.5)
		b.Activated:Connect(function()
			dye(tint)
		end)
		b.Parent = box
	end
	Panel.skip(70)
end

-- What the player's own avatar wears. A second tap takes it off again.
local function ownCards(): { Panel.Card }
	local cards: { Panel.Card } = {}
	for _, item in if own then own.items else {} do
		local key = Look.customKey(item.id)
		local card = lookCard(item.k, key, item.id)
		card.id = "own" .. key
		card.tap = function()
			try(item.k, if draft[item.k] == key and item.k ~= "Face" then nil else key)
		end
		table.insert(cards, card)
	end
	return cards
end

local function gearCards(slot: string): { Panel.Card }
	local cards: { Panel.Card } = {}
	for _, id in Items.gear do
		local def = Items.list[id]
		if def.slot == slot and InventoryStore.has(id) then
			local at = Inventory.find(InventoryStore.model, id) :: string
			local on = Inventory.kindOf(at) == "worn"
			table.insert(cards, {
				id = id,
				name = "",
				note = "",
				plain = true,
				item = id,
				on = on,
				tap = function()
					chosen = id
					-- Off if it is on, on if it is not; what was there goes to the stash.
					InventoryStore.move(at, "q", 0)
					dressDoll()
					Panel.refresh()
				end,
			} :: Panel.Card)
		end
	end
	return cards
end

local function skinCards(): { Panel.Card }
	local cards: { Panel.Card } = {}
	for i, hex in Look.SKINS do
		table.insert(cards, {
			id = `skin{i}`,
			name = "",
			note = "",
			plain = true,
			draw = function(holder: Frame)
				Kit.frame(holder, UDim2.new(0.5, -39, 0.5, -39), UDim2.fromOffset(78, 78), Color3.fromHex(hex), 39)
			end,
			on = draft.skin == hex,
			tap = function()
				draft.skin = hex
				dressDoll()
				Panel.refresh()
			end,
		} :: Panel.Card)
	end
	return cards
end

-- The line at the bottom: any classic shirt, pants, face, hair, hat or accessory by its id.
local function drawIdLine()
	local box = Instance.new("TextBox")
	box.Name = "ItemId"
	box.BackgroundColor3 = Kit.CARD
	box.BorderSizePixel = 0
	box.PlaceholderText = "Any Marketplace item id"
	box.PlaceholderColor3 = Kit.SOFT
	box.Text = ask
	box.TextColor3 = Kit.WHITE
	box.FontFace = Kit.BOLD
	box.TextSize = 18
	box.ClearTextOnFocus = false
	box.Position, box.Size = UDim2.fromOffset(3, 14), UDim2.fromOffset(250, 44)
	Kit.round(box, 10)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		-- The whole address of the item works too: its first number is the id.
		local digits = string.sub(string.match(box.Text, "%d+") or "", 1, 16)
		if digits ~= box.Text then
			box.Text = digits
		end
		ask = digits
	end)
	box.FocusLost:Connect(function(enter)
		if enter then
			lookUp()
		end
	end)
	box.Parent = Panel.footer
	local button = Kit.button(Panel.footer, "", Kit.CARD, function()
		lookUp()
	end, UDim2.fromOffset(118, 44), UDim2.fromOffset(261, 14))
	button.Name = "LookUp"
	button.TextSize = 17
	idButton = button
	idNote = Kit.text(Panel.footer, "", 14, { at = UDim2.fromOffset(392, 14), size = UDim2.fromOffset(200, 44), wrap = true })
end

local function paintIdLine()
	if idButton and idNote then
		idButton.Text = if looking then "Looking..." else "Try it on"
		idNote.Text = problem or if mode == "Creator" then "Free this once" else "$1,000 each"
		idNote.TextColor3 = if problem then Kit.RED else Kit.SOFT
	end
end

function lookUp()
	local id = tonumber(ask)
	if id and id >= 1 and not looking then
		looking, problem = true, nil
		Net.fireServer("LookFind", id)
		paintIdLine()
	end
end

local function fill(tab: string)
	Panel.clearDetail()
	Panel.skip(DOLL_HEIGHT + 10)
	paintIdLine()
	if tab == "Hair" or tab == "Beard" then
		drawColors()
	end
	local gear = Items.list[chosen or ""]
	if tab == "skin" then
		Panel.cards(skinCards())
	elseif tab == "own" then
		Panel.cards(ownCards())
		if own == nil then
			Panel.text("Looking at what your avatar wears...", 14, Kit.SOFT)
		elseif #own.items == 0 then
			Panel.text("Nothing your avatar wears fits here.", 14, Kit.SOFT)
		elseif own.skipped > 0 then
			Panel.text(
				`{if own.skipped == 1 then "1 more thing" else own.skipped .. " more things"} of yours can't be worn on a blocky body.`,
				14,
				Kit.SOFT
			)
		end
	elseif string.sub(tab, 1, 5) == "gear_" then
		local cards = gearCards(string.sub(tab, 6))
		Panel.cards(cards)
		if #cards == 0 then
			Panel.text("You have none. The gun store sells them.", 15, Kit.SOFT)
		elseif gear and gear.kind == "gear" then
			ItemInfo.item(gear)
		end
		return
	else
		Panel.cards(lookCards(tab))
	end
	if mode == "Creator" then
		Panel.action("Step into Verano", true, function()
			Net.fireServer("LookMake", Look.encode(draft))
		end)
		if tab == "own" and own and #own.items > 0 then
			Panel.action("Wear all of it", true, function()
				local put: { [string]: boolean } = {}
				for _, item in own.items do
					if not put[item.k] then -- one of a kind: the first
						put[item.k] = true
						draft[item.k] = Look.customKey(item.id)
					end
				end
				draft.skin = own.skin or draft.skin
				draft.tint = HairColors.OWN
				dressDoll()
				Panel.refresh()
			end, true)
		else
			Panel.action("Surprise me", true, function()
				draft = Look.random(Random.new())
				dressDoll()
				Panel.refresh()
			end, true)
		end
		return
	end
	-- What they are trying on: of this kind, or something looked up that has no page here.
	local key: string? = if chosenKind == tab or (chosen and string.sub(chosen, 1, 1) == "#") then chosen else nil
	if key and selling() and not clothes[key] then
		local cash = (player:GetAttribute("Cash") :: number?) or 0
		local id = if string.sub(key, 1, 1) == "#" then Look.idOf(key) else nil
		if id then
			Panel.action("Buy for $1,000", cash >= Look.CUSTOM_PRICE, function()
				Net.fireServer("LookBuyId", id)
			end)
		else
			Panel.action(`Buy for ${Look.PRICE}`, cash >= Look.PRICE, function()
				Net.fireServer("LookBuy", key)
			end)
		end
		Panel.action("Put mine back on", true, function()
			draft, chosen = table.clone(saved), nil
			dressDoll()
			Panel.refresh()
		end, true)
	end
end

local function open(kind: string)
	mode = kind
	chosen, chosenKind, problem, ask, looking = nil, nil, nil, "", false
	finds, idButton, idNote = {}, nil, nil
	local sort = SORTS[kind]
	draft = if kind == "Creator" then Look.random(Random.new()) else table.clone(saved)
	local tabs: { Panel.Tab } = {}
	if kind == "Creator" then
		table.insert(tabs, { id = "skin", name = "Skin" })
		table.insert(tabs, { id = "own", name = "My avatar" })
		own = nil
		Net.fireServer("LookMine")
	end
	for _, k in sort.kinds do
		table.insert(tabs, { id = k, name = Look.NAMES[k] })
	end
	if kind == "Closet" then
		for _, g in GEAR do
			table.insert(tabs, { id = `gear_{g.slot}`, name = g.name, item = g.item })
		end
	end
	Panel.open({
		title = sort.title,
		icon = sort.icon,
		accent = sort.accent,
		tabs = tabs,
		fill = fill,
		closed = dropDoll,
		stay = kind == "Creator",
		footer = if kind == "Closet" then 0 else ID_LINE,
	})
	if kind ~= "Closet" then
		drawIdLine()
	end
	buildDoll()
	Panel.refresh()
end

local function creator()
	if player:GetAttribute("NeedsLook") == true then
		if player.Character and player.Character:FindFirstChild("Torso") and not Panel.isOpen(SORTS.Creator.title) then
			open("Creator")
		end
	elseif Panel.isOpen(SORTS.Creator.title) then
		Panel.close()
	end
end

function WardrobeController:Start()
	Net.onClientEvent("LookSync", function(data: any)
		if type(data) ~= "table" then
			return
		end
		saved, clothes, customs = data.look or {}, data.clothes or {}, data.customs or {}
		if mode ~= "Creator" and doll then
			draft = table.clone(saved)
			-- Whatever they were trying on stays on.
			if chosen and chosenKind and not clothes[chosen] and Look.NAMES[chosenKind] then
				draft[chosenKind] = chosen
			end
			dressDoll()
			Panel.refresh()
		end
	end)
	Net.onClientEvent("LookFound", function(id: any, kind: any, text: any)
		looking = false
		if doll == nil or mode == "Closet" then
			return
		end
		problem = if kind then nil else tostring(text)
		if kind then
			local key = Look.customKey(id)
			-- It may take a moment to get here.
			local folder = ReplicatedStorage:FindFirstChild("CustomWear")
			local entry = folder and folder:WaitForChild(key, 5)
			if entry and entry:GetAttribute("Template") == "piece" then
				entry:WaitForChild("Piece", 5)
			end
			if doll == nil then
				return
			end
			table.insert(finds, 1, { id = id, kind = kind })
			try(kind, key)
			if table.find(SORTS[mode].kinds, kind) then
				Panel.pick(kind)
			end
		end
		Panel.refresh()
	end)
	Net.onClientEvent("LookOwn", function(found: any)
		if type(found) == "table" and mode == "Creator" then
			own = found
			Panel.refresh()
		end
	end)
	for _, kind in { "Closet", "Barber", "Clothes" } do
		Counters.on(kind, function()
			open(kind)
		end)
	end
	InventoryStore.changed:Connect(function()
		if doll and mode == "Closet" then
			dressDoll()
			Panel.refresh()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = nil
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
		then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			turned += (at.X - (dragging :: Vector2).X) * 0.012
			dragging = at
		end
	end)
	RunService.PreRender:Connect(function(dt)
		if doll and doll.root then
			if mode == "Creator" and dragging == nil then
				turned += dt * 0.25
			end
			(doll.root :: BasePart).CFrame = CFrame.Angles(0, turned, 0)
		end
	end)
	player:GetAttributeChangedSignal("NeedsLook"):Connect(creator)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Torso", 10)
		task.wait(0.5)
		creator()
	end)
	creator()
end

return WardrobeController
