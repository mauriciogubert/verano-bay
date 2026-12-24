--!strict
-- CaptionController: draws Util.Caption, the subtitle at the bottom centre: large white text with a thin black outline.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Caption = require(ReplicatedStorage.Shared.Util.Caption)
local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local PeopleSound = require(script.Parent.PeopleSoundController)

local SIZE = 46 -- on a screen 900 px high
local FADE = 10 -- per second
local DOOM = Color3.fromRGB(255, 38, 30)

local CaptionController = {}

local player = Players.LocalPlayer

function CaptionController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Captions"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	local label, stroke = HudText.new("Line", gui, SIZE, nil, 18)
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 0.955)
	label.Size = UDim2.fromScale(0.56, 0.3)
	label.TextWrapped = true
	label.TextYAlignment = Enum.TextYAlignment.Bottom
	label.TextTransparency = 1
	stroke.Transparency = 1

	local shown = ""
	local doom: string? = nil -- the one line that is red
	local alpha = 0
	RunService.RenderStepped:Connect(function(dt: number)
		-- Nobody talks over a quick-time event: the line waits.
		local text = if Modal.isOpen("Qte") then nil else Caption.current()
		if text ~= nil and text ~= shown then
			shown = text
			label.Text = text
			label.TextColor3 = if text == doom then DOOM else Color3.new(1, 1, 1)
		end
		-- On touch the speedometer is at the bottom centre.
		local driving = player.PlayerGui:FindFirstChild("DrivingHud") ~= nil
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		label.Position = UDim2.fromScale(0.5, if driving and touch then 0.66 else 0.955)
		local goal = if text ~= nil then 1 else 0
		alpha += math.clamp(goal - alpha, -FADE * dt, FADE * dt)
		label.TextTransparency = 1 - alpha
		stroke.Transparency = 1 - alpha
	end)
	Net.onClientEvent("Notify", function(message: any, kind: any)
		if type(message) == "string" then
			if kind == "doom" then
				doom = message
				Caption.clear()
				Caption.say(message, 8, true)
				return
			end
			Caption.say(message, nil, kind == "bad" or kind == "heat")
			if kind == "good" then
				PeopleSound:Consumed(message)
			end
		end
	end)
	task.spawn(function()
		gui.Parent = player:WaitForChild("PlayerGui")
	end)
end

return CaptionController
