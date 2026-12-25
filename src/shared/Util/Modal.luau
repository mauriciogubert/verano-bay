--!strict
-- Client: which full-screen panels are open (weapon wheel, inventory, quick-time events, contract board).
-- Anything that reads the mouse or keys for gameplay asks Modal.any() first; WeaponController frees the mouse and
-- blocks firing while a panel that wants the mouse is open.

local Signal = require(script.Parent.Signal)

local Modal = {}

type Entry = { mouse: boolean }
local open: { [string]: Entry } = {}

Modal.changed = Signal.new()

-- mouse = false for panels that are played with keys only (the cursor stays hidden).
function Modal.set(name: string, isOpen: boolean, mouse: boolean?)
	local was = open[name] ~= nil
	open[name] = if isOpen then { mouse = mouse ~= false } else nil
	if was ~= isOpen then
		Modal.changed:Fire(name, isOpen)
	end
end

function Modal.isOpen(name: string): boolean
	return open[name] ~= nil
end

-- Is any panel other than `except` open?
function Modal.any(except: string?): boolean
	for name in open do
		if name ~= except then
			return true
		end
	end
	return false
end

function Modal.wantsMouse(): boolean
	for _, entry in open do
		if entry.mouse then
			return true
		end
	end
	return false
end

return Modal
