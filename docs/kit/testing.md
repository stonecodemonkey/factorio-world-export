# Writing tests

`python tools/modkit.py test` runs three kinds, in a hidden game with its own folder. It never uses your saves.

Every file returns a table: the test's name, then a function.

## Unit tests: `tests/unit`

Plain Lua with no game. The mod's files are there under their own names.

```lua
local counts = require("counts")
return {
  ["adds"] = function()
    local all = {}
    counts.add(all, 1, 2)
    assert(all[1] == 2)
  end,
}
```

## Game tests: `tests/game`

A real game with one player on an empty test surface that is always in daylight. Each test starts with an empty surface. The player's inventory and the mod's own data carry over from test to test.

| Use | For |
| --- | --- |
| `t.player`, `t.surface` | The player, and the surface to build on |
| `t.ok(condition, message)` | Fails unless true |
| `t.equal(got, want, message)` | Fails unless equal |
| `t.near(got, want, within, message)` | For numbers that aren't exact |
| `t.after(ticks, step)` | Waits, then runs the step. 60 ticks are a second. The test ends when no steps are left |
| `t.data` | Notes that survive the reload in a test with two halves |
| `t.note(text)` | Prints a line under the results |
| `t.measure(label, times, step)` | Prints the average time of one run |

A test with two halves reloads all mods in between, as loading a save does:

```lua
["the list survives"] = {
  before = function(t) ... end,
  after = function(t) ... end,
},
```

Machines need power: place an `electric-energy-interface` and a `substation` near them. In a new game nothing is researched: `t.player.force.research_all_technologies()`.

Read what the mod did from the world, or through its remote interface. A game test can't see the mod's `storage`; an inside test can.

## Inside tests: `tests/inside`

These run inside the mod, so they can read `storage` and call its event handlers. They need a `control.lua`, and can't wait or reload.

```lua
return {
  ["the button opens the list"] = function(t)
    local b = t.player.gui.screen.add({ type = "button", name = "test_open", tags = { action = "open" } })
    t.send("on_gui_click", { element = b })
    t.ok(storage.open[t.player.index])
    b.destroy()
  end,
}
```

`t.send` calls the mod's handler directly. It tests what the click does, not whether the button can be seen or reached. For that, use a scene. Don't `require` the mod's files in an inside test.

`t.updated("1.0.0")` runs the mod's `on_configuration_changed`, as when a save made with version 1.0.0 meets the present one. Put `storage` in its old form first:

```lua
["an old save gets the new list"] = function(t)
  local now = storage.open
  storage.open = nil
  t.updated("1.0.0")
  t.ok(storage.open, "made again")
  storage.open = now
end,
```

`t.note` and `t.measure` work here too.

## Scenes: `tests/scenes`

`python tools/modkit.py look <scene>` opens the visible game on a scene, for what only a person can judge. Close your own Factorio first.

```lua
return function(s)
  s.player.insert({ name = "iron-plate", count = 100 })
  s.surface.create_entity({ name = "stone-furnace", position = { 5, 0 }, force = s.player.force })
end
```

## Settings: `modkit.json`

| Setting | Means |
| --- | --- |
| `official_mods` | The game versions to test with: a list of lists. Remove `["base"]` if your mod needs Space Age |
| `time_limit` | Seconds before a run counts as stuck (120) |
| `leave_out` | Files that don't go in the release |
| `stub` | Files replaced by an empty module in the release |

If your mod needs another mod, put that mod's zip in `tests/mods`.
