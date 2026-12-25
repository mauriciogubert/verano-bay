--!strict
-- Every uploaded image the game uses, in one place. All art is original (drawn for this game).

export type Icon = { image: string, offset: Vector2, size: Vector2 }

local Art = {}

local ATLAS = {
	"rbxassetid://79028402918951",
	"rbxassetid://81257907975928",
	"rbxassetid://138927136183624",
	"rbxassetid://131346644890809",
}
local NAMES = {
	"coffee pizza burger donut noodles sushi icecream bread fish shrimp tea cocktail wine beer apple carrot",
	"flower book record note shirt dress scissors needle gem watch crown hammer wrench tire car fuel",
	"gun shield target film popcorn game paw dumbbell nails washer robot eye plane key cross pill",
	"fire badge mail print camera kite lantern herb lotus anchor palm tern dice chip bolt wheel",
}

-- Shop and map icons, by name.
Art.icons = {} :: { [string]: Icon }
for sheet, names in NAMES do
	for i, name in string.split(names, " ") do
		Art.icons[name] = {
			image = ATLAS[sheet],
			offset = Vector2.new(((i - 1) % 4) * 256, ((i - 1) // 4) * 256),
			size = Vector2.new(256, 256),
		}
	end
end
Art.icons.mic = { image = "rbxassetid://75898099967955", offset = Vector2.zero, size = Vector2.zero }
Art.icons.bed = { image = "rbxassetid://89929608024373", offset = Vector2.zero, size = Vector2.zero }

-- Pixel-style item icons.
local ITEMS =
	"P9 RV6 MX R12 K7 SR1 FRAG STUN fist medkit bar soda plate helmet1 helmet2 vest1 vest2 gloves1 gloves2 shoes1 shoes2 mask1 mask2 bag1 bag2 bag3 lock chest"
Art.items = {} :: { [string]: Icon }
for i, name in string.split(ITEMS, " ") do
	Art.items[name] = {
		image = "rbxassetid://104195036058015",
		offset = Vector2.new(((i - 1) % 6) * 168 + 6, ((i - 1) // 6) * 168 + 6),
		size = Vector2.new(156, 156),
	}
end

Art.items.bandage = { image = "rbxassetid://104981042768142", offset = Vector2.new(6, 6), size = Vector2.new(156, 156) }

Art.wheel = {
	fill = "rbxassetid://117998595838928",
	rim = "rbxassetid://139122355438095",
	line = "rbxassetid://129478757879306",
	arc = "rbxassetid://72473322767472",
}
Art.vignette = "rbxassetid://100608779526500"
Art.glow = "rbxassetid://113531669374296"
Art.ringThin = "rbxassetid://108950602076546"
Art.ringThick = "rbxassetid://112807329267919"

Art.shirts = {
	tee = "rbxassetid://122113126582336",
	hoodie = "rbxassetid://75824161424555",
	suit = "rbxassetid://84325246688218",
	flannel = "rbxassetid://100174540269452",
	aloha = "rbxassetid://71741744179141",
	leather = "rbxassetid://71437937344384",
	hivis = "rbxassetid://103753166518331",
	apron = "rbxassetid://119923527912453",
	polo = "rbxassetid://94741422417066",
	sailor = "rbxassetid://127356570640763",
	varsity = "rbxassetid://91584592799487",
	floral = "rbxassetid://99776235268627",
	tank = "rbxassetid://81300579054700",
	guard = "rbxassetid://84300735595380",
}
Art.pants = {
	jeans = "rbxassetid://126970536788307",
	slacks = "rbxassetid://102061675504614",
	khaki = "rbxassetid://107700645032945",
	shorts = "rbxassetid://105781241269047",
	skirt = "rbxassetid://103099376356141",
	joggers = "rbxassetid://131272998748068",
	cargo = "rbxassetid://99690697219208",
	track = "rbxassetid://80303298162177",
}
Art.faces = {
	smile = "rbxassetid://138183428203389",
	calm = "rbxassetid://116744672465692",
	grin = "rbxassetid://110283733874367",
	lashes = "rbxassetid://107584580533399",
	glasses = "rbxassetid://71705186068038",
	shades = "rbxassetid://129833034665045",
	beard = "rbxassetid://117546029938235",
}

-- Head-up display: the wanted star, 16 frames of fire behind it (4 x 4, drawn on the star's own centre), what the
-- police know about you, weapons side-on, the player's marker.
Art.star = "rbxassetid://116806118565983"
Art.starFlat = "rbxassetid://84544755527174" -- no outline, for tinting
Art.flames = "rbxassetid://132674094429828"
Art.me = "rbxassetid://87322219024411"
Art.wallpaper = "rbxassetid://86867675540761"

local function sheet(image: string, names: string, columns: number, w: number, h: number): { [string]: Icon }
	local out = {}
	for i, name in string.split(names, " ") do
		out[name] = {
			image = image,
			offset = Vector2.new(((i - 1) % columns) * w, ((i - 1) // columns) * h),
			size = Vector2.new(w, h),
		}
	end
	return out
end
Art.known = sheet("rbxassetid://77218160509188", "seen clothes face car", 2, 256, 256)
Art.guns = sheet("rbxassetid://138850656411726", "P9 RV6 MX R12 K7 SR1 FRAG STUN", 2, 512, 256)
Art.blips = sheet(
	"rbxassetid://81983224979803",
	"store safehouse gunshop hospital jewelry bank watches casino airport exotic train garage bike dealer police atm",
	4,
	256,
	256
)
Art.blips.army = Art.blips.police
Art.blips.mods = Art.blips.garage
Art.blips.buyer = Art.blips.garage
-- Phone apps and contacts.
Art.apps = sheet(
	"rbxassetid://101689722867858",
	"messages contacts scanner bank ride delivery property police cloner jobs crew team settings taxi mechanic handler",
	4,
	256,
	256
)

for name, icon in
	sheet("rbxassetid://131658274084597", "maps garage passive reminders clothes call hangup armory", 4, 256, 256)
do
	Art.apps[name] = icon
end
Art.blips.clothes, Art.blips.barber, Art.blips.armory = Art.apps.clothes, Art.icons.scissors, Art.apps.armory
Art.pin = "rbxassetid://105060771201328" -- a map pin, white: tint it
Art.route = "rbxassetid://131294301245219" -- the ribbon of a route: across = its width, arrows point down the picture

-- The minimap: tiles of MAP.tile studs from (MAP.x, MAP.z). A missing tile is open sea.
Art.MAP = { x = -4900, z = -4700, tile = 2150 }
Art.mapTiles = {
	["0_0"] = "rbxassetid://116108012039141",
	["1_0"] = "rbxassetid://99212300455321",
	["2_0"] = "rbxassetid://123236652865632",
	["3_0"] = "rbxassetid://76861832915664",
	["4_0"] = "rbxassetid://124546871352583",
	["5_0"] = "rbxassetid://84471794078315",
	["0_1"] = "rbxassetid://129435356619802",
	["1_1"] = "rbxassetid://111986820708343",
	["2_1"] = "rbxassetid://132766390736448",
	["3_1"] = "rbxassetid://132874799135987",
	["4_1"] = "rbxassetid://121296756209659",
	["5_1"] = "rbxassetid://86975902926614",
	["0_2"] = "rbxassetid://110081590101941",
	["1_2"] = "rbxassetid://72083992717189",
	["2_2"] = "rbxassetid://78197752260239",
	["3_2"] = "rbxassetid://99156699933104",
	["4_2"] = "rbxassetid://116161251769798",
	["5_2"] = "rbxassetid://72389495892271",
	["0_3"] = "rbxassetid://110478974863880",
	["1_3"] = "rbxassetid://76018666769878",
	["2_3"] = "rbxassetid://132572101810064",
	["3_3"] = "rbxassetid://105369645735855",
	["4_3"] = "rbxassetid://76218272482701",
	["5_3"] = "rbxassetid://106163914865930",
	["1_4"] = "rbxassetid://117383615911899",
	["2_4"] = "rbxassetid://91289442353598",
	["3_4"] = "rbxassetid://128828111852875",
	["4_4"] = "rbxassetid://140727162041952",
} :: { [string]: string }

-- Puts an icon on an ImageLabel or ImageButton.
function Art.set(label: any, icon: Icon?)
	label.Image = if icon then icon.image else ""
	if icon then
		label.ImageRectOffset = icon.offset
		label.ImageRectSize = icon.size
	end
end

return Art
