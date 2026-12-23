--!nonstrict
-- Plays a quick-time event plan and returns the inputs it used (for Qte.spec and scripted runs in a play session).
-- late = seconds added to every due moment; wrong = how many presses it gets wrong first.

return function(Qte: any, plan: any, late: number?, wrong: number?): ({ any }, any)
	local run = Qte.newRun(plan)
	local inputs = {}
	local delay = late or 0
	local errors = wrong or 0
	local held: { [string]: boolean } = {}
	local at = 0

	local function send(key: string, down: boolean)
		local t = math.ceil(math.max(at, run.t) * 1000 - 1e-6) / 1000
		table.insert(inputs, { t = t, key = key, down = down })
		Qte.input(run, t, key, down)
	end
	local function hold(key: string, on: boolean)
		if (held[key] == true) ~= on then
			held[key] = on
			send(key, on)
		end
	end
	local function tap(key: string)
		send(key, true)
		if not run.done then
			send(key, false)
		end
	end

	local nextPress = 0
	while not run.done and at < plan.limit + 1 do
		at += 1 / 120
		Qte.advance(run, at)
		local s = run.s
		if run.done or s == nil then
			continue
		end
		local stage = plan.stages[run.stage]
		if stage.kind == "bar" or stage.kind == "pins" then
			local mark = stage.list[s.i]
			local due = s.from + mark.c * mark.sweep + delay
			if at >= s.from and errors > 0 and at >= nextPress then
				errors -= 1
				nextPress = at + 0.3
				tap("E")
			elseif errors == 0 and at >= due and at - due < 0.02 then
				tap("E")
			elseif errors == 0 and at > due + 0.02 then
				local period = mark.sweep * 2
				if (at - due) % period < 0.009 then
					tap("E")
				end
			end
		elseif stage.kind == "rings" then
			local ring = stage.list[s.i]
			if at >= run.at + ring.due + delay then
				if errors > 0 then
					errors -= 1
					tap(if ring.key == "E" then "F" else "E")
				else
					tap(ring.key)
				end
			end
		elseif stage.kind == "mash" and at >= nextPress then
			nextPress = at + 0.12
			tap("E")
		elseif
			(stage.kind == "combo" or stage.kind == "wires")
			and at >= nextPress
			and at > run.at + (stage.show or 0) + 0.05
		then
			nextPress = at + 0.3
			local key = tostring((stage.keys or stage.order)[s.i])
			if errors > 0 then
				errors -= 1
				key = if stage.kind == "wires"
					then tostring(tonumber(key) :: number % 4 + 1)
					elseif key == "W" then "S"
					else "W"
			end
			tap(key)
		elseif stage.kind == "dial" then
			local target = stage.list[s.i]
			local key = if target.dir > 0 then "D" else "A"
			hold(key, (target.at - s.pos) * target.dir > 0.3)
		elseif stage.kind == "heat" then
			hold("E", s.temp < (if held.E then 0.8 else 0.72) and at >= s.jam)
		elseif stage.kind == "steady" then
			hold("A", s.x > 0.04)
			hold("D", s.x < -0.04)
		end
	end
	return inputs, run
end
