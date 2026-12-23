--!strict
-- What a weapon or an item does, written into the store window's right side.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local Kit = require(script.Parent.Parent.Phone.Kit)
local Panel = require(script.Parent.Panel)

local ItemInfo = {}

function ItemInfo.weapon(def: Weapons.WeaponDef)
	Panel.text(Items.list[def.id].lines[1], 15, Kit.SOFT)
	Panel.skip(4)
	local hit = def.damage * def.pellets
	if def.stun then
		Panel.text("Stuns whoever it hits", 15)
		return
	end
	Panel.bar("Damage", hit / 130, tostring(hit))
	if def.class ~= "grenade" and def.rocket == nil then
		Panel.bar("Fire rate", def.rpm / 1100, tostring(def.rpm))
		Panel.bar("Range", def.range / 900, tostring(def.range))
		Panel.bar("Magazine", def.mag / 100, tostring(def.mag))
		Panel.bar("Control", 1 - def.recoilDeg / 6, `{math.max(5, math.floor((1 - def.recoilDeg / 6) * 100))}%`)
	end
end

function ItemInfo.item(def: Items.ItemDef)
	local guards = def.effect and def.effect.guards
	for _, line in def.lines do
		if guards == nil or not string.find(line, " armor ", 1, true) then
			Panel.text(line, 16, Kit.SOFT)
		end
	end
	if guards then
		Panel.skip(4)
		for _, region in { "Head", "Chest", "Arms", "Legs" } do
			if guards[region] then
				Panel.bar(region, guards[region] / 140, `+{guards[region]}`)
			end
		end
	end
end

return ItemInfo
