--[==[
	GamepadService - read me
	========================

	Gamepad support for a Roblox game without Roblox's UI selection. Every action gets a button of its own, its
	picture drawn on the on-screen button it presses, and lists get a highlight that the d-pad or left stick moves.

	Where things are in this demo
		ReplicatedStorage.GamepadService                    the module (this is all you copy into your game)
		StarterPlayer.StarterPlayerScripts.Example          the demo's LocalScript, a complete use of the module
		Workspace.README                                    this text

	Playing the demo (mouse and keyboard work too)
		HUD:      Y shop, X inventory, d-pad down settings, L3 or Q dash
		Window:   d-pad / left stick move, A select, B close, LB / RB tabs, right stick scroll, X sell all (shop)
		Settings: left / right change a row; "Dash button" rebinds the dash


	1. INSTALL
	----------
	Put the GamepadService ModuleScript (with its Binds, Device and Icons children) into ReplicatedStorage, then in a
	LocalScript:

		local Gamepad = require(game.ReplicatedStorage.GamepadService)

	With Rojo: copy the src folder of the repository and name it GamepadService.


	2. BUTTONS ON THE SCREEN
	------------------------
	Gamepad.click(button, fn)
		Use it instead of button.Activated:Connect(fn). The mouse, a finger and the gamepad then do the same.
		IMPORTANT: Roblox does not let a script fire Activated. A button connected the plain way cannot be pressed
		from the gamepad, and the highlight does not stop on it.

	Gamepad.item(object, { Press = fn, Step = fn(step) })
		Anything the highlight should stop on, such as a settings row. A calls Press; left / right call Step with
		-1 or 1.

	Gamepad.hotkey(button, Enum.KeyCode.ButtonY, fn?)
		That gamepad button presses it, and the picture appears on its top right corner. Without fn it presses what
		Gamepad.click registered. An action's name works too: Gamepad.hotkey(button, "Dash") follows rebinding.
		Returns a function that undoes it.

	Gamepad.screen(frame, { Back = closeButton, Hotkeys = { [Enum.KeyCode.ButtonX] = sellButton } })
		While the frame is visible it has the gamepad: the highlight moves over its buttons, A presses, B does Back
		(a button or a function), the right stick scrolls its lists, and the character does not jump or walk.
		Returns a function that undoes it. With several screens visible, the one added last wins.

		Buttons named Close, Cancel, Blocker or Dim are left out of the highlight.


	3. ACTIONS AND KEY BINDINGS
	---------------------------
		Gamepad.action("Dash", {
			Name = "Dash",
			Keys = { Enum.KeyCode.Q },           -- keyboard
			Pad = Enum.KeyCode.ButtonL3,         -- gamepad
			When = "Run",                        -- two actions may share a key only if their When differs
			Pressed = function() end,
			Released = function() end,
			Enabled = function() return true end,
		})

		Gamepad.bind("Dash", Enum.KeyCode.ButtonR3)       the player picks another gamepad button
		Gamepad.bindKeys("Dash", { Enum.KeyCode.F })      or other keyboard keys
		Gamepad.isDown("Dash")                            held right now?
		Gamepad.matches(input, "Dash")                    in your own InputBegan
		Gamepad.save()                                    the changes, a table of strings: put it in a DataStore
		Gamepad.load(saved)                               give it back when the player joins

	For a key binding menu use Gamepad.Binds:
		Binds.List                    every action, in the order added
		Binds.Capturing = true        while your menu waits for a key (nothing else reacts)
		Binds.Reserved / ReservedPad  keys and buttons no action may take (movement, A, B, ...)
		Binds.label(id) / padLabel(id)
		Binds.assign(id, keys) / assignPad(id, button)   return what changed, for saving one by one
		Binds.OnChanged(fn)           redraw when a binding or the icon style changes

	The server may require the module too, to check what a client wants saved.


	4. THE CONTROLLER
	-----------------
		Gamepad.using()                 true while the player is on a gamepad
		Gamepad.isPlayStation()
		Gamepad.setStyle(1 / 2 / 3)     automatic / Xbox / PlayStation
		Gamepad.buttonName(code)        "A" or "Cross", "LB" or "L1", ...
		Gamepad.icon(code, size)        the button's picture, an ImageLabel
		Gamepad.show(textLabel, code)   the picture where a button's name would be written (nil removes it)
		Gamepad.vibrate(kind)           "Hit", "Crit", "Blast", "Hurt", "Reward"


	5. GAMES WITH THEIR OWN MENU SYSTEM
	-----------------------------------
	Gamepad.screen is enough for most games. A UI framework of your own can say what has the gamepad:

		Gamepad.start({
			Screen = function()            -- the screen that has the pad now, or nil
				local state = Gamepad.state("Shop", shopFrame)
				Gamepad.bindState(state, Enum.KeyCode.ButtonB, shopFrame.CloseButton)
				return state
			end,
			Hud = function(add) add(Enum.KeyCode.ButtonY, shopButton) end,   -- pictures while no screen is up
			Press = function(button) end,        -- buttons not registered with Gamepad.click
			Pressable = function(button) end,    -- whether the highlight stops on such a button
			Listed = function(object) end,       -- return false to keep something out of the highlight
			Blocked = function() end,            -- return true to stop everything (a cutscene, a dialog)
			Sound = function() end,              -- your click sound
			Focus = function(object) end,        -- what the highlight is on: tooltips
			Input = function(input, processed) end,
			NoSelection = true,                  -- keep Roblox's UI selection off altogether
			Debug = true,                        -- Studio: print what the pictures are drawn for
		})

	A state may also have: Shown = { Key, Target } (a picture only), NoList = true (no highlight),
	Prefer = fn(item) (where the highlight starts), Follow = true, Extra = fn(cursor, add).


	6. GOOD TO KNOW
	---------------
	- Everything is drawn in a ScreenGui called PadHints. If your game disables other ScreenGuis while a menu is open,
	  leave this one on.
	- The pictures come from one image sheet (SHEET in Icons). If they are missing in your game, upload the sheet from
	  the repository (assets/gamepad-icons.png) and put your asset id there.
	- Nothing shows while the player is on mouse and keyboard or touch.
	- Testing in Studio: plug a controller in and press any button.
]==]
return nil
