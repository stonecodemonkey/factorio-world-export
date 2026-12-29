-- The kit's test driver: runs every game test on a flat test surface, one after another, then
-- writes one result file and ends the game. Generated files beside it: tests_index.lua, token.lua.
local files = require("tests_index")
local TOKEN = require("token")
local SURFACE = "modkit-test"

local list = {}
for _, f in ipairs(files) do
  local names = {}
  assert(type(f.tests) == "table", f.file .. " must return a table of tests")
  for name in pairs(f.tests) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do list[#list + 1] = { file = f.file, name = name, test = f.tests[name] } end
end

local pending = {} -- steps a test asked for with t.after

local function make_t()
  local t = { player = game.players[1], surface = game.surfaces[SURFACE], data = storage.t_data }
  function t.ok(cond, message) if not cond then error(message or "expected something true", 2) end end
  function t.equal(got, want, message)
    if got ~= want then
      error((message and message .. ": " or "") .. "got " .. tostring(got) .. ", want " .. tostring(want), 2)
    end
  end
  function t.near(got, want, within, message)
    if type(got) ~= "number" or math.abs(got - want) > within then
      error((message and message .. ": " or "") .. "got " .. tostring(got) .. ", want " .. want .. " within " .. within, 2)
    end
  end
  function t.note(text) storage.notes[#storage.notes + 1] = tostring(text) end
  -- The average time of one run. The game shows a profiler's time only in text it writes itself.
  function t.measure(label, times, fn)
    local p = helpers.create_profiler()
    for _ = 1, times do fn() end
    p.stop()
    p.divide(times)
    helpers.write_file("modkit/times.txt", { "", label, ": ", p, "\n" }, true)
  end
  function t.after(ticks, step) pending[#pending + 1] = { at = game.tick + math.max(1, ticks), step = step } end
  return t
end

local function clean()
  pending, storage.t_data, storage.notes = {}, {}, {}
  local s = game.surfaces[SURFACE]
  for _, e in pairs(s.find_entities()) do if e.valid and e.type ~= "character" then e.destroy() end end
  local p = game.players[1]
  p.clear_cursor()
  p.teleport({ 0, 0 }, s)
end

local function record(ok, detail)
  local e = list[storage.i]
  storage.results[#storage.results + 1] = { name = e.file .. ": " .. e.name, ok = ok, detail = detail, notes = storage.notes }
  storage.i, storage.phase = storage.i + 1, "start"
end

local function call(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then record(false, tostring(err)) end
  return ok
end

local function finish()
  if remote.interfaces["modkit-inside"] then
    for _, r in ipairs(remote.call("modkit-inside", "run", 1)) do storage.results[#storage.results + 1] = r end
  end
  local passed = #storage.results > 0
  for _, r in ipairs(storage.results) do passed = passed and r.ok end
  helpers.write_file("modkit/result.json", helpers.table_to_json({ token = TOKEN, passed = passed, tests = storage.results }), false)
  storage.phase = "done"
  script.finish_test(passed)
end

local function step()
  local phase = storage.phase
  if phase == "start" then
    local e = list[storage.i]
    if not e then return finish() end
    clean()
    local two = type(e.test) == "table"
    if call(two and e.test.before or e.test, make_t()) then storage.phase = two and "before" or "running" end
  elseif phase == "running" or phase == "before" then
    for i = #pending, 1, -1 do
      local p = pending[i]
      if game.tick >= p.at then
        table.remove(pending, i)
        if not call(p.step) then return end
      end
    end
    if #pending > 0 then return end
    if phase == "running" then return record(true) end
    storage.phase, storage.resume = "reloaded", game.tick + 5
    game.reload_mods()
  elseif phase == "reloaded" and game.tick >= storage.resume then
    if call(list[storage.i].test.after, make_t()) then storage.phase = "running" end
  end
end

script.on_init(function()
  storage.i, storage.phase, storage.results, storage.t_data, storage.notes = 1, "wait", {}, {}, {}
  local s = game.create_surface(SURFACE)
  s.generate_with_lab_tiles = true
  s.always_day = true
  s.request_to_generate_chunks({ 0, 0 }, 4)
  s.force_generate_chunk_requests()
end)

script.on_event(defines.events.on_tick, function(e)
  if storage.phase == "wait" then
    if e.tick >= 2 then storage.phase = "start" end
  elseif storage.phase ~= "done" then
    step()
  end
end)
