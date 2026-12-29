local require_token = require("token")
script.on_event(defines.events.on_tick, function(e)
  if e.tick ~= 2 then return end
  local results = remote.call("modkit-lua", "results")
  local passed = #results > 0
  for _, r in ipairs(results) do passed = passed and r.ok end
  helpers.write_file("modkit/result.json", helpers.table_to_json({ token = require_token, passed = passed, tests = results }), false)
  script.finish_test(passed)
end)
