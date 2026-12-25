--!strict
-- Client: the route being followed. RouteController writes it, the minimap and the maps app read it.

local Signal = require(script.Parent.Signal)

local RouteStore = {}

RouteStore.changed = Signal.new()
RouteStore.line = {} :: { Vector3 } -- simplified, for maps; from where you are to the end
RouteStore.target = nil :: Vector3?
RouteStore.label = "Marker"
RouteStore.left = 0 -- studs to go
RouteStore.bike = nil :: Vector3? -- the bike to fetch before the marked job
RouteStore.chasing = false -- riding after a marked job that moves: passing close by is not arriving

return RouteStore
