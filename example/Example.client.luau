-- The demo: a Menu button and a frame with a Close button (StarterGui.Demo). Read workspace.README for the rest.
-- On a controller: Y opens the menu, B closes it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gamepad = require(ReplicatedStorage:WaitForChild("GamepadService"))

local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Demo")
local open = gui:WaitForChild("Open")
local menu = gui:WaitForChild("Menu")
local close = menu:WaitForChild("Close")

-- instead of Activated:Connect, so the controller can press them too
Gamepad.click(open, function()
	menu.Visible = true
end)
Gamepad.click(close, function()
	menu.Visible = false
end)

Gamepad.hotkey(open, Enum.KeyCode.ButtonY) -- Y opens it
Gamepad.screen(menu, { Back = close }) -- B closes it
