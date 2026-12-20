--!nocheck
-- The pictures of a gamepad's buttons. One picture sheet for Xbox and PlayStation; a button that is not on it (or
-- whose picture has not loaded yet) is drawn in code.
--   Icons.badge(Enum.KeyCode.ButtonA, 34) -> a GuiObject of 34 pixels
local ContentProvider = game:GetService("ContentProvider")

local Device = require(script.Parent.Device)

local Icons = {}

-- The sheet (5 rows of 5). Cells: { left, top, side } as fractions of the picture. Image "": everything is drawn.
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

local FACE = {
	ButtonA = Color3.fromRGB(96, 196, 84),
	ButtonB = Color3.fromRGB(224, 82, 70),
	ButtonX = Color3.fromRGB(70, 148, 232),
	ButtonY = Color3.fromRGB(236, 186, 46),
}
local OTHER = Color3.fromRGB(58, 62, 76)
local SHORT = { Thumbstick1 = "L", Thumbstick2 = "R" }
-- a PlayStation pad's face buttons: a symbol of its own colour on a dark plate
local SYMBOLS = {
	ButtonA = Color3.fromRGB(124, 178, 232), -- cross
	ButtonB = Color3.fromRGB(255, 104, 104), -- circle
	ButtonX = Color3.fromRGB(240, 130, 220), -- square
	ButtonY = Color3.fromRGB(64, 222, 160), -- triangle
}

-- (SkinPart: a game's UI theme leaves what is marked so as it is; a theme that flattens corners would make every
-- circle a square)
local function mark(object: Instance)
	object:SetAttribute("SkinPart", true)
end

local function piece(parent: Instance?, at: Vector2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	mark(frame)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(at.X, at.Y)
	frame.Size = size
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	return frame
end

local function outline(on: GuiObject, color: Color3, thickness: number)
	local edge = Instance.new("UIStroke")
	mark(edge)
	edge.Color = color
	edge.Thickness = thickness
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = on
end

local function round(on: GuiObject, share: number)
	local corner = Instance.new("UICorner")
	mark(corner)
	corner.CornerRadius = UDim.new(share, 0)
	corner.Parent = on
end

local function symbol(code: Enum.KeyCode, size: number): Frame
	local color = SYMBOLS[code.Name]
	local thick = math.max(2, size * 0.09)
	local plate = piece(nil, Vector2.zero, UDim2.fromOffset(size, size))
	plate.Name = code.Name
	plate.BackgroundColor3 = OTHER
	plate.BackgroundTransparency = 0
	round(plate, 0.5)
	outline(plate, Color3.new(1, 1, 1), math.max(1, size / 16))

	local function bar(at: Vector2, length: number, turn: number)
		local line = piece(plate, at, UDim2.fromOffset(size * length, thick))
		line.BackgroundColor3 = color
		line.BackgroundTransparency = 0
		line.Rotation = turn
	end
	if code.Name == "ButtonA" then
		bar(Vector2.new(0.5, 0.5), 0.6, 45)
		bar(Vector2.new(0.5, 0.5), 0.6, -45)
	elseif code.Name == "ButtonY" then
		bar(Vector2.new(0.5, 0.66), 0.62, 0)
		bar(Vector2.new(0.36, 0.43), 0.62, -60)
		bar(Vector2.new(0.64, 0.43), 0.62, 60)
	else
		local ring = piece(plate, Vector2.new(0.5, 0.5), UDim2.fromScale(0.44, 0.44))
		if code.Name == "ButtonB" then
			ring.Size = UDim2.fromScale(0.5, 0.5)
			round(ring, 0.5)
		end
		outline(ring, color, thick)
	end
	return plate
end

-- A plate with the button's letter or name.
local function letter(code: Enum.KeyCode, size: number, name: string?): Frame
	local face = FACE[code.Name]
	local text = name or SHORT[code.Name] or Device.Labels[code] or code.Name
	-- a longer name gets a wider plate
	local length = utf8.len(text) or #text
	local plate = Instance.new("Frame")
	mark(plate)
	plate.Name = code.Name
	plate.Size = UDim2.fromOffset(if length > 2 then size * 1.6 else size, size)
	plate.BackgroundColor3 = face or OTHER
	plate.BorderSizePixel = 0
	round(plate, if face then 0.5 else 0.3)
	outline(plate, Color3.new(1, 1, 1), math.max(1, size / 16))

	local label = Instance.new("TextLabel")
	mark(label)
	label.Name = "Letter"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = math.floor(size * (if length > 2 then 0.5 else 0.62))
	label.Parent = plate
	return plate
end

-- The button drawn in code.
function Icons.drawn(code: Enum.KeyCode, size: number): Frame
	if Device.isPlayStation() then
		if SYMBOLS[code.Name] then
			return symbol(code, size)
		end
		return letter(code, size, Device.PlayStationLabels[code])
	end
	return letter(code, size)
end

local came = {} -- [picture] = whether Roblox could fetch it (nil: not asked yet, or not known yet)
local waiting = {} -- [picture] = the badges made while it is being fetched: { Object, Code, Size }

-- The drawn button in the place of a picture that will never show.
local function standIn(object: GuiObject, code: Enum.KeyCode, size: number)
	local plate = Icons.drawn(code, size)
	plate.Name = "Fallback"
	plate.AnchorPoint = Vector2.zero
	plate.Position = UDim2.fromScale(0, 0)
	plate.Size = UDim2.fromScale(1, 1)
	plate.ZIndex = object.ZIndex
	plate.Parent = object
end

-- Asks Roblox for the picture, once. (ImageLabel.IsLoaded can stay false for a picture that does show, so it is not
-- what decides: the drawn button would then sit on top of it.)
local function fetch(image: string)
	waiting[image] = {}
	task.spawn(function()
		local fine = true
		pcall(function()
			ContentProvider:PreloadAsync({ image }, function(_, status)
				fine = status == Enum.AssetFetchStatus.Success
			end)
		end)
		local held = waiting[image]
		waiting[image] = nil
		came[image] = fine
		if not fine then
			for _, badge in held do
				if badge.Object.Parent then
					standIn(badge.Object, badge.Code, badge.Size)
				end
			end
		end
	end)
end

-- A square of `size` pixels showing the button.
function Icons.badge(code: Enum.KeyCode, size: number): GuiObject
	local sheet = if Device.isPlayStation() then Icons.PlayStation else Icons.Xbox
	local cell = sheet.Image ~= "" and sheet.Cells[code.Name]
	if not cell or came[sheet.Image] == false then
		return Icons.drawn(code, size)
	end
	local picture = Instance.new("ImageLabel")
	mark(picture)
	picture.Name = code.Name
	picture.Size = UDim2.fromOffset(size, size)
	picture.BackgroundTransparency = 1
	picture.Image = sheet.Image
	picture.ImageRectOffset = Vector2.new(cell[1], cell[2]) * sheet.Pixels
	picture.ImageRectSize = Vector2.one * cell[3] * sheet.Pixels
	-- a picture that can't be fetched (no permission, moderated) would leave an empty square: it gets the drawn button
	if came[sheet.Image] == nil then
		if not waiting[sheet.Image] then
			fetch(sheet.Image)
		end
		local held = waiting[sheet.Image]
		if held then
			table.insert(held, { Object = picture, Code = code, Size = size })
		elseif came[sheet.Image] == false then
			standIn(picture, code, size)
		end
	end
	return picture
end

return Icons
