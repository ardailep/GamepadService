-- The GamepadService demo: a small game HUD and a window with three tabs, all playable with a controller (and with
-- the mouse). Read workspace.README for the whole module.
--   On the HUD:    Y shop, X inventory, d-pad down settings, L3 (or Q) dash
--   In the window: d-pad / left stick move, A select, B close, LB / RB tabs, X sell all (shop), right stick scroll
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Gamepad = require(ReplicatedStorage:WaitForChild("GamepadService"))
local Binds = Gamepad.Binds
local player = Players.LocalPlayer

local PANEL = Color3.fromRGB(28, 31, 44)
local CARD = Color3.fromRGB(46, 51, 70)
local ACCENT = Color3.fromRGB(88, 130, 255)
local GOOD = Color3.fromRGB(70, 185, 105)
local BAD = Color3.fromRGB(215, 80, 80)
local TEXT = Color3.fromRGB(240, 242, 250)

----------------------------------------------------------------------------------------------------
-- Building the UI

local function make(class: string, properties: { [string]: any }, parent: Instance?): any
	local object = Instance.new(class)
	for name, value in properties do
		(object :: any)[name] = value
	end
	object.Parent = parent
	return object
end

local function round(object: GuiObject, radius: number?)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, object)
end

local function frame(name: string, size: UDim2, position: UDim2, parent: Instance, color: Color3?): Frame
	local made = make("Frame", {
		Name = name,
		Size = size,
		Position = position,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color or PANEL,
		BackgroundTransparency = if color then 0 else 1,
		BorderSizePixel = 0,
	}, parent)
	round(made)
	return made
end

local function label(name: string, text: string, size: UDim2, position: UDim2, parent: Instance): TextLabel
	return make("TextLabel", {
		Name = name,
		Text = text,
		Size = size,
		Position = position,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextColor3 = TEXT,
		TextSize = 18,
		TextWrapped = true,
	}, parent)
end

local function button(
	name: string,
	text: string,
	size: UDim2,
	position: UDim2,
	parent: Instance,
	color: Color3?
): TextButton
	local made = make("TextButton", {
		Name = name,
		Text = text,
		Size = size,
		Position = position,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color or CARD,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBold,
		TextColor3 = TEXT,
		TextSize = 18,
		TextWrapped = true,
	}, parent)
	round(made)
	return made
end

local gui = make("ScreenGui", {
	Name = "GamepadDemo",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local coinsLabel = label("Coins", "", UDim2.fromOffset(220, 36), UDim2.new(0.5, 0, 0, 40), gui)
local toast = label("Toast", "", UDim2.fromOffset(460, 36), UDim2.new(0.5, 0, 0, 78), gui)

local toastNumber = 0
local function say(text: string)
	toastNumber += 1
	local number = toastNumber
	toast.Text = text
	task.delay(2, function()
		if toastNumber == number then
			toast.Text = ""
		end
	end)
end

local coins = 500
local bought = {} -- names, newest last
local function showCoins()
	coinsLabel.Text = `Coins: {coins}`
end
showCoins()

----------------------------------------------------------------------------------------------------
-- The window and its tabs

local window = frame("Window", UDim2.fromOffset(640, 420), UDim2.fromScale(0.5, 0.5), gui, PANEL)
window.Visible = false
-- smaller screens get a smaller window
local camera = workspace.CurrentCamera
make("UIScale", {
	Scale = math.min(1, camera.ViewportSize.X / 820, camera.ViewportSize.Y / 640),
}, window)

local TABS = { "Shop", "Inventory", "Settings" }
local pages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}
local current = "Shop"

local function setTab(name: string)
	current = name
	for _, tab in TABS do
		pages[tab].Visible = tab == name
		tabButtons[tab].BackgroundColor3 = if tab == name then ACCENT else CARD
	end
end

local function turnTab(step: number)
	local at = table.find(TABS, current) :: number
	setTab(TABS[(at - 1 + step) % #TABS + 1])
end

-- Plain Activated on purpose: the highlight doesn't stop on the tabs, LB / RB turn them.
for index, name in TABS do
	local tab = button("Tab" .. name, name, UDim2.fromOffset(130, 36), UDim2.new(0, 90 + index * 115, 0, 30), window)
	tabButtons[name] = tab
	tab.Activated:Connect(function()
		setTab(name)
	end)
	pages[name] = frame(name, UDim2.new(1, -30, 1, -130), UDim2.new(0.5, 0, 0.5, 10), window)
end

local previous = button("Previous", "<", UDim2.fromOffset(40, 36), UDim2.new(0, 70, 0, 30), window)
local nextTab = button("Next", ">", UDim2.fromOffset(40, 36), UDim2.new(0, 530, 0, 30), window)
-- (named Close: the highlight leaves it out, B presses it)
local close = button("Close", "X", UDim2.fromOffset(40, 36), UDim2.new(1, -30, 0, 30), window, BAD)
local tip = label("Tip", "", UDim2.new(1, -40, 0, 40), UDim2.new(0.5, 0, 1, -32), window)

Gamepad.click(previous, function()
	turnTab(-1)
end)
Gamepad.click(nextTab, function()
	turnTab(1)
end)
Gamepad.click(close, function()
	window.Visible = false
end)

-- what the highlight (or the mouse) is on says what it is
local function describe(object: GuiObject, text: string)
	object:SetAttribute("Tip", text)
	object.MouseEnter:Connect(function()
		tip.Text = text
	end)
end

----------------------------------------------------------------------------------------------------
-- Shop: a grid of cards

local shop = pages.Shop
local inventoryList -- filled below

local function addToInventory(name: string)
	table.insert(bought, name)
	local row = button(`Item{#bought}`, name, UDim2.new(1, -16, 0, 40), UDim2.new(), inventoryList)
	row.LayoutOrder = #bought
	describe(row, `{name}: press to use it`)
	Gamepad.click(row, function()
		say(`You used {name}`)
		Gamepad.vibrate("Hit")
	end)
end

local ITEMS = {
	{ "Sword", 120 },
	{ "Shield", 90 },
	{ "Bow", 110 },
	{ "Potion", 30 },
	{ "Boots", 70 },
	{ "Magic Ring", 250 },
}
for index, item in ITEMS do
	local name, price = item[1], item[2]
	local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
	local card = button(
		name,
		`{name}\n{price} coins`,
		UDim2.fromOffset(180, 90),
		UDim2.fromOffset(105 + column * 200, 55 + row * 105),
		shop
	)
	describe(card, `Buy a {name} for {price} coins`)
	Gamepad.click(card, function()
		if coins < price then
			say("Not enough coins")
			Gamepad.vibrate("Hurt")
			return
		end
		coins -= price
		showCoins()
		addToInventory(name)
		say(`Bought {name}`)
		Gamepad.vibrate("Reward")
	end)
end

local sellAll = button("SellAll", "Sell all", UDim2.fromOffset(160, 40), UDim2.new(0.5, 0, 1, -24), shop, GOOD)
Gamepad.click(sellAll, function()
	local money = 0
	for _, child in inventoryList:GetChildren() do
		if child:IsA("TextButton") then
			money += 25
			child:Destroy()
		end
	end
	table.clear(bought)
	coins += money
	showCoins()
	say(if money > 0 then `Sold everything for {money} coins` else "Nothing to sell")
end)

----------------------------------------------------------------------------------------------------
-- Inventory: a long list that scrolls by itself

inventoryList = make("ScrollingFrame", {
	Name = "List",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
}, pages.Inventory)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, inventoryList)
for index = 1, 14 do
	addToInventory(`Apple #{index}`)
end

----------------------------------------------------------------------------------------------------
-- Settings: rows that left / right change, rebinding, vibrations

local settings = pages.Settings

-- A row the highlight stops on: left / right (and the two small buttons, for the mouse) step it.
local function choiceRow(name: string, y: number, text: () -> string, step: (number) -> ()): Frame
	local row = frame(name, UDim2.new(1, -20, 0, 44), UDim2.new(0.5, 0, 0, y), settings, CARD)
	local value = label("Value", "", UDim2.new(1, -120, 1, 0), UDim2.fromScale(0.5, 0.5), row)
	local function change(by: number)
		step(by)
		value.Text = text()
	end
	value.Text = text()
	for sign, x in { [-1] = 0, [1] = 1 } do
		local small = button(
			if sign < 0 then "Less" else "More",
			if sign < 0 then "-" else "+",
			UDim2.fromOffset(36, 32),
			UDim2.new(x, if x == 0 then 30 else -30, 0.5, 0),
			row,
			ACCENT
		)
		small.Activated:Connect(function()
			change(sign)
		end)
	end
	Gamepad.item(row, {
		Step = change,
		Press = function()
			change(1)
		end,
	})
	return row
end

local volume = 7
describe(
	choiceRow("Volume", 28, function()
		return `Volume: {volume} / 10`
	end, function(by)
		volume = math.clamp(volume + by, 0, 10)
	end),
	"Left / right changes it"
)

local STYLES = { "Automatic", "Xbox", "PlayStation" }
local style = 1
describe(
	choiceRow("Icons", 80, function()
		return `Controller icons: {STYLES[style]}`
	end, function(by)
		style = (style - 1 + by) % #STYLES + 1
		Gamepad.setStyle(style)
	end),
	"Which controller's buttons are drawn"
)

-- rebinding the dash
local rebind = button("Rebind", "Dash button", UDim2.new(1, -150, 0, 44), UDim2.new(0.5, -65, 0, 132), settings)
local shownKey = label("Key", "", UDim2.fromOffset(60, 40), UDim2.new(1, -105, 0, 132), settings)
local reset = button("ResetKeys", "Reset", UDim2.fromOffset(70, 44), UDim2.new(1, -45, 0, 132), settings)
local saved = label("Saved", "", UDim2.new(1, -20, 0, 24), UDim2.new(0.5, 0, 0, 172), settings)
saved.TextSize = 14
describe(rebind, "Press it, then the button or key you want for Dash")
describe(reset, "Back to the starting keys")

local function showBinding()
	-- the button's picture, and the keyboard key beside it
	local pad = Binds.Gamepad.Dash
	shownKey.Text = if pad then "" else "None"
	Gamepad.show(shownKey, pad)
	rebind.Text = `Dash button (keyboard: {Binds.label("Dash")})`
	local parts = {}
	for name, value in Gamepad.save() do
		table.insert(parts, `{name}="{value}"`)
	end
	saved.Text = `Gamepad.save(): {if #parts > 0 then table.concat(parts, ", ") else "nothing changed"}`
end

local function stopWaiting()
	-- a moment later, so that the button just pressed doesn't act as well
	task.defer(function()
		Binds.Capturing = false
		showBinding()
	end)
end

Gamepad.click(rebind, function()
	Binds.Capturing = true -- nothing else reacts meanwhile
	rebind.Text = "Press a button or a key... (B cancels)"
end)
Gamepad.click(reset, function()
	Gamepad.load({})
	showBinding()
end)

UserInputService.InputBegan:Connect(function(input)
	if not Binds.Capturing then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.Escape then
		stopWaiting()
	elseif input.UserInputType == Enum.UserInputType.Keyboard and not Binds.Reserved[key] then
		Gamepad.bindKeys("Dash", { key })
		stopWaiting()
	elseif Binds.GamepadLabels[key] and not Binds.ReservedPad[key] then
		Gamepad.bind("Dash", key)
		stopWaiting()
	end
end)

-- vibrations
label("VibrationTitle", "Vibration", UDim2.fromOffset(200, 24), UDim2.new(0.5, 0, 0, 205), settings)
for index, kind in { "Hit", "Crit", "Blast", "Hurt", "Reward" } do
	local test = button(kind, kind, UDim2.fromOffset(104, 40), UDim2.fromOffset(62 + (index - 1) * 116, 243), settings)
	describe(test, `Gamepad.vibrate("{kind}")`)
	Gamepad.click(test, function()
		Gamepad.vibrate(kind)
		say(`Vibration: {kind}`)
	end)
end

----------------------------------------------------------------------------------------------------
-- The HUD

local function open(tab: string)
	setTab(tab)
	window.Visible = true
end

for index, entry in
	{
		{ "Shop", Enum.KeyCode.ButtonY },
		{ "Inventory", Enum.KeyCode.ButtonX },
		{ "Settings", Enum.KeyCode.DPadDown },
	}
do
	local tab, key = entry[1], entry[2]
	local hud = button(tab, tab, UDim2.fromOffset(140, 52), UDim2.new(0.5, (index - 2) * 156, 1, -110), gui)
	Gamepad.click(hud, function()
		open(tab)
	end)
	Gamepad.hotkey(hud, key) -- its picture appears on the button
end

-- the help line: pictures of the buttons, never their names
local help = frame("Help", UDim2.fromOffset(700, 34), UDim2.new(0.5, 0, 1, -48), gui)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, help)

local function drawHelp()
	for _, child in help:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local entries = {
		{ Enum.KeyCode.ButtonA, "Select" },
		{ Enum.KeyCode.ButtonB, "Back" },
		{ Enum.KeyCode.ButtonL1, "" },
		{ Enum.KeyCode.ButtonR1, "Tabs" },
		{ Binds.Gamepad.Dash, "Dash" },
	}
	for index, entry in entries do
		local code, words = entry[1], entry[2]
		if not code then
			continue
		end
		local icon = Gamepad.icon(code, 28)
		icon.LayoutOrder = index * 2
		icon.Parent = help
		if words ~= "" then
			local text = label("Words", words, UDim2.fromOffset(70, 28), UDim2.new(), help)
			text.TextXAlignment = Enum.TextXAlignment.Left
			text.LayoutOrder = index * 2 + 1
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Actions, the window's buttons, tooltips

Gamepad.action("Dash", {
	Name = "Dash",
	Keys = { Enum.KeyCode.Q },
	Pad = Enum.KeyCode.ButtonL3,
	Pressed = function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			root.AssemblyLinearVelocity = root.CFrame.LookVector * 90 + Vector3.new(0, 15, 0)
			Gamepad.vibrate("Hit")
			say("Dash!")
		end
	end,
})

-- while the window is shown it has the controller
Gamepad.screen(window, {
	Back = close,
	Hotkeys = {
		[Enum.KeyCode.ButtonL1] = previous,
		[Enum.KeyCode.ButtonR1] = nextTab,
		[Enum.KeyCode.ButtonX] = sellAll, -- only while the shop shows it
	},
})

Gamepad.start({
	Focus = function(object)
		if Gamepad.using() then
			tip.Text = if object then object:GetAttribute("Tip") or "" else ""
		end
	end,
})

-- the pictures and key names follow rebinding and the icon style
Binds.OnChanged(function()
	drawHelp()
	showBinding()
end)
setTab("Shop")
drawHelp()
showBinding()
say("Press Y for the shop (or click it)")
