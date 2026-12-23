--!strict
-- What a player looks like, pure: a skin color and one thing per kind, by Wardrobe key. "#123" is a Marketplace item
-- bought by its id (see LookService). It travels and is saved as plain fields; encode/decode make one string of it.

local HairColors = require("../Config/HairColors")
local Wardrobe = require("../Config/Wardrobe")

local Look = {}

Look.KINDS = { "Shirt", "Pants", "Hair", "Hat", "Face", "Glasses", "Beard", "Neck", "Shoulder", "Waist", "Back" }
Look.NAMES = {
	Shirt = "Tops",
	Pants = "Bottoms",
	Hair = "Hair",
	Hat = "Hats",
	Face = "Faces",
	Glasses = "Glasses",
	Beard = "Beards",
	Neck = "Neck",
	Shoulder = "Shoulder",
	Waist = "Belt",
	Back = "Back",
} :: { [string]: string }
Look.BARBER = { Hair = true, Beard = true, Face = true } :: { [string]: boolean }
Look.SKINS = {
	"#fff0e0", "#ffe0c4", "#f8d3ae", "#f3c9a0", "#e0ac7c", "#d49a6a", "#c68c5f",
	"#b07a50", "#a06c44", "#8c5c3a", "#7d5233", "#6b4429", "#5c3c28", "#432b1d",
}
Look.PRICE = 250
Look.CUSTOM_PRICE = 1000

export type Look = { [string]: string } -- "skin", "tint" (the color of hair and beard) and the kinds
export type Customs = { [string]: { k: string, n: string } }

-- Marketplace asset types that work on a blocky body, and where they go.
Look.ASSET_KIND = {
	[11] = "Shirt",
	[12] = "Pants",
	[18] = "Face",
	[8] = "Hat",
	[41] = "Hair",
	[42] = "Glasses",
	[43] = "Neck",
	[44] = "Shoulder",
	[45] = "Neck",
	[46] = "Back",
	[47] = "Waist",
} :: { [number]: string }

local catalog: { [string]: { Wardrobe.Item } } = {}
local everyday: { [string]: { Wardrobe.Item } } = {} -- the plain ones, for somebody made up at random
for _, kind in Look.KINDS do
	local all: { Wardrobe.Item } = {}
	local plain: { Wardrobe.Item } = {}
	for _, item in Wardrobe.byKind[kind] do
		if item.tag == nil and not HairColors.twins[item.key] then
			table.insert(all, item)
			if not item.more then
				table.insert(plain, item)
			end
		end
	end
	catalog[kind], everyday[kind] = all, plain
end

-- Everything the shops sell of a kind.
function Look.catalog(kind: string): { Wardrobe.Item }
	return catalog[kind] or {}
end

-- What a new player may pick from: all of it, uniforms aside.
function Look.isStarter(key: string): boolean
	local item = Wardrobe.byKey[key]
	return item ~= nil and item.tag == nil
end

function Look.customKey(id: number): string
	return `#{id}`
end

function Look.idOf(key: string): number?
	if string.sub(key, 1, 1) == "#" then
		return tonumber(string.sub(key, 2))
	end
	local item = Wardrobe.byKey[key]
	return if item then item.id else nil
end

function Look.kindOf(key: string, customs: Customs?): string?
	if string.sub(key, 1, 1) == "#" then
		local custom = customs and customs[key]
		return if custom then custom.k else nil
	end
	local item = Wardrobe.byKey[key]
	return if item then item.kind else nil
end

-- Only what fits: right kinds, allowed(key), a known skin. A face and a skin are always there.
function Look.clean(raw: any, allowed: (string) -> boolean, customs: Customs?): Look
	local look: Look = {}
	if type(raw) == "table" then
		for _, kind in Look.KINDS do
			local key = raw[kind]
			if type(key) == "string" and Look.kindOf(key, customs) == kind and allowed(key) then
				look[kind] = key
			end
		end
		if type(raw.skin) == "string" and table.find(Look.SKINS, raw.skin) then
			look.skin = raw.skin
		end
	end
	if type(raw) == "table" and (raw.tint == HairColors.OWN or table.find(HairColors.LIST, raw.tint)) then
		look.tint = raw.tint
	end
	look.tint = look.tint or HairColors.DEFAULT
	look.skin = look.skin or Look.SKINS[4]
	look.Face = look.Face or everyday.Face[1].key
	return look
end

function Look.encode(look: Look): string
	local out = { look.skin or "" }
	for _, kind in Look.KINDS do
		table.insert(out, look[kind] or "")
	end
	table.insert(out, look.tint or "")
	return table.concat(out, "|")
end

function Look.decode(text: string): Look?
	local parts = string.split(text, "|")
	if #parts ~= #Look.KINDS + 2 then
		return nil
	end
	local look: Look = {}
	look.skin = parts[1]
	for i, kind in Look.KINDS do
		if parts[i + 1] ~= "" then
			look[kind] = parts[i + 1]
		end
	end
	if parts[#parts] ~= "" then
		look.tint = parts[#parts]
	end
	return look
end

-- The skin color offered here that is closest to one from somewhere else.
function Look.skinLike(color: Color3): string
	local best, least = Look.SKINS[4], math.huge
	for _, hex in Look.SKINS do
		local c = Color3.fromHex(hex)
		local off = (c.R - color.R) ^ 2 + (c.G - color.G) ^ 2 + (c.B - color.B) ^ 2
		if off < least then
			best, least = hex, off
		end
	end
	return best
end

-- Somebody new, in everyday things.
function Look.random(rng: Random): Look
	local look: Look = { skin = Look.SKINS[rng:NextInteger(1, #Look.SKINS)] }
	look.tint = HairColors.NATURAL[rng:NextInteger(1, #HairColors.NATURAL)]
	for _, kind in { "Shirt", "Pants", "Hair", "Face" } do
		local list = everyday[kind]
		look[kind] = list[rng:NextInteger(1, #list)].key
	end
	return look
end

-- What somebody would describe: the clothes, not the head under a mask. worn: ids of the gear over them.
function Look.dress(look: Look, worn: string): string
	return `{look.Shirt or ""},{look.Pants or ""},{look.Hat or ""},{worn}`
end

return Look
