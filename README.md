# GamepadService

Gamepad support for Roblox games, without Roblox's UI selection. Every action gets a button of its own, its picture drawn on the on-screen button it presses, and lists get a highlight that the d-pad or the left stick moves.

- **Button pictures on your UI**: Xbox or PlayStation, chosen from the controller that is plugged in
- **Menu navigation**: a highlight over your buttons, `A` presses, `B` goes back, a direction held down goes on, the right stick scrolls
- **Actions and rebinding**: keyboard keys and gamepad buttons per action, changeable by the player, easy to save
- **Haptics**: a few ready-made vibrations
- While a menu has the gamepad, the character does not jump or walk

## Install

**Studio**: download `GamepadService.rbxm` from the [latest release](https://github.com/ardailep/GamepadService/releases/latest) and drag it into `ReplicatedStorage`. The release also has a demo place to try it in.

**Rojo**: copy the `src` folder into your project and name it `GamepadService`, or add this repository as a git submodule (it has its own `default.project.json`):

```sh
git submodule add https://github.com/ardailep/GamepadService packages/GamepadService
```

## Quick start

In a `LocalScript`:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Gamepad = require(ReplicatedStorage.GamepadService)

-- use this instead of button.Activated:Connect, so the gamepad can press the button too
Gamepad.click(shopButton, openShop)
Gamepad.click(closeButton, closeShop)
Gamepad.click(sellButton, sellAll)

Gamepad.hotkey(shopButton, Enum.KeyCode.ButtonY) -- Y opens the shop

-- while shopFrame is visible it has the gamepad
Gamepad.screen(shopFrame, {
	Back = closeButton, -- B
	Hotkeys = { [Enum.KeyCode.ButtonX] = sellButton },
})
```

## Demo

Open `GamepadServiceDemo.rbxl` from the [latest release](https://github.com/ardailep/GamepadService/releases/latest) and plug a controller in: a button opens a frame with a Close button (`Y` opens, `B` closes). A `README` module in `Workspace` explains everything. The code is `example/Example.client.luau`; with Rojo, `rojo serve demo.project.json`.

> Roblox does not let a script fire `Activated`. A button connected with plain `Activated:Connect` cannot be pressed from the gamepad: connect it with `Gamepad.click`, or give `Gamepad.hotkey` the function as its third argument.

## API

### Buttons on the screen

| Function | What it does |
| --- | --- |
| `Gamepad.click(button, fn)` | Connects `Activated` and lets the gamepad press the button |
| `Gamepad.item(object, { Press = fn, Step = fn })` | Something else the highlight can stop on; `Step` gets `-1` / `1` on left / right |
| `Gamepad.hotkey(button, keyCodeOrActionId, fn?)` | A gamepad button presses it, its picture on it. Returns a function that undoes it |
| `Gamepad.screen(root, { Back = buttonOrFn, Hotkeys = { [keyCode] = button } })` | While `root` is visible it has the gamepad. Returns a function that undoes it |

### Actions and key bindings

```lua
Gamepad.action("Dash", {
	Name = "Dash",
	Keys = { Enum.KeyCode.Q },
	Pad = Enum.KeyCode.ButtonL3,
	When = "Run", -- two actions may share a key only if their When differs (nil: everywhere)
	Pressed = function() end,
	Released = function() end,
	Enabled = function() return true end,
})
```

| Function | What it does |
| --- | --- |
| `Gamepad.bind(id, keyCode)` | Gives the action another gamepad button |
| `Gamepad.bindKeys(id, { keyCode, ... })` | Gives the action other keyboard keys |
| `Gamepad.isDown(id)` | Whether it is held right now |
| `Gamepad.matches(input, id)` | Whether an `InputObject` is the action's key or button |
| `Gamepad.save()` | The player's changes, as a table of strings you can store |
| `Gamepad.load(saved)` | Puts them back |

`Gamepad.Binds` is the registry itself, for a key-binding menu: `List`, `OnChanged`, `label`, `padLabel`, `assign`, `assignPad`, and `Capturing` (set it while your menu waits for a key).

### The controller

| Function | What it does |
| --- | --- |
| `Gamepad.using()` | `true` while the player is on a gamepad |
| `Gamepad.isPlayStation()` | Whether PlayStation pictures are shown |
| `Gamepad.setStyle(n)` | `1` automatic, `2` Xbox, `3` PlayStation |
| `Gamepad.buttonName(keyCode)` | `"A"` or `"Cross"`, `"LB"` or `"L1"`... |
| `Gamepad.icon(keyCode, size)` | The button's picture as an `ImageLabel` |
| `Gamepad.show(textLabel, keyCode)` | Puts the picture where a button's name would be written (`nil` removes it) |
| `Gamepad.vibrate(kind)` | `"Hit"`, `"Crit"`, `"Blast"`, `"Hurt"` or `"Reward"` |

## Games with their own menu system

`Gamepad.screen` is enough for most games. If you have a UI framework of your own, tell the service what has the gamepad:

```lua
Gamepad.start({
	Screen = function() -- the screen that has the pad now, or nil
		local frame = MyUI.openFrame()
		if not frame then
			return nil
		end
		local state = Gamepad.state(frame.Name, frame)
		Gamepad.bindState(state, Enum.KeyCode.ButtonB, frame.Close)
		return state
	end,
	Hud = function(add) -- pictures on your HUD while no screen is up
		add(Enum.KeyCode.ButtonY, MyUI.shopButton)
	end,
	Press = function(button) MyUI.press(button) end, -- buttons not connected with Gamepad.click
})
```

Other options: `Blocked`, `Pressable`, `Listed`, `Sound`, `Focus`, `Input`, `NoSelection`, `Debug`. They are described at the top of `src/init.luau`.

## Notes

- The pictures and the highlight are drawn in a `ScreenGui` named `PadHints`. If your game turns other `ScreenGui`s off while a menu is open, leave this one on.
- The server can require the module too, for example to check saved bindings with `Gamepad.Binds`.
- **Icons**: always pictures. `src/Icons.luau` points to an image asset on Roblox; if the icons are missing in your game, upload `assets/gamepad-icons.png` yourself and put your asset id in `SHEET`.

## License

MIT. Xbox and PlayStation are trademarks of their owners; this project is not affiliated with them.
