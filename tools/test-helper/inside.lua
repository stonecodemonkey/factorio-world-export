-- Runs in the tested mod's own Lua state (Instrument Mode), so tests can read its storage and call
-- its event handlers. It only adds a remote interface; it never registers events or writes storage.
if script.mod_name ~= "@TARGET@" then return end
local files = require("__modkit-helper__.inside_index")

-- The game has no way to ask for the on_configuration_changed handler, so notice it when the mod registers
-- it. Everything else goes straight to the real script object.
local real, on_changed = script, nil
script = setmetatable({ on_configuration_changed = function(handler)
  on_changed = handler
  return real.on_configuration_changed(handler)
end }, { __index = real })

local notes = {} -- only within one remote call

local function make_t(player_index)
  local t = { player = game.get_player(player_index) }
  function t.ok(cond, message) if not cond then error(message or "expected something true", 2) end end
  function t.equal(got, want, message)
    if got ~= want then
      error((message and message .. ": " or "") .. "got " .. tostring(got) .. ", want " .. tostring(want), 2)
    end
  end
  function t.note(text) notes[#notes + 1] = tostring(text) end
  -- The average time of one run. The game shows a profiler's time only in text it writes itself.
  function t.measure(label, times, fn)
    local p = helpers.create_profiler()
    for _ = 1, times do fn() end
    p.stop()
    p.divide(times)
    helpers.write_file("modkit/times.txt", { "", label, ": ", p, "\n" }, true)
  end
  -- Calls the mod's handler as the game would. It tests the logic, not a real click.
  function t.send(event, data)
    local id = defines.events[event] or event
    local handler = script.get_event_handler(id)
    if not handler then error("the mod has no handler for " .. tostring(event), 2) end
    data = data or {}
    data.name, data.tick = id, game.tick
    data.player_index = data.player_index or player_index
    handler(data)
  end
  -- Runs what the mod does when a save meets a newer version of it. Set storage to its old form first.
  -- With no version given, the mod is new to the save.
  function t.updated(old_version)
    if not on_changed then error("the mod has no on_configuration_changed", 2) end
    on_changed({
      mod_changes = { [real.mod_name] = { old_version = old_version, new_version = real.active_mods[real.mod_name] } },
      mod_startup_settings_changed = false, migration_applied = false, migrations = {},
    })
  end
  return t
end

remote.add_interface("modkit-inside", { run = function(player_index)
  local results = {}
  for _, f in ipairs(files) do
    local names = {}
    for name in pairs(f.tests) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      notes = {}
      local ok, err = pcall(f.tests[name], make_t(player_index))
      results[#results + 1] = { name = f.file .. ": " .. name, ok = ok, detail = not ok and tostring(err) or nil, notes = notes }
    end
  end
  return results
end })
