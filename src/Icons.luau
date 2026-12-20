-- The pictures of a gamepad's buttons: always pictures, never text. One sheet for Xbox and PlayStation; a button that
-- is not on it gets Roblox's own picture of it.
--   Icons.badge(Enum.KeyCode.ButtonA, 34) -> an ImageLabel of 34 pixels
--   Icons.show(textLabel, Enum.KeyCode.ButtonA) puts the picture where a name would be written
local UserInputService = game:GetService("UserInputService")

local Device = require(script.Parent.Device)

local Icons = {}

-- The sheet (5 rows of 5). Cells: { left, top, side } as fractions of the picture. Image "": Roblox's own pictures are used.
local SHEET = "rbxassetid://75062501026163"
local SHARED = {
	Thumbstick2 = { 0.7967, 0.4163, 0.1834 },
	ButtonL3 = { 0.7967, 0.6029, 0.1834 },
	ButtonR3 = { 0.7974, 0.7907, 0.1834 },
	DPadUp = { 0.0215, 0.7859, 0.1834 },
	DPadDown = { 0.2221, 0.7859, 0.1834 },
	DPadLeft = { 0.4111, 0.7859, 0.1834 },
	DPadRight = { 0.5981, 0.7855, 0.1834 },
}
local function with(own)
	for name, cell in SHARED do
		own[name] = cell
	end
	return own
end
Icons.Xbox = {
	Image = SHEET,
	Pixels = 1024,
	Cells = with({
		ButtonA = { 0.0191, 0.0275, 0.1834 },
		ButtonB = { 0.2189, 0.0275, 0.1834 },
		ButtonX = { 0.4079, 0.0279, 0.1834 },
		ButtonY = { 0.5961, 0.0279, 0.1834 },
		ButtonSelect = { 0.7951, 0.0283, 0.1834 },
		ButtonL1 = { 0.0235, 0.4211, 0.1834 },
		ButtonR1 = { 0.2245, 0.4207, 0.1834 },
		ButtonL2 = { 0.4099, 0.4207, 0.1834 },
		ButtonR2 = { 0.6009, 0.4203, 0.1834 },
	}),
}
Icons.PlayStation = {
	Image = SHEET,
	Pixels = 1024,
	Cells = with({
		ButtonA = { 0.0195, 0.2261, 0.1834 }, -- cross
		ButtonB = { 0.2189, 0.2257, 0.1834 }, -- circle
		ButtonX = { 0.4079, 0.2261, 0.1834 }, -- square
		ButtonY = { 0.5969, 0.2261, 0.1834 }, -- triangle
		ButtonSelect = { 0.7959, 0.2253, 0.1834 },
		ButtonL1 = { 0.0227, 0.6001, 0.1834 },
		ButtonR1 = { 0.2249, 0.6001, 0.1834 },
		ButtonL2 = { 0.4131, 0.6089, 0.1834 },
		ButtonR2 = { 0.6025, 0.6089, 0.1834 },
	}),
}

-- A square of `size` pixels showing the button.
function Icons.badge(code: Enum.KeyCode, size: number): ImageLabel
	local picture = Instance.new("ImageLabel")
	-- (a game's UI theme leaves what is marked so as it is)
	picture:SetAttribute("SkinPart", true)
	picture.Name = code.Name
	picture.Size = UDim2.fromOffset(size, size)
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Fit

	local sheet = if Device.isPlayStation() then Icons.PlayStation else Icons.Xbox
	local cell = sheet.Image ~= "" and sheet.Cells[code.Name]
	if cell then
		picture.Image = sheet.Image
		picture.ImageRectOffset = Vector2.new(cell[1], cell[2]) * sheet.Pixels
		picture.ImageRectSize = Vector2.one * cell[3] * sheet.Pixels
	else
		local fine, image = pcall(function()
			return UserInputService:GetImageForKeyCode(code)
		end)
		picture.Image = if fine then image else ""
	end
	return picture
end

-- The button's picture in the middle of `on` (a text's place), as high as it is; nil takes it away again. The text
-- itself is the caller's to empty.
function Icons.show(on: GuiObject, code: Enum.KeyCode?)
	local old = on:FindFirstChild("PadIcon")
	if old then
		old:Destroy()
	end
	if code then
		local picture = Icons.badge(code, 0)
		picture.Name = "PadIcon"
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.5)
		picture.Size = UDim2.fromScale(1, 1)
		picture.ZIndex = on.ZIndex + 1
		picture.Parent = on
	end
end

return Icons
