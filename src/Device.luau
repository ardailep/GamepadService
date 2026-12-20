--!nocheck
-- What the player is playing with: whether a gamepad is in use, and whose buttons it has (Xbox or PlayStation).
local UserInputService = game:GetService("UserInputService")

local Device = {
	-- 1 what Roblox says is plugged in, 2 Xbox, 3 PlayStation (Device.setStyle)
	Style = 1,

	-- what the buttons are called
	Labels = {
		[Enum.KeyCode.ButtonA] = "A",
		[Enum.KeyCode.ButtonB] = "B",
		[Enum.KeyCode.ButtonX] = "X",
		[Enum.KeyCode.ButtonY] = "Y",
		[Enum.KeyCode.ButtonL1] = "LB",
		[Enum.KeyCode.ButtonR1] = "RB",
		[Enum.KeyCode.ButtonL2] = "LT",
		[Enum.KeyCode.ButtonR2] = "RT",
		[Enum.KeyCode.ButtonL3] = "L3",
		[Enum.KeyCode.ButtonR3] = "R3",
		[Enum.KeyCode.DPadUp] = "↑",
		[Enum.KeyCode.DPadDown] = "↓",
		[Enum.KeyCode.DPadLeft] = "←",
		[Enum.KeyCode.DPadRight] = "→",
		[Enum.KeyCode.ButtonSelect] = "View",
	} :: { [Enum.KeyCode]: string },

	-- and on a PlayStation pad (the D-pad's are the same)
	PlayStationLabels = {
		[Enum.KeyCode.ButtonA] = "Cross",
		[Enum.KeyCode.ButtonB] = "Circle",
		[Enum.KeyCode.ButtonX] = "Square",
		[Enum.KeyCode.ButtonY] = "Triangle",
		[Enum.KeyCode.ButtonL1] = "L1",
		[Enum.KeyCode.ButtonR1] = "R1",
		[Enum.KeyCode.ButtonL2] = "L2",
		[Enum.KeyCode.ButtonR2] = "R2",
		[Enum.KeyCode.ButtonL3] = "L3",
		[Enum.KeyCode.ButtonR3] = "R3",
		[Enum.KeyCode.ButtonSelect] = "Share",
	} :: { [Enum.KeyCode]: string },
}

local styleListeners: { () -> () } = {}
local onGamepad = false

-- True while the player is on a gamepad (to show its buttons): from its first input until a key, a click or a touch.
-- The mouse merely moving doesn't count: Roblox's gamepad pointer or a locked mouse moves it on its own.
function Device.using(): boolean
	local last = UserInputService:GetLastInputType()
	if last.Name:sub(1, 7) == "Gamepad" then
		onGamepad = true
	elseif
		last == Enum.UserInputType.Keyboard
		or last == Enum.UserInputType.Touch
		or last.Name:sub(1, 11) == "MouseButton"
	then
		onGamepad = false
	end
	return onGamepad
end

-- Whether the gamepad's buttons are to be shown as a PlayStation's (DualShock, DualSense).
function Device.isPlayStation(): boolean
	if Device.Style ~= 1 then
		return Device.Style == 3
	end
	local ok, name = pcall(function()
		return UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
	end)
	return ok and name == "ButtonCross"
end

function Device.setStyle(style: number)
	Device.Style = style
	for _, listener in styleListeners do
		task.spawn(listener)
	end
end

function Device.onStyle(listener: () -> ())
	table.insert(styleListeners, listener)
end

-- What a gamepad button is called on the player's pad.
function Device.buttonName(button: Enum.KeyCode): string
	local playStation = Device.isPlayStation() and Device.PlayStationLabels[button]
	return playStation or Device.Labels[button] or button.Name
end

return Device
