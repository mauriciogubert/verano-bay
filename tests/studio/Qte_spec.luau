--!strict
local expect = require("./expect")
local play = require("./QteBot") :: any

return function(Shared: Instance): { [string]: () -> () }
	local Config = (require :: any)((Shared :: any).Config.Qte)
	local Robberies = (require :: any)((Shared :: any).Config.Robberies)
	local Qte = (require :: any)((Shared :: any).Logic.Qte)

	local function rings(seed: number, n: number): any
		return Qte.build({ { kind = "rings", n = { n, n } } }, seed, 1, 1)
	end

	return {
		["every robbery step has a quick-time event"] = function()
			for id, def in Robberies.defs do
				for key, step in def.steps do
					local stages = Qte.stagesFor(id, key)
					if Config.judgedElsewhere[key] then
						expect.eq(step.gate, "never", `{id}.{key} is not a prompt`)
					else
						expect.truthy(stages ~= nil and #stages > 0, `{id}.{key} has stages`)
						expect.truthy(step.hold >= 0.15 and step.hold <= 0.25, `{id}.{key} is a short prompt`)
					end
				end
			end
		end,
		["the same seed builds the same plan"] = function()
			for kind in Config.kinds do
				for seed = 1, 12 do
					expect.deepEq(Qte.build(kind, seed, 1.2, 3), Qte.build(kind, seed, 1.2, 3), kind)
				end
			end
		end,
		["repeated loot differs"] = function()
			local bars, last = 0, nil
			for seed = 1, 200 do
				local plan = Qte.build("grab", seed, 1, 1)
				if plan.stages[1].kind == "bar" then
					bars += 1
				end
				local ok = last ~= nil and pcall(expect.deepEq, plan, last)
				expect.falsy(ok, `seed {seed}`)
				last = plan
			end
			expect.truthy(bars > 25 and bars < 80, `about one in four is a bar ({bars})`)
		end,
		["a clean run of every kind passes at every difficulty"] = function()
			for kind in Config.kinds do
				for level = 1, 5 do
					for seed = 1, 8 do
						local plan = Qte.build(kind, seed * 31 + level, 1, level)
						local inputs = play(Qte, plan)
						local verdict = Qte.judge(plan, Qte.decode(Qte.encode(inputs)))
						expect.truthy(verdict.ok, `{kind} level {level} seed {seed}`)
						expect.eq(verdict.misses, 0, `{kind} level {level} seed {seed} misses`)
						expect.truthy(verdict.time >= plan.min - 0.02, `{kind} is not faster than its minimum`)
						expect.truthy(verdict.time <= plan.limit, `{kind} is inside its limit`)
					end
				end
			end
		end,
		["the replay ends exactly where the live run did"] = function()
			for kind in Config.kinds do
				local plan = Qte.build(kind, 77, 1, 2)
				local inputs, run = play(Qte, plan, 0.03, 1)
				local verdict = Qte.judge(plan, Qte.decode(Qte.encode(inputs)))
				expect.eq(verdict.ok, run.ok, kind .. " ok")
				expect.eq(verdict.misses, run.misses, kind .. " misses")
				expect.truthy(math.abs(verdict.time - run.time) < 1e-6, kind .. " time")
			end
		end,
		["perfect, good and late presses"] = function()
			local plan = rings(5, 3)
			local function at(late: number)
				return Qte.judge(plan, (play(Qte, plan, late)))
			end
			expect.eq(at(0).perfect, true, "on the beat")
			local good = at(0.15)
			expect.eq(good.ok, true, "late but good")
			expect.eq(good.misses, 0, "good is no mistake")
			expect.eq(good.perfect, false, "good is not perfect")
			local late = at(0.26)
			expect.eq(late.ok, false, "outside the window")
			expect.truthy(late.misses >= 2, "counted")
		end,
		["one wrong key is forgiven, two are not"] = function()
			local plan = rings(9, 3)
			local one = Qte.judge(plan, (play(Qte, plan, 0, 1)))
			expect.eq(one.ok, true, "one")
			expect.eq(one.misses, 1, "one counted")
			expect.eq(one.perfect, false, "not clean")
			expect.eq(Qte.judge(plan, (play(Qte, plan, 0, 2))).ok, false, "two")
		end,
		["doing nothing, or stopping half way, fails"] = function()
			for kind in Config.kinds do
				local plan = Qte.build(kind, 3, 1, 1)
				local idle = Qte.judge(plan, {})
				expect.eq(idle.ok, false, kind .. " idle")
				expect.truthy(idle.misses >= 1, kind .. " idle is a mistake")
				expect.truthy(idle.time > Config.lead + Config.read, kind .. " idle gets time to read")
				local inputs = play(Qte, plan)
				local cut = table.move(inputs, 1, #inputs // 2, 1, {})
				local half = Qte.judge(plan, cut)
				-- Two rings forgive one, so half the presses may still pass there, but never without a mistake.
				expect.truthy(not half.ok or (half.misses >= 1 and not half.perfect), kind .. " truncated")
			end
		end,
		["dropping out counts only what happened"] = function()
			local plan = rings(9, 3)
			expect.eq(Qte.judge(plan, {}, true).misses, 0, "left at once")
			local inputs = play(Qte, plan, 0, 1)
			local first = Qte.judge(plan, { inputs[1] }, true)
			expect.eq(first.misses, 1, "a mistake before leaving stays")
			expect.eq(first.ok, false, "not done")
		end,
		["presses all at once never pass"] = function()
			for kind in Config.kinds do
				local plan = Qte.build(kind, 21, 1, 1)
				local flood = {}
				for i = 1, 200 do
					flood[i] = { t = 0.31 + i * 0.0001, key = "E", down = i % 2 == 1 }
				end
				expect.eq(Qte.judge(plan, flood).ok, false, kind)
			end
		end,
		["garbage is refused"] = function()
			local plan = rings(1, 2)
			for i, junk: any in
				{
					"x",
					5,
					{ 1, 2 },
					{ { t = "1", key = "E", down = true } },
					{ { t = 0 / 0, key = "E", down = true } },
					{ { t = math.huge, key = "E", down = true } },
					{ { t = -1, key = "E", down = true } },
					{ { t = 1, key = "Z", down = true } },
					{ { t = 1, key = "E" } },
					{ { t = 2, key = "E", down = true }, { t = 1, key = "E", down = false } },
				}
			do
				local verdict = Qte.judge(plan, junk)
				expect.eq(verdict.ok, false, `junk {i}`)
				expect.eq(verdict.valid, false, `junk {i} valid`)
			end
			expect.eq(Qte.judge(plan, nil).ok, false, "nil")
			for _, text in { "12", "E+", "12E", "12Z+", "1234567E+", "12E+ x", string.rep("1E+ ", 700) } do
				expect.eq(Qte.decode(text), nil, text:sub(1, 12))
			end
			expect.deepEq(Qte.decode(""), {}, "empty is a list")
			local list = { { t = 0.65, key = "E", down = true }, { t = 1.2, key = "3", down = false } }
			expect.deepEq(Qte.decode(Qte.encode(list)), list, "round trip")
		end,
		["the window multiplier widens and narrows"] = function()
			local spec = { { kind = "rings", n = { 3, 3 } } }
			local base = Qte.build(spec, 4, 1, 1).stages[1].good
			expect.eq(base, Config.good, "base")
			expect.truthy(math.abs(Qte.build(spec, 4, 1.5, 1).stages[1].good - base * 1.5) < 1e-9, "wider")
			expect.eq(Qte.build(spec, 4, 99, 1).stages[1].good, base * Config.windowMul[2], "capped")
			expect.eq(Qte.build(spec, 4, 0, 1).stages[1].good, base * Config.windowMul[1], "floored")
			expect.truthy(Qte.build(spec, 4, 1, 5).stages[1].good < base, "harder is tighter")
			local wide = Qte.build(spec, 4, 1.5, 1)
			expect.eq(Qte.judge(wide, (play(Qte, wide, 0.3))).ok, true, "0.3 s late passes with x1.5")
		end,
		["there is time to read before the first press is due"] = function()
			for seed = 1, 60 do
				for level = 1, 5 do
					local bar = Qte.build("glass", seed, 2, level).stages[1].list[1]
					expect.truthy(bar.c * bar.sweep >= 0.45, "bar")
					local ring = Qte.build({ { kind = "rings", n = { 2, 2 } } }, seed, 2, level).stages[1].list
					expect.truthy(ring[1].due >= 0.45, "ring")
					expect.truthy(
						ring[2].due - ring[1].due
							>= 2 * Qte.build({ { kind = "rings", n = { 2, 2 } } }, seed, 2, level).stages[1].good,
						"windows do not overlap"
					)
				end
			end
		end,
		["the clerk at gunpoint shortens the register"] = function()
			expect.eq(#Qte.stagesFor("CornerStore", "register", false), 2)
			expect.eq(#Qte.stagesFor("CornerStore", "register", true), 1)
			expect.eq(#Qte.stagesFor("CornerStore", "grab", true), 1, "others stay")
			expect.eq(Qte.stagesFor("CornerStore", "nothing"), nil)
		end,
	}
end
