--!nocheck
--[[
	A game's actions, each with its keyboard keys and its gamepad button, which the player may change.

		Binds.add({ Id = "Dash", Name = "Dash", Keys = { Enum.KeyCode.Q }, Pad = Enum.KeyCode.ButtonX, When = "Run" })
		if Binds.matches(input, "Dash") then ... end      -- in InputBegan / InputEnded
		Binds.isDown("Dash")                              -- held right now?
		Binds.assignPad("Dash", Enum.KeyCode.ButtonY)     -- the player's choice; returns what to save
		Binds.apply(saved)                                -- saved: { [id] = "Q,E", ["Pad_" .. id] = "ButtonY" }
		Binds[id] is the list of its keys now, Binds.Gamepad[id] its button.

	When: where the action is used; two may share a key or button only when they are never used at the same time
	(nil: everywhere).
]]
local UserInputService = game:GetService("UserInputService")

local Device = require(script.Parent.Device)

local Binds = {
	List = {},
	-- the gamepad button of each action
	Gamepad = {} :: { [string]: Enum.KeyCode },

	-- the buttons' names (Device)
	GamepadLabels = Device.Labels,
	PlayStationLabels = Device.PlayStationLabels,
	usingGamepad = Device.using,
	isPlayStation = Device.isPlayStation,
	setPadStyle = Device.setStyle,
	buttonName = Device.buttonName,

	-- true while a settings screen waits for a key: nothing else happens meanwhile
	Capturing = false,
	-- true while a screen has the gamepad's buttons: no action takes them then
	PadScreen = false,

	-- the buttons with a fixed use (and Roblox's own): no action may take them
	ReservedPad = {
		[Enum.KeyCode.ButtonA] = true,
		[Enum.KeyCode.ButtonB] = true,
		[Enum.KeyCode.ButtonStart] = true,
		[Enum.KeyCode.ButtonSelect] = true,
		[Enum.KeyCode.Thumbstick1] = true,
		[Enum.KeyCode.Thumbstick2] = true,
	},
	-- keys that move the character or open the chat: no action may take them
	Reserved = {
		[Enum.KeyCode.Unknown] = true,
		[Enum.KeyCode.Escape] = true,
		[Enum.KeyCode.Slash] = true,
		[Enum.KeyCode.Space] = true,
		[Enum.KeyCode.W] = true,
		[Enum.KeyCode.A] = true,
		[Enum.KeyCode.S] = true,
		[Enum.KeyCode.D] = true,
		[Enum.KeyCode.Up] = true,
		[Enum.KeyCode.Down] = true,
		[Enum.KeyCode.Left] = true,
		[Enum.KeyCode.Right] = true,
	},
}

local live = Binds :: any
local MAX_KEYS = 3
local SHORT = {
	Zero = "0",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
	LeftControl = "Ctrl",
	RightControl = "Ctrl",
	LeftShift = "Shift",
	RightShift = "Shift",
	LeftAlt = "Alt",
	RightAlt = "Alt",
	Return = "Enter",
}

local listeners: { () -> () } = {}
local applied: { [string]: string }? = nil -- the saved keys, as last given to Binds.apply

local function changed()
	for _, listener in listeners do
		task.spawn(listener)
	end
end
Device.onStyle(changed)

function Binds.OnChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function Binds.get(id: string): any
	for _, entry in Binds.List do
		if entry.Id == id then
			return entry
		end
	end
	return nil
end

-- The saved text of a list of keys.
function Binds.encode(keys: { Enum.KeyCode }): string
	local names = {}
	for _, key in keys do
		table.insert(names, key.Name)
	end
	return table.concat(names, ",")
end

-- The keys a saved text names ("" : none); nil when it isn't one.
function Binds.decode(text: any): { Enum.KeyCode }?
	if type(text) ~= "string" then
		return nil
	end
	local keys = {}
	for name in string.gmatch(text, "[^,]+") do
		local ok, key = pcall(function()
			return (Enum.KeyCode :: any)[name]
		end)
		if not ok or typeof(key) ~= "EnumItem" or Binds.Reserved[key] or #keys >= MAX_KEYS then
			return nil
		end
		table.insert(keys, key)
	end
	return keys
end

-- The gamepad button a saved text names (false for "": none); nil when it isn't one.
function Binds.decodePad(text: any): any
	if type(text) ~= "string" then
		return nil
	end
	if text == "" then
		return false
	end
	local ok, button = pcall(function()
		return (Enum.KeyCode :: any)[text]
	end)
	if not ok or typeof(button) ~= "EnumItem" or not Binds.GamepadLabels[button] or Binds.ReservedPad[button] then
		return nil
	end
	return button
end

-- A new action (or new defaults for one there is).
function Binds.add(entry: { Id: string, Name: string?, Keys: { Enum.KeyCode }?, Pad: Enum.KeyCode?, When: string? })
	local made = {
		Id = entry.Id,
		Name = entry.Name or entry.Id,
		Keys = entry.Keys or {},
		Pad = entry.Pad,
		When = entry.When,
	}
	local old = Binds.get(entry.Id)
	if old then
		Binds.List[table.find(Binds.List, old)] = made
	else
		table.insert(Binds.List, made)
	end
	-- (the player's saved choice stands, when it was loaded before the action was added)
	live[made.Id] = Binds.decode(applied and applied[made.Id]) or table.clone(made.Keys)
	local button = Binds.decodePad(applied and applied["Pad_" .. made.Id])
	if button == nil then
		button = made.Pad
	end
	Binds.Gamepad[made.Id] = button or nil
end

-- Sets every action from the saved keys (an action that has none saved gets the ones it starts with).
function Binds.apply(saved: { [string]: string }?)
	applied = saved
	for _, entry in Binds.List do
		local keys = Binds.decode(saved and saved[entry.Id])
		live[entry.Id] = keys or table.clone(entry.Keys)
		local button = Binds.decodePad(saved and saved["Pad_" .. entry.Id])
		if button == nil then
			button = entry.Pad
		end
		Binds.Gamepad[entry.Id] = button or nil
	end
	changed()
end

-- What differs from the starting keys, as Binds.apply takes it.
function Binds.save(): { [string]: string }
	local saved = {}
	for _, entry in Binds.List do
		local text = Binds.encode(live[entry.Id])
		if text ~= Binds.encode(entry.Keys) then
			saved[entry.Id] = text
		end
		local button = Binds.Gamepad[entry.Id]
		if button ~= entry.Pad then
			saved["Pad_" .. entry.Id] = if button then button.Name else ""
		end
	end
	return saved
end

-- Gives an action these keys. Another action used at the same time loses them; if that leaves it without any, it gets
-- the key this one had. Returns what changed, to save: { Id, Keys = text, or nil for the ones it starts with }.
function Binds.assign(id: string, keys: { Enum.KeyCode }): { { Id: string, Keys: string? } }
	local mine = Binds.get(id)
	if not mine then
		return {}
	end
	local before = live[id]
	local spare = before[1]
	if spare and table.find(keys, spare) then
		spare = nil
	end
	local sets = { { Entry = mine, Keys = table.clone(keys) } }
	for _, other in Binds.List do
		if other == mine or (other.When ~= nil and mine.When ~= nil and other.When ~= mine.When) then
			continue
		end
		local left = {}
		for _, key in live[other.Id] do
			if not table.find(keys, key) then
				table.insert(left, key)
			end
		end
		if #left < #live[other.Id] then
			if #left == 0 and spare then
				left, spare = { spare }, nil
			end
			table.insert(sets, { Entry = other, Keys = left })
		end
	end

	local changes = {}
	for _, set in sets do
		live[set.Entry.Id] = set.Keys
		local text = Binds.encode(set.Keys)
		table.insert(changes, {
			Id = set.Entry.Id,
			Keys = if text == Binds.encode(set.Entry.Keys) then nil else text,
		})
	end
	changed()
	return changes
end

-- Gives an action this gamepad button. Another action used at the same time takes the one this had. Returns what
-- changed, to save: { Id = "Pad_" .. action, Keys = the button's name ("": none), or nil for the one it starts with }.
function Binds.assignPad(id: string, button: Enum.KeyCode?): { { Id: string, Keys: string? } }
	local mine = Binds.get(id)
	if not mine then
		return {}
	end
	local spare = Binds.Gamepad[id]
	if spare == button then
		spare = nil
	end
	local sets = { { Entry = mine, Button = button } }
	for _, other in Binds.List do
		local apart = other.When ~= nil and mine.When ~= nil and other.When ~= mine.When
		if other ~= mine and not apart and button and Binds.Gamepad[other.Id] == button then
			table.insert(sets, { Entry = other, Button = spare })
			spare = nil
		end
	end

	local changes = {}
	for _, set in sets do
		Binds.Gamepad[set.Entry.Id] = set.Button
		local saved: string? = if set.Button == set.Entry.Pad then nil elseif set.Button then set.Button.Name else ""
		table.insert(changes, { Id = "Pad_" .. set.Entry.Id, Keys = saved })
	end
	changed()
	return changes
end

local function keyName(key: Enum.KeyCode): string
	return SHORT[key.Name] or key.Name
end

-- "Q / Shift", or "None".
function Binds.label(id: string): string
	local names = {}
	for _, key in live[id] or {} do
		local name = keyName(key)
		if not table.find(names, name) then
			table.insert(names, name)
		end
	end
	return if #names > 0 then table.concat(names, " / ") else "None"
end

-- The gamepad button's name, or "None".
function Binds.padLabel(id: string): string
	local button = Binds.Gamepad[id]
	return if button then Device.buttonName(button) else "None"
end

-- The first key alone, for a small corner of a button ("" without one).
function Binds.short(id: string): string
	local keys = live[id]
	return if keys and keys[1] then keyName(keys[1]) else ""
end

-- The first key itself (Unknown without one).
function Binds.first(id: string): Enum.KeyCode
	local keys = live[id]
	return keys and keys[1] or Enum.KeyCode.Unknown
end

-- True if the input is the keyboard key or gamepad button of `action`.
function Binds.matches(input: InputObject, action: string): boolean
	if Binds.Capturing then
		return false
	end
	local keys = live[action]
	if keys and table.find(keys, input.KeyCode) then
		return true
	end
	local button = Binds.Gamepad[action]
	return button ~= nil and input.KeyCode == button and not Binds.PadScreen
end

-- True while a key or gamepad button of `action` is held.
function Binds.isDown(action: string): boolean
	for _, key in live[action] or {} do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	local button = Binds.Gamepad[action]
	if button ~= nil then
		for _, gamepad in UserInputService:GetConnectedGamepads() do
			if UserInputService:IsGamepadButtonDown(gamepad, button) then
				return true
			end
		end
	end
	return false
end

return Binds
