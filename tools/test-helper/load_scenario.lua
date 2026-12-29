-- Loads the mod with nothing else and ends: proof that the zip starts by itself.
local TOKEN, TARGET = require("token"), require("target")
script.on_event(defines.events.on_tick, function(e)
  if e.tick ~= 60 then return end
  local ok = script.active_mods[TARGET] ~= nil
  helpers.write_file("modkit/result.json", helpers.table_to_json({ token = TOKEN, passed = ok,
    tests = { { name = "loads by itself and runs for a second", ok = ok } } }), false)
  script.finish_test(ok)
end)
