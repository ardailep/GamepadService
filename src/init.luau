--!nocheck
--[[
	GamepadService: a game's gamepad support (client). A package, the same in every project.

	There is no Roblox UI selection: every action has a button of its own, its picture drawn at the top right of the
	button on the screen it presses (Xbox or PlayStation, whichever is plugged in), and lists have a highlight that the
	d-pad or the left stick moves and A presses.

		local Gamepad = require("@Packages/GamepadService")

	Buttons on the screen
		Gamepad.click(button, press)              -- instead of button.Activated:Connect(press)
		Gamepad.item(object, { Press = fn?, Step = fn(step)? })   -- something else the highlight can stop on
		Gamepad.hotkey(button, Enum.KeyCode.ButtonX, press?)      -- X presses it; returns a function that undoes it
		Gamepad.hotkey(button, "Dash")            -- the same with an action's button (follows rebinding)
		Gamepad.screen(frame, { Back = button or fn, Hotkeys = { [code] = button } })
		                                          -- while the frame is shown: highlight over it, A presses, B back
	Actions and key bindings (Binds)
		Gamepad.action("Dash", { Name = "Dash", Keys = { Enum.KeyCode.Q }, Pad = Enum.KeyCode.ButtonX,
			Pressed = fn, Released = fn, Enabled = fn -> boolean })
		Gamepad.bind("Dash", Enum.KeyCode.ButtonY)    Gamepad.bindKeys("Dash", { Enum.KeyCode.F })
		Gamepad.isDown("Dash")    Gamepad.save() -> what to keep    Gamepad.load(saved)
	The pad
		Gamepad.using()    Gamepad.isPlayStation()    Gamepad.setStyle(1 auto / 2 Xbox / 3 PlayStation)
		Gamepad.icon(code, size) -> the button's picture    Gamepad.show(textLabel, code?) (the picture for a name)
		Gamepad.vibrate("Hit" / "Crit" / "Blast" / "Hurt" / "Reward")

	A game with screens of its own tells Gamepad.start(options) what has the pad:
		Screen = fn -> state?      state = Gamepad.state(name, root), with Gamepad.bindState(state, code, button, run?);
		                           also Shown = { Key, Target } (a picture only), NoList (no highlight),
		                           Prefer = fn(item) (where the highlight starts), Follow (look again when the
		                           highlight moves), Light = true (a small box over the game: only the buttons it
		                           has are its, the rest and both sticks stay the game's),
		                           Extra = fn(cursor, add) (pictures that go with the highlight)
		Hud = fn(add)              the pictures with no screen up: add(code, button)
		Blocked = fn -> boolean    nothing reacts meanwhile (a dialog)
		Press = fn(button)         pressing a button no press was registered for
		Pressable = fn(button)     whether the highlight stops on such a button
		Listed = fn(object)        false keeps an object out of the highlight
		Sound = fn                 the click, before a registered press
		Focus = fn(object?)        what the highlight is on (tooltips)
		Input = fn(input, processed)   the game's own keys, for what no screen took
		NoSelection = true         Roblox's own UI selection stays off altogether
		Debug = true               in Studio, prints to the Output what the pictures are drawn for
]]
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RobloxGamepad = game:GetService("GamepadService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Binds = require(script.Binds)
local Device = require(script.Device)
local Icons = require(script.Icons)

local K = Enum.KeyCode

local DPAD = {
	[K.DPadUp] = Vector2.new(0, -1),
	[K.DPadDown] = Vector2.new(0, 1),
	[K.DPadLeft] = Vector2.new(-1, 0),
	[K.DPadRight] = Vector2.new(1, 0),
}
-- never under the highlight: only there to close or to be pressed by a finger
local NOT_LISTED = { Close = true, Cancel = true, Blocker = true, Dim = true }
local LOOK_EVERY = 0.1
local OTHER_ROW = 3 -- when the highlight's object is gone: a row away counts this much more than a place along the row
local BADGE = 34 -- pixels
local LAYER_NAME = "PadHints" -- a game that hides its other screens must keep this one
local LAYER_ORDER = 100000 -- over everything of the game, so the buttons always show
local SCROLL_SPEED = 900 -- pixels a second, the right stick held all the way
local SCROLL_STEP = 0.3 -- of the list's height, for a direction with nothing to stop on
local HIGHLIGHT = Color3.fromRGB(255, 214, 90)
local JUMP_ACTION = "PadScreenNoJump"
local WALK_ACTION = "PadScreenNoWalk"
local PUSHED, AT_REST = 0.6, 0.3 -- how far over the left stick is for a step, and let go
local REPEAT_AFTER, REPEAT_EVERY = 0.38, 0.11 -- a direction kept down steps again (seconds)

-- the shake in the hand: Roblox's own waveforms (Enum.HapticEffectType). Every: no sooner than this after the last of
-- its kind, so fast weapons don't keep the hand buzzing
local KINDS = {
	Hit = { Effect = "UIClick", Every = 0.35 },
	Crit = { Effect = "GameplayCollision", Every = 0.35 },
	Blast = { Effect = "GameplayExplosion", Every = 0.4 },
	Hurt = { Effect = "GameplayCollision", Every = 0.3 },
	Reward = { Effect = "UINotification", Every = 1 },
}

local Gamepad = {
	Binds = Binds,
	Device = Device,
	Icons = Icons,
	-- object -> { Press = fn?, Step = fn(step)? } (let go when the object is destroyed)
	Items = {} :: { [Instance]: any },

	using = Device.using,
	isPlayStation = Device.isPlayStation,
	setStyle = Device.setStyle,
	buttonName = Device.buttonName,
	icon = Icons.badge,
	show = Icons.show,

	bind = Binds.assignPad,
	bindKeys = Binds.assign,
	isDown = Binds.isDown,
	matches = Binds.matches,
	save = Binds.save,
	load = Binds.apply,
}

local options = {} -- Gamepad.start
local started = false
local actions = {} -- [id] = { Pressed, Released, Enabled }
local hotkeys = {} -- { Button, Key = KeyCode | action id, Press? }
local screens = {} -- { Root, Options }, the last one added on top

local layer: ScreenGui
local highlight: Frame

local current = nil -- the screen as last looked at (a state)
local cursor: GuiObject? = nil
local cursorAt = Vector2.zero
local badges: { [string]: { Object: GuiObject, Target: GuiObject, Pad: string } } = {}
local stick = 0
local leftStick = Vector2.zero
local pushed: Enum.KeyCode? = nil -- the way the left stick made its step; nil once let go
local holding: Enum.KeyCode? = nil -- the direction that is kept down, and when it steps again
local stepAt = 0

----------------------------------------------------------------------------------------------------
-- What is on the screen

local function playerGui(): Instance?
	local player = Players.LocalPlayer
	return player and player:FindFirstChild("PlayerGui")
end

-- Visible, with everything it is in (and its ScreenGui on).
function Gamepad.shown(object: Instance?): boolean
	local top = playerGui()
	while object and object ~= top do
		if object:IsA("GuiObject") and not object.Visible then
			return false
		elseif object:IsA("LayerCollector") and not object.Enabled then
			return false
		end
		object = object.Parent
	end
	return object ~= nil
end
local shown = Gamepad.shown

-- The shown object of this name under `root`.
function Gamepad.find(root: Instance?, name: string): GuiObject?
	if not root then
		return nil
	end
	local direct = root:FindFirstChild(name)
	if direct and direct:IsA("GuiObject") and shown(direct) then
		return direct
	end
	for _, object in root:GetDescendants() do
		if object.Name == name and object:IsA("GuiObject") and shown(object) then
			return object
		end
	end
	return nil
end

function Gamepad.press(button: GuiObject?)
	if not button or (button:IsA("GuiButton") and not button.Interactable) then
		return
	end
	local registered = Gamepad.Items[button]
	if registered and registered.Press then
		if options.Sound then
			options.Sound()
		end
		registered.Press()
	elseif button:IsA("GuiButton") and options.Press then
		options.Press(button)
	end
end
local press = Gamepad.press

----------------------------------------------------------------------------------------------------
-- A screen's state

function Gamepad.state(name: string, root: Instance): any
	return { Name = name, Root = root, Binds = {}, Items = {}, Taken = {} }
end

-- A button of the screen's own: pressed by `key`, with its picture on `target`.
function Gamepad.bindState(state: any, key: Enum.KeyCode, target: GuiObject?, run: (() -> ())?)
	if not target and not run then
		return
	end
	state.Binds[key] = {
		Target = target,
		Run = run or function()
			press(target)
		end,
	}
	if target then
		state.Taken[target] = true
	end
end

-- The highlight stops on it.
local function listItems(state: any)
	for _, object in state.Root:GetDescendants() do
		if not object:IsA("GuiObject") or state.Taken[object] or NOT_LISTED[object.Name] then
			continue
		end
		if options.Listed and options.Listed(object) == false then
			continue
		end
		local button = object:IsA("GuiButton")
		if
			(Gamepad.Items[object] or (button and options.Pressable and options.Pressable(object)))
			and (not button or object.Interactable)
			and shown(object)
		then
			table.insert(state.Items, object)
		end
	end
end

-- the pad button of a hotkey now (nil: its action has none)
local function keyOf(entry: any): Enum.KeyCode?
	return if type(entry.Key) == "string" then Binds.Gamepad[entry.Key] else entry.Key
end

local function pressHotkey(entry: any)
	if entry.Press then
		if entry.Button:IsA("GuiButton") and not entry.Button.Interactable then
			return
		end
		if options.Sound then
			options.Sound()
		end
		entry.Press()
	else
		press(entry.Button)
	end
end

-- the state of the topmost shown screen registered with Gamepad.screen
local function ownScreen(): any
	for index = #screens, 1, -1 do
		local screen = screens[index]
		if not shown(screen.Root) then
			continue
		end
		local state = Gamepad.state(screen.Root.Name, screen.Root)
		local back = screen.Options.Back
		if type(back) == "function" then
			Gamepad.bindState(state, K.ButtonB, nil, back)
		elseif back and shown(back) then
			Gamepad.bindState(state, K.ButtonB, back)
		end
		for key, button in screen.Options.Hotkeys or {} do
			if shown(button) then
				Gamepad.bindState(state, key, button)
			end
		end
		return state
	end
	return nil
end

local function look(): any
	local state = options.Screen and options.Screen() or ownScreen()
	if not state then
		return nil
	end
	for _, entry in hotkeys do
		local key = keyOf(entry)
		if key and entry.Button:IsDescendantOf(state.Root) and shown(entry.Button) then
			Gamepad.bindState(state, key, entry.Button, function()
				pressHotkey(entry)
			end)
		end
	end
	if not state.NoList then
		listItems(state)
	end
	return state
end

-- The highlight's object (nil with no screen up).
function Gamepad.cursor(): GuiObject?
	return cursor
end

----------------------------------------------------------------------------------------------------
-- The highlight over a list

local function centre(object: GuiObject): Vector2
	return object.AbsolutePosition + object.AbsoluteSize / 2
end

-- Scrolls every list it is in until it shows.
local function reveal(object: GuiObject)
	local top = playerGui()
	local list = object.Parent
	while list and list ~= top do
		if list:IsA("ScrollingFrame") then
			local from = object.AbsolutePosition - list.AbsolutePosition
			local past = from + object.AbsoluteSize - list.AbsoluteWindowSize
			local x = if from.X < 0 then from.X elseif past.X > 0 then past.X else 0
			local y = if from.Y < 0 then from.Y elseif past.Y > 0 then past.Y else 0
			list.CanvasPosition += Vector2.new(x, y)
		end
		list = list.Parent
	end
end

local function highlightOn(object: GuiObject?, scrolls: boolean?)
	cursor = object
	if object then
		if scrolls then
			reveal(object)
		end
		cursorAt = centre(object)
	end
end

-- Where the highlight starts, or goes when what it was on is gone.
local function settle(state: any)
	if cursor and table.find(state.Items, cursor) then
		cursorAt = centre(cursor)
		return
	end
	local same = cursor ~= nil and cursor:IsDescendantOf(state.Root)
	local best, score = nil, math.huge
	for _, item in state.Items do
		-- a new screen starts at the top left (by the corners: a tall card's middle is lower than its neighbours')
		local corner = item.AbsolutePosition
		-- (gone from a row: the one beside it, a card's neighbour, before one on another row)
		local delta = centre(item) - cursorAt
		local value = if same
			then math.abs(delta.X) + OTHER_ROW * math.abs(delta.Y)
			else math.round(corner.Y / 8) * 100000 + corner.X
		if not same and state.Prefer and not state.Prefer(item) then
			value += 1e9
		end
		if value < score then
			best, score = item, value
		end
	end
	highlightOn(best)
end

-- The list the screen scrolls: the one the highlight is in, else the first there is.
local function scrollList(): ScrollingFrame?
	local function scrolls(list: Instance): boolean
		return list:IsA("ScrollingFrame") and shown(list) and list.AbsoluteCanvasSize.Y > list.AbsoluteWindowSize.Y + 2
	end
	local over: Instance? = cursor
	while over and over ~= current.Root do
		if scrolls(over) then
			return over :: ScrollingFrame
		end
		over = over.Parent
	end
	for _, list in current.Root:GetDescendants() do
		if scrolls(list) then
			return list
		end
	end
	return nil
end

-- Nothing that way to stop on: the list goes on by itself.
local function scrollOn(direction: Vector2)
	local list = if direction.Y ~= 0 then scrollList() else nil
	if list then
		list.CanvasPosition += Vector2.new(0, direction.Y * list.AbsoluteWindowSize.Y * SCROLL_STEP)
	end
end

local function move(direction: Vector2)
	if not current then
		return
	end
	if not cursor then
		scrollOn(direction)
		return
	end
	local from = centre(cursor)
	local best, score = nil, math.huge
	for _, item in current.Items do
		local delta = centre(item) - from
		local ahead = delta:Dot(direction)
		if item ~= cursor and ahead > 4 then
			local value = ahead + 2.5 * math.abs(delta.X * direction.Y - delta.Y * direction.X)
			if value < score then
				best, score = item, value
			end
		end
	end
	if best then
		highlightOn(best, true)
	else
		scrollOn(direction)
	end
end

----------------------------------------------------------------------------------------------------
-- Drawing

-- Where an object is in the layer (which covers the whole screen, the top bar too).
local function screenPosition(object: GuiObject): Vector2
	-- both measured from the same corner, whatever their ScreenGuis do about the top bar
	return object.AbsolutePosition - layer.AbsolutePosition
end

-- Shown, and not scrolled out of a list.
local function onScreen(object: GuiObject): boolean
	if not shown(object) then
		return false
	end
	local top = playerGui()
	local at = centre(object)
	local list = object.Parent
	while list and list ~= top do
		if list:IsA("ScrollingFrame") then
			local from, to = list.AbsolutePosition, list.AbsolutePosition + list.AbsoluteWindowSize
			if at.X < from.X or at.Y < from.Y or at.X > to.X or at.Y > to.Y then
				return false
			end
		end
		list = list.Parent
	end
	return true
end

-- The pictures there should be now: { [id] = { Key, Target, Shift } }.
local function wanted(): { [string]: any }
	local found, onIt, used = {}, {}, {}
	local hud = false
	local function add(key: Enum.KeyCode?, target: GuiObject?)
		-- (a light box's buttons are its own, whatever the HUD has on them)
		if key and target and not (hud and current and current.Binds[key]) then
			-- two on one button stand side by side
			local shift = onIt[target] or 0
			onIt[target] = shift + 1
			used[key] = (used[key] or 0) + 1
			found[`{key.Name}_{used[key]}`] = { Key = key, Target = target, Shift = shift }
		end
	end
	if current then
		for key, bound in current.Binds do
			add(key, bound.Target)
		end
		if current.Shown then
			add(current.Shown.Key, current.Shown.Target)
		end
		if current.Extra then
			current.Extra(cursor, add)
		end
		-- (no A on what is only there to be read about)
		local registered = cursor and Gamepad.Items[cursor]
		if cursor and not current.Binds[K.ButtonA] and (not registered or next(registered) ~= nil) then
			add(K.ButtonA, cursor)
		end
		if not current.Light then
			return found
		end
	end
	hud = true

	-- no screen: on the buttons of the HUD
	if options.Hud then
		options.Hud(add)
	end
	for _, entry in hotkeys do
		if shown(entry.Button) then
			add(keyOf(entry), entry.Button)
		end
	end
	return found
end

local function drawBadges()
	local now = wanted()
	-- another kind of pad has other pictures: they are drawn again
	local pad = if Device.isPlayStation() then "ps" else "xbox"
	for id, badge in badges do
		local want = now[id]
		if not want or want.Target ~= badge.Target or badge.Pad ~= pad then
			badge.Object:Destroy()
			badges[id] = nil
		end
	end
	for id, want in now do
		local badge = badges[id]
		if not badge then
			local object = Icons.badge(want.Key, BADGE)
			object.AnchorPoint = Vector2.new(0.5, 0.5)
			object.ZIndex = 3
			object.Parent = layer
			badge = { Object = object, Target = want.Target, Pad = pad }
			badges[id] = badge
		end
		local target = badge.Target
		badge.Object.Visible = onScreen(target)
		-- on its top right corner, kept on the screen (the top bar's buttons touch the edge)
		local at = screenPosition(target) + Vector2.new(target.AbsoluteSize.X - want.Shift * BADGE, 0)
		badge.Object.Position = UDim2.fromOffset(at.X, math.max(at.Y, BADGE / 2))
	end
end

local function drawHighlight()
	local target = current and cursor
	highlight.Visible = target ~= nil and onScreen(target)
	if highlight.Visible then
		local at = screenPosition(target)
		highlight.Position = UDim2.fromOffset(at.X - 3, at.Y - 3)
		highlight.Size = UDim2.fromOffset(target.AbsoluteSize.X + 6, target.AbsoluteSize.Y + 6)
	end
end

local function buildLayer()
	layer = Instance.new("ScreenGui")
	layer.Name = LAYER_NAME
	layer.ResetOnSpawn = false
	layer.IgnoreGuiInset = true
	layer.DisplayOrder = LAYER_ORDER
	layer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	highlight = Instance.new("Frame")
	highlight.Name = "Highlight"
	highlight:SetAttribute("SkinPart", true)
	highlight.BackgroundTransparency = 1
	highlight.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = highlight
	local edge = Instance.new("UIStroke")
	edge.Color = HIGHLIGHT
	edge.Thickness = 4
	-- (a stroke left on Contextual is taken for a text's by a theme, which may paint it dark)
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = highlight
	highlight.Parent = layer

	layer.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

----------------------------------------------------------------------------------------------------
-- Looking and pressing

local jumpHeld = false
local walkHeld = false
local selectionHeld = false
local reported: string? = nil

local function blocked(): boolean
	return Binds.Capturing
		or UserInputService:GetFocusedTextBox() ~= nil
		or (options.Blocked ~= nil and options.Blocked() == true)
end

-- Studio only, once a gamepad is in use: what the buttons' pictures are drawn for, in the Output, on each change.
local function report(using: boolean)
	if not options.Debug or not RunService:IsStudio() or (reported == nil and not using) then
		return
	end
	local now = `gamepad={using} screen={current and current.Name or "-"}`
	if now == reported then
		return
	end
	reported = now
	task.delay(0.3, function()
		local shownNow = 0
		for _, badge in badges do
			if badge.Object.Visible and layer.Enabled then
				shownNow += 1
			end
		end
		print(
			`[Gamepad] {now} input={UserInputService:GetLastInputType().Name} pictures={shownNow} pointer={RobloxGamepad.GamepadCursorEnabled}`
		)
	end)
end

local function sink()
	return Enum.ContextActionResult.Sink
end

local autoSelect = true -- the game's own setting, to give back

local function noSelection()
	GuiService.AutoSelectGuiEnabled = false
	GuiService.GuiNavigationEnabled = false
	GuiService.SelectedObject = nil
end

-- Looks at what is on the screen now (runs by itself ten times a second).
function Gamepad.refresh()
	local using = Device.using() and not (options.Blocked and options.Blocked())
	current = if using then look() else nil
	if current then
		local before = cursor
		settle(current)
		-- what the highlight is on may decide a button of the screen
		if current.Follow and cursor ~= before then
			current = look()
		end
	else
		cursor = nil
	end
	local taken = current ~= nil and not current.Light -- the pad is the screen's alone
	Binds.PadScreen = taken
	report(using)

	-- a screen of the game's: Roblox's own selection stays out of it meanwhile
	if not options.NoSelection and (current ~= nil) ~= selectionHeld then
		selectionHeld = current ~= nil
		if selectionHeld then
			autoSelect = GuiService.AutoSelectGuiEnabled
			noSelection()
		else
			GuiService.GuiNavigationEnabled = true
			GuiService.AutoSelectGuiEnabled = autoSelect
		end
	end
	-- A presses here: the character under the screen doesn't jump
	if taken ~= jumpHeld then
		jumpHeld = taken
		if jumpHeld then
			ContextActionService:BindActionAtPriority(
				JUMP_ACTION,
				sink,
				false,
				Enum.ContextActionPriority.High.Value + 1,
				K.ButtonA
			)
		else
			ContextActionService:UnbindAction(JUMP_ACTION)
		end
	end
	-- the left stick moves the highlight here, so it doesn't walk as well. Taken only while at rest: a walk under way
	-- ends by itself
	if not taken then
		if walkHeld then
			walkHeld = false
			ContextActionService:UnbindAction(WALK_ACTION)
		end
	elseif not walkHeld and leftStick.Magnitude < AT_REST then
		walkHeld = true
		ContextActionService:BindActionAtPriority(
			WALK_ACTION,
			sink,
			false,
			Enum.ContextActionPriority.High.Value + 1,
			K.Thumbstick1
		)
	end
end

-- A gamepad's press with a screen up.
local function onScreenInput(key: Enum.KeyCode)
	-- what is on the screen may have changed since it was last looked at
	Gamepad.refresh()
	if not current then
		return
	end
	local bound = current.Binds[key]
	if bound then
		bound.Run()
	elseif DPAD[key] then
		local registered = cursor and Gamepad.Items[cursor]
		if registered and registered.Step and DPAD[key].X ~= 0 then
			registered.Step(DPAD[key].X)
		else
			move(DPAD[key])
		end
	elseif key == K.ButtonA then
		press(cursor)
	end
end

-- A direction is down: its step now, and more while it stays down.
local function hold(key: Enum.KeyCode)
	holding, stepAt = key, os.clock() + REPEAT_AFTER
	onScreenInput(key)
end

local function repeatStep()
	if not holding or os.clock() < stepAt then
		return
	end
	if not current or blocked() then
		holding = nil
		return
	end
	stepAt = os.clock() + REPEAT_EVERY
	onScreenInput(holding)
end

-- A step of the highlight for each push of the left stick, and on while it is held over.
local function onLeftStick(at: Vector2)
	leftStick = at
	if at.Magnitude < AT_REST then
		if pushed and holding == pushed then
			holding = nil
		end
		pushed = nil
		return
	end
	if at.Magnitude < PUSHED or not Binds.PadScreen or blocked() then
		return
	end
	-- (up on the stick is +Y; between two ways the one it went stays)
	local x, y = math.abs(at.X), math.abs(at.Y)
	if pushed and math.max(x, y) < 1.4 * math.min(x, y) then
		return
	end
	local way = if x > y
		then (if at.X > 0 then K.DPadRight else K.DPadLeft)
		else (if at.Y > 0 then K.DPadUp else K.DPadDown)
	if way ~= pushed then
		pushed = way
		hold(way)
	end
end

local function onInput(input: InputObject, processed: boolean)
	if blocked() then
		return
	end
	local gamepad = string.find(input.UserInputType.Name, "^Gamepad") ~= nil
	if gamepad and Binds.PadScreen then
		if DPAD[input.KeyCode] then
			hold(input.KeyCode)
		else
			onScreenInput(input.KeyCode)
		end
		return
	end
	if gamepad and current and current.Light and current.Binds[input.KeyCode] then
		onScreenInput(input.KeyCode)
		return
	end
	-- (a gamepad's A and the like are marked as taken by Roblox: they still count here)
	if not gamepad and processed then
		return
	end
	if gamepad then
		for _, entry in hotkeys do
			if keyOf(entry) == input.KeyCode and shown(entry.Button) then
				pressHotkey(entry)
				break
			end
		end
	end
	for id, action in actions do
		if action.Pressed and Binds.matches(input, id) and (not action.Enabled or action.Enabled()) then
			task.spawn(action.Pressed)
		end
	end
	if options.Input then
		options.Input(input, processed)
	end
end

local function onInputEnded(input: InputObject)
	if input.KeyCode == holding then
		holding = nil
	end
	for id, action in actions do
		if action.Released then
			local keys = (Binds :: any)[id]
			if input.KeyCode == Binds.Gamepad[id] or (keys and table.find(keys, input.KeyCode)) then
				task.spawn(action.Released)
			end
		end
	end
end

local function scroll(dt: number)
	if not current or math.abs(stick) < 0.2 then
		return
	end
	local list = scrollList()
	if list then
		list.CanvasPosition -= Vector2.new(0, stick * SCROLL_SPEED * dt)
	end
end

-- Roblox's own gamepad pointer (the View button) is turned off: the menus have the highlight, and the pointer counts
-- as a mouse, which takes the buttons' pictures away.
local function noPointer()
	pcall(function()
		if RobloxGamepad.GamepadCursorEnabled then
			RobloxGamepad:DisableGamepadCursor()
		end
	end)
end

local function connect()
	buildLayer()
	pcall(function()
		RobloxGamepad:GetPropertyChangedSignal("GamepadCursorEnabled"):Connect(function()
			task.defer(noPointer)
		end)
	end)
	noPointer()

	UserInputService.InputBegan:Connect(onInput)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == K.Thumbstick2 then
			stick = input.Position.Y
		elseif input.KeyCode == K.Thumbstick1 then
			onLeftStick(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if Device.using() and not (options.Blocked and options.Blocked()) then
			scroll(dt)
			repeatStep()
			drawBadges()
			drawHighlight()
			if options.Focus then
				options.Focus(if highlight.Visible then cursor else nil)
			end
		else
			if options.Focus then
				options.Focus(nil)
			end
			highlight.Visible = false
			for _, badge in badges do
				badge.Object.Visible = false
			end
		end
	end)
	task.spawn(function()
		local failed = false
		while true do
			-- one bad screen must not end the looking
			local fine, problem = pcall(Gamepad.refresh)
			if not fine and not failed then
				failed = true
				warn(`[Gamepad] {problem}`)
			end
			task.wait(LOOK_EVERY)
		end
	end)
end

-- Starts looking and listening (once); later calls add to the options. Registering anything starts it by itself.
function Gamepad.start(new: any?)
	for name, value in new or {} do
		options[name] = value
	end
	if options.NoSelection then
		noSelection()
	end
	if not started then
		started = true
		connect()
	end
end

local function wake()
	if started then
		return
	end
	local fine, client = pcall(function()
		return RunService:IsClient()
	end)
	if fine and client then
		task.defer(Gamepad.start)
	end
end

----------------------------------------------------------------------------------------------------
-- What a game registers

-- Something the highlight can stop on: A presses it, left / right step it.
function Gamepad.item(object: Instance, registered: { Press: (() -> ())?, Step: ((number) -> ())? })
	if not Gamepad.Items[object] then
		object.Destroying:Connect(function()
			Gamepad.Items[object] = nil
		end)
	end
	Gamepad.Items[object] = registered
	wake()
end

-- Activated and a gamepad's press do the same.
function Gamepad.click(button: GuiButton, pressed: () -> ()): RBXScriptConnection
	Gamepad.item(button, { Press = pressed })
	return button.Activated:Connect(pressed)
end

-- A button of the pad (or an action's) presses `button`, its picture on it.
function Gamepad.hotkey(button: GuiObject, key: Enum.KeyCode | string, pressed: (() -> ())?): () -> ()
	local entry = { Button = button, Key = key, Press = pressed }
	table.insert(hotkeys, entry)
	local function undo()
		local at = table.find(hotkeys, entry)
		if at then
			table.remove(hotkeys, at)
		end
	end
	button.Destroying:Connect(undo)
	wake()
	return undo
end

-- While `root` is shown it has the pad. Returns a function that undoes it.
function Gamepad.screen(
	root: GuiObject,
	screenOptions: { Back: any, Hotkeys: { [Enum.KeyCode]: GuiObject }? }?
): () -> ()
	local screen = { Root = root, Options = screenOptions or {} }
	table.insert(screens, screen)
	local function undo()
		local at = table.find(screens, screen)
		if at then
			table.remove(screens, at)
		end
	end
	root.Destroying:Connect(undo)
	wake()
	return undo
end

-- An action of the game, with its keys and button; the player may change them (Gamepad.bind / bindKeys).
function Gamepad.action(
	id: string,
	action: {
		Name: string?,
		Keys: { Enum.KeyCode }?,
		Pad: Enum.KeyCode?,
		When: string?,
		Pressed: (() -> ())?,
		Released: (() -> ())?,
		Enabled: (() -> boolean)?,
	}
)
	Binds.add({ Id = id, Name = action.Name, Keys = action.Keys, Pad = action.Pad, When = action.When })
	actions[id] = { Pressed = action.Pressed, Released = action.Released, Enabled = action.Enabled }
	wake()
end

----------------------------------------------------------------------------------------------------
-- The hand

local effects = {} -- [kind] = its HapticEffect; false when this Roblox has none
local felt = {} -- [kind] = when

-- A shake in a gamepad's hands or a phone. Nothing for a mouse and keyboard.
function Gamepad.vibrate(kind: string)
	local way = KINDS[kind]
	if not way then
		return
	end
	if not UserInputService.TouchEnabled and UserInputService:GetLastInputType().Name:sub(1, 7) ~= "Gamepad" then
		return
	end
	local now = os.clock()
	if now - (felt[kind] or -math.huge) < way.Every then
		return
	end
	felt[kind] = now
	local effect = effects[kind]
	if effect == nil or (effect and not effect.Parent) then
		local fine, made = pcall(function()
			local new = Instance.new("HapticEffect")
			new.Type = (Enum.HapticEffectType :: any)[way.Effect]
			new.Parent = Workspace
			return new
		end)
		effect = if fine then made else false
		effects[kind] = effect
	end
	if effect then
		pcall(function()
			effect:Play()
		end)
	end
end

return Gamepad
