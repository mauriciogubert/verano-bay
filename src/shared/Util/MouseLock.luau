--!strict
-- Client: holds the mouse in the middle of the screen, so that moving it turns the view, on foot (WeaponController)
-- and at the wheel (VehicleController). It is let go while something on screen needs clicking.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Modal = require(script.Parent.Modal)

local MouseLock = {}

-- Click-driven panels that do not tell Modal: the mouse stays free while one is showing. The phone's message banner
-- only slides past, so it does not count.
local PANEL_GUIS = { "ShopPanel", "Dealer", "Phone" }

function MouseLock.panelOpen(): boolean
	if Modal.wantsMouse() then
		return true
	end
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return false
	end
	for _, name in PANEL_GUIS do
		local screen = playerGui:FindFirstChild(name)
		if screen then
			for _, child in screen:GetChildren() do
				if child:IsA("Frame") and child.Visible and child.Name ~= "Banner" then
					return true
				end
			end
		end
	end
	return false
end

function MouseLock.release()
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	UserInputService.MouseIconEnabled = true
end

-- Once a frame while the view follows the mouse.
function MouseLock.hold()
	if
		UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		and UserInputService:GetFocusedTextBox() == nil
		and not GuiService.MenuIsOpen
		and not MouseLock.panelOpen()
	then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	else
		MouseLock.release()
	end
end

return MouseLock
