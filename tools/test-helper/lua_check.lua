-- A throwaway mod's control.lua: tries every Lua file as text, then runs the unit tests.
local results = {}
for _, f in ipairs(require("sources")) do
  local fn, err = load(f.text, "@" .. f.name)
  results[#results + 1] = { name = "syntax: " .. f.name, ok = fn ~= nil, detail = err }
end
for _, name in ipairs(require("unit_index")) do
  local printed, real_print = {}, print
  print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    printed[#printed + 1] = table.concat(parts, " ")
  end
  local ok, tests = pcall(require, name)
  if not ok then
    results[#results + 1] = { name = name, ok = false, detail = tostring(tests) }
  elseif type(tests) == "number" then -- a test file that counts its own failures
    results[#results + 1] = { name = name, ok = tests == 0, detail = table.concat(printed, "\n") }
  elseif type(tests) == "table" then
    local names = {}
    for n in pairs(tests) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do
      local passed, err = pcall(tests[n])
      results[#results + 1] = { name = name .. ": " .. n, ok = passed, detail = not passed and tostring(err) or nil }
    end
  else
    results[#results + 1] = { name = name, ok = false, detail = "must return a table of tests" }
  end
  print = real_print
end
remote.add_interface("modkit-lua", { results = function() return results end })
