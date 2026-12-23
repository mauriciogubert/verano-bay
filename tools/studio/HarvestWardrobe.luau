--!strict
-- HarvestWardrobe: turns a list of Roblox Marketplace items into what the game can put on anybody at once: clothing and
-- face textures in Config.Wardrobe, and hair, hats, glasses, beards and bags as parts in ReplicatedStorage.PedParts (W_<key>,
-- with the limb and the offset they are worn at). Run in Edit: require(clone).build(). LIST: kind, then "key id name" lines;
-- a "*" after the key marks long hair; "@tag" at the end keeps an item out of the player's creator.

local LIST: { [string]: string } = {
	Shirt = [[
whitetee 7243375356 White tee
bluetee 15440210019 Blue tee
navytee 217990118 Navy tee
yellowtee 3112481244 Yellow tee
greenpolo 107205264860977 Sage polo
limepolo 1902584956 Lime polo
clubpolo 112206486960338 Club polo
rugby 117951498226556 Rugby shirt
denim 398633584 Denim over white
plaidblue 398635081 Blue plaid
teal 144076436 Teal over grey
guitar 382538295 Guitar tee and jacket
jersey 382538059 Green jersey
moto 144076358 Motorcycle shirt
redhoodie 10645046610 Red hoodie
greyhoodie 8990493825 Grey zip hoodie
darkhoodie 12177019280 Charcoal hoodie
bluehoodie 15590835080 Blue hoodie
flannelred 17212804417 Red flannel
flannelbrown 89376551604472 Brown flannel
flannelgrey 78714973796689 Grey flannel
flannelrose 6031431845 Rose flannel
alohablue 18456643474 Lagoon shirt
alohasun 117598150568554 Sunset shirt
alohanavy 93569353809217 Midnight hibiscus
alohasky 110313013433743 Sky hibiscus
alohaorange 95074340633057 Orange hibiscus
alohared 15107909332 Red hibiscus
alohapink 8134692858 Pink hibiscus
alohagreen 102508999734655 Jungle shirt
suitblack 11406984382 Black suit, grey tie
suitcharcoal 12140853959 Charcoal suit
suitred 12672658454 Black suit, red tie
suitwine 10349385114 Wine suit
suitslate 102146126697065 Slate suit
tuxedo 5074416136 Tuxedo
whitetux 4456774330 White dinner jacket
crimsontux 13430811507 Crimson dinner jacket
trench 127682605114542 Black trench coat
camel 9181654363 Camel coat
leather 6129656548 Black leather jacket
aviator 108651489653591 Aviator jacket
leatheropen 105392204980644 Open leather jacket
varsityred 8773997722 Red varsity
varsityblack 10157370124 Black varsity
varsityblue 8205165092 Blue varsity
varsitygreen 6831157385 Green varsity
stripes 10095878000 Striped tee
stripesred 128942977959337 Red striped knit
sailor 114472848761133 Sailor knit
stripesblue 126169767090138 Blue striped tee
sweaterpink 6217074755 Pink sweater
sweaterrose 13538113464 Rose sweater
sweaterstripe 12192497197 Candy stripe sweater
blouse 132475235303168 White blouse
blousesoft 8150802391 Soft blouse
sundress 4961042268 Yellow summer top
summerblue 12959260788 Blue summer top
floralblue 10491610976 Blue floral top
floralpink 9792556086 Pink floral top
tracknavy 11921837983 Navy track top
trackblack 15147117624 Black track top
trackwhite 6361616370 White track top
tank 108708052429703 Black tank top
hivis 15354198200 Orange hi-vis @work
hivislime 5793795351 Lime hi-vis @work
hivisyellow 8796671198 Yellow hi-vis @work
hivisgrey 5255662554 Orange hi-vis, grey @work
guardgrey 14908517527 Grey guard shirt @guard
guardblue 137997173551797 Blue guard shirt @guard
guardwhite 6269703448 White guard shirt @guard
medic 125515192523812 Medic shirt @medic
inmate 14930082128 Inmate shirt @inmate
inmatelong 3173367926 Inmate overshirt @inmate
swat 10778519224 Tactical shirt @police
officer 97427127743854 Officer shirt @police
sergeant 15243935994 Sergeant shirt @police
chef 1639018767 Chef jacket @cook
chefred 7176360242 Chef jacket, red scarf @cook
cook 105820052866948 Cook jacket @cook
]],
	Pants = [[
jeans 7527076277 Blue jeans
jeansdark 15682016005 Dark jeans
indigo 15987813879 Indigo jeans
jeansblack 118046284915656 Black jeans
jeansworn 732307318 Worn jeans
jeanslight 75628334045941 Light jeans
jeansmid 125613357615715 Straight jeans
jeansclassic 129458426 Classic jeans
jeanswhiteshoe 398633812 Black jeans, white shoes
slacks 138627474864249 Black slacks
slacksgrey 10073471916 Charcoal slacks
khaki 5280612505 Khakis
tan 126990641028086 Tan trousers
beige 11995095258 Beige trousers
sand 12738400740 Sand trousers
sweats 108427714819854 Light sweatpants
sweatsdark 94986987191966 Grey sweatpants
joggers 137244438977377 Joggers
cargo 136386908997379 Brown cargos
cargosand 10342342178 Sand cargos
cargoblack 12802089147 Black cargos
cargogreen 9561627040 Green cargos
whitepants 122896128620415 White trousers
whitejeans 6220105450 White jeans
track 7962477050 Track pants
trackstripe 6823917208 Striped track pants
shortsnavy 124776138615892 Navy shorts
shortsfloral 3376149272 Hibiscus shorts
shortskhaki 5074683081 Khaki shorts
shortsblue 78350238502207 Blue swim shorts
shortslime 5401910166 Lime swim shorts
shortspink 3632451993 Pink striped shorts
shortscream 76548941001671 Cream shorts
shortsdenim 382537950 Denim shorts
skirtdenim 8164882178 Denim skirt
skirtdark 14477523104 Dark denim skirt
skirtlight 5973226373 Light denim skirt
skirtblack 15161686305 Black skirt, tights
skirtpleat 9038960259 Black pleated skirt
skirtpink 10003222901 Pink skirt
leggings 8723366146 Black leggings
leggingsgrey 120820137199331 Grey leggings
inmatepants 4266378773 Inmate trousers @inmate
swatpants 16433053071 Tactical trousers @police
officerpants 17139604560 Officer trousers @police
]],
	Face = [[
smile 144075659 Smile
chill 7074764 Chill
checkit 7074786 Check it
man 86487700 Man
woman 86487766 Woman
silly 7699174 Silly fun
err 20418658 Err
shiny 20722130 Shiny teeth
freckles 12145366 Freckles
knowitall 26424808 Know-it-all
gotime 7506141 Go time
glee 7074729 Glee
colon3 15432080 Cat smile
squiggle 25166274 Squiggle
joyous 28999228 Joyous
joyful 209995366 Joyful
friendly 616381207 Friendly
holdit 2222771916 Worried
tango 16101765 Tango
whistle 22877700 Whistle
sergeantface 141728899 Drill sergeant
shocked 2620506085 Shocked
roar 406001167 Furious
dizzy 10907551 Dizzy
frown 21635583 Frown
smirk 31117267 Smirk
]],
	Hair = [[
straightblonde* 376526888 Straight blonde
braidsblonde* 9244148336 Blonde braids
braidsblack* 7193454569 Black braids
braidsred* 7193455510 Red braids
braidsbrown* 9244150641 Brown braids
cinnamon* 13745548 Cinnamon
ponyblack* 376527350 Black side pony
actionblack* 1708329071 Black ponytail
actionblonde* 398673196 Blonde ponytail
actionbrown* 2042026822 Brunette ponytail
bunblack* 80922251 Messy black bun
bunblonde* 77800073 Messy blonde bun
bunauburn* 81688919 Messy auburn bun
longbrown* 12819292 Long brown
longblack* 12819326 Long black
straightblack* 1772372988 Straight black
straightred* 3814481268 Straight red
tailblack* 7193442167 High black tail
tailblonde* 9244095135 High blonde tail
tailred* 7193444640 High red tail
wavybrown* 7193448258 Wavy brown
wavyblack* 9244111257 Wavy black
wavyblonde* 7193445686 Wavy blonde
sleekblack* 6993754725 Sleek black
sleekbrown* 7193449810 Sleek brown
sleekblonde* 7193448988 Sleek blonde
pinkpony* 451220849 Pink ponytail
charmer 376548738 Brown charmer
spikyblonde 376524487 Spiky blonde
pal 63690008 Pal
messy 26658141 Messy brown
manga 398672920 Black manga
afroblack 7193450455 Black afro
afrored 9244131570 Red afro
afrobrown 7193451306 Brown afro
afroblonde 9244125859 Blonde afro
shortblack 9243992729 Short black
shortbrown 6993758617 Short brown
shortblonde 9243987340 Short blonde
shortred 9243995099 Short red
curlsblack 7193452166 Black curls
curlsred 9244145658 Red curls
curlsbrown 9244137452 Brown curls
curlsblonde 9244134513 Blonde curls
fringeblack 7193401217 Black fringe
fringebrown 9243976603 Brown fringe
fringered 9243983205 Red fringe
fringeblonde 7193397693 Blonde fringe
spikes 17877340 Brown spikes
spikesblack 16630147 Black spikes
mohawk 451221329 Blue mohawk
fade 3814474927 Fade
cornrows 9174355709 Cornrows
]],
	Hat = [[
cap 3210191970 Black cap
capstripe 96678397 Striped cap
capleather 45178010 Leather cap
beanie 80275296 Knit beanie
beanieblue 105332493 Bobble beanie
beaniegrey 243773374 Grey beanie
straw 915184016 Straw boater
sunhat 207158390 Sun hat
beachhat 1743923820 Beach hat
cowboy 1029597 Cowboy hat
bucket 365630769 Bucket hat
flatcap 60662813 Tartan flat cap
bowler 83013093 Bowler
fedora 125862113 Banded hat
headphones 125377946 Headphones
headphonesblack 10467314620 Black headphones
racer 6379764 Racing helmet
hardhat 11844853 Hard hat @work
chefhat 12314404 Chef's hat @cook
policecap 1081392 Police cap @police
riothelmet 16469532 Riot helmet @police
swathelmet 253153774 Tactical helmet @police
armyhelmet 100426046 Combat helmet @police
]],
	Glasses = [[
nerd 11884330 Round glasses
catseye 121390054 Red cat-eyes
thick 62690529 Black frames
john 12520031 Round sunset shades
shades 42847660 Brown shades
sport 51245241 Sport shades
retro 89625761 Retro shades
goldshades 343584680 Gold shades
angular 6803412842 Angular shades
purpleshades 52452708 Purple shades
]],
	Beard = [[
beard 158066137 Brown beard
beardblonde 323418594 Blonde beard
beardgrey 461493477 Long grey beard
]],
	Back = [[
hiker 904510013 Hiking backpack
canvas 1744222336 Canvas backpack
upcycled 3064211753 Patchwork backpack
guitarback 417455866 Guitar
]],
}
local FIELD: { [string]: string } = { Hair = "HairAccessory", Hat = "HatAccessory", Glasses = "FaceAccessory", Beard = "FaceAccessory", Back = "BackAccessory" }

local Harvest = {}

function Harvest.build(): string
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local store = ReplicatedStorage:FindFirstChild("PedParts") :: Instance
	local rows: { { [string]: any } } = {}
	for _, kind in { "Shirt", "Pants", "Face", "Hair", "Hat", "Glasses", "Beard", "Back" } do
		for line in string.gmatch(LIST[kind], "[^\n]+") do
			local key, long, id, rest = string.match(line, "^(%w+)(%*?) (%d+) (.+)$")
			local name, tag = string.match(rest :: string, "^(.-) ?@(%w+)$")
			table.insert(rows, { kind = kind, key = key, long = long == "*", id = tonumber(id), name = name or rest, tag = tag })
		end
	end
	local busy, failed = 0, {}
	for _, row in rows do
		while busy >= 10 do
			task.wait()
		end
		busy += 1
		task.spawn(function()
			local ok, why = pcall(function()
				local desc = Instance.new("HumanoidDescription")
				local field = FIELD[row.kind]
				if field then
					(desc :: any)[field] = tostring(row.id)
				else
					(desc :: any)[row.kind] = row.id
				end
				local rig = (Players :: any):CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R6)
				if row.kind == "Shirt" then
					row.template = rig:FindFirstChildOfClass("Shirt").ShirtTemplate
				elseif row.kind == "Pants" then
					row.template = rig:FindFirstChildOfClass("Pants").PantsTemplate
				elseif row.kind == "Face" then
					row.template = rig.Head:FindFirstChildOfClass("Decal").Texture
				else
					local accessory = rig:FindFirstChildOfClass("Accessory")
					local limb: BasePart = rig.Head
					local at: CFrame
					if accessory == nil then
						-- Newer hair is layered clothing made for smaller heads: R6 does not wear it by itself, so it is scaled here.
						row.layered = true
						accessory = game:GetService("AssetService"):LoadAssetAsync(row.id):FindFirstChildWhichIsA("Accessory", true)
						local hair = (accessory :: any).Handle :: MeshPart
						local wide = if row.long then Vector3.new(2.5, 2.15, 2.25) else Vector3.new(2.42, 2.15, 2.1)
						local tail = string.sub(row.key, 1, 4) == "tail"
						hair.Size *= wide
						at = CFrame.new(0, 0.8 - hair.Size.Y / 2, if tail then 0.3 else 0.07)
					else
						local weld = (accessory :: any).Handle:FindFirstChildWhichIsA("Weld") :: Weld
						local part0 = weld.Part0 == accessory.Handle
						limb = (if part0 then weld.Part1 else weld.Part0) :: BasePart
						at = if part0 then weld.C1 * weld.C0:Inverse() else weld.C0 * weld.C1:Inverse()
					end
					local handle = (accessory :: any).Handle :: BasePart
					local part = handle:Clone()
					-- A plain texture draws faster than a SurfaceAppearance, and nobody gets close enough to miss the shine.
					local coat = part:FindFirstChildOfClass("SurfaceAppearance")
					if coat then
						(part :: any).TextureID = coat.ColorMap
					end
					for _, child in part:GetChildren() do
						if not child:IsA("SpecialMesh") then
							child:Destroy()
						end
					end
					part.Name = `W_{row.key}`
					part.CanCollide, part.CanQuery, part.CanTouch, part.Massless, part.Anchored = false, false, false, true, false
					part.CFrame = CFrame.new()
					part:SetAttribute("Limb", limb.Name)
					part:SetAttribute("At", at)
					local old = store:FindFirstChild(part.Name)
					if old then
						old:Destroy()
					end
					part.Parent = store
				end
				rig:Destroy()
			end)
			if not ok then
				row.failed = true
				table.insert(failed, `{row.key}: {string.sub(tostring(why), 1, 90)}`)
			end
			busy -= 1
		end)
	end
	while busy > 0 do
		task.wait()
	end
	local out = {
		"--!strict",
		"-- Clothes, faces, hair and accessories from the Roblox Marketplace. Written by ServerStorage.Tools.HarvestWardrobe:",
		"-- change the list there and run it again. id is the Marketplace item (what a player's avatar is dressed with); template",
		"-- the texture for Shirt, Pants and Face; the rest are parts named W_<key> in ReplicatedStorage.PedParts.",
		"-- tag: a uniform, not offered to players.",
		"",
		"export type Item = { key: string, kind: string, id: number, name: string, template: string?, long: boolean?, layered: boolean?, tag: string? }",
		"",
		"local Wardrobe = {}",
		"",
		"Wardrobe.list = {",
	}
	for _, row in rows do
		if not row.failed then
			local extra = if row.template then `, template = "{row.template}"` else ""
			extra ..= if row.long then ", long = true" else ""
			extra ..= if row.layered then ", layered = true" else ""
			extra ..= if row.tag then `, tag = "{row.tag}"` else ""
			table.insert(out, `	\{ key = "{row.key}", kind = "{row.kind}", id = {row.id}, name = "{row.name}"{extra} },`)
		end
	end
	table.insert(out, [[
} :: { Item }

Wardrobe.byKey = {} :: { [string]: Item }
Wardrobe.byKind = {} :: { [string]: { Item } }
for _, item in Wardrobe.list do
	Wardrobe.byKey[item.key] = item
	Wardrobe.byKind[item.kind] = Wardrobe.byKind[item.kind] or {}
	table.insert(Wardrobe.byKind[item.kind], item)
end

return Wardrobe
]])
	local config = (ReplicatedStorage :: any).Shared.Config
	local module = config:FindFirstChild("Wardrobe") or Instance.new("ModuleScript")
	module.Name = "Wardrobe"
	module.Source = table.concat(out, "\n")
	module.Parent = config
	return `{#rows} items, {#failed} failed\n{table.concat(failed, "\n")}`
end

return Harvest
