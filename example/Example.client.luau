-- A small menu played with a gamepad: Y opens it, the d-pad or the left stick moves the highlight, A presses,
-- X sells, B closes. L3 (or Q) dashes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gamepad = require(ReplicatedStorage:WaitForChild("GamepadService"))

local gui = Instance.new("ScreenGui")
gui.Name = "GamepadExample"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function button(parent: Instance, name: string, text: string, position: UDim2): TextButton
	local made = Instance.new("TextButton")
	made.Name = name
	made.Text = text
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = position
	made.Size = UDim2.fromOffset(140, 56)
	made.Font = Enum.Font.GothamBold
	made.TextSize = 22
	made.Parent = parent
	return made
end

local menu = Instance.new("Frame")
menu.Name = "Menu"
menu.AnchorPoint = Vector2.new(0.5, 0.5)
menu.Position = UDim2.fromScale(0.5, 0.5)
menu.Size = UDim2.fromOffset(520, 260)
menu.BackgroundColor3 = Color3.fromRGB(32, 35, 48)
menu.Visible = false
menu.Parent = gui

local open = button(gui, "Open", "Menu", UDim2.new(0.5, 0, 1, -80))
local close = button(menu, "Close", "Close", UDim2.new(0.5, 0, 1, -44))
local sell = button(menu, "Sell", "Sell", UDim2.fromScale(0.82, 0.35))

Gamepad.click(open, function()
	menu.Visible = not menu.Visible
end)
Gamepad.click(close, function()
	menu.Visible = false
end)
Gamepad.click(sell, function()
	print("sold")
end)
for index, name in { "Apple", "Banana" } do
	local item = button(menu, name, name, UDim2.fromScale(0.18 + (index - 1) * 0.32, 0.35))
	Gamepad.click(item, function()
		print("bought", name)
	end)
end

Gamepad.hotkey(open, Enum.KeyCode.ButtonY)
Gamepad.screen(menu, {
	Back = close,
	Hotkeys = { [Enum.KeyCode.ButtonX] = sell },
})

Gamepad.action("Dash", {
	Keys = { Enum.KeyCode.Q },
	Pad = Enum.KeyCode.ButtonL3,
	Pressed = function()
		print("dash")
	end,
})
