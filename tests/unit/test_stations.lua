-- Train stops grouped by name, from plain data the mod reads from the game.
local export = require("export")
local json = require("json")

local function is(got, want)
  assert(got == want, "\n got: " .. tostring(got) .. "\nwant: " .. tostring(want))
end

return {
  ["no stops give an empty list"] = function()
    is(json.encode(export.train_stops({})), "[]")
  end,
  ["stops with the same name are listed once, sorted by name, with every stop"] = function()
    local got = export.train_stops({
      { name = "Iron", surface = "nauvis", limit = 2, by_circuit = false },
      { name = "Copper", surface = "nauvis", limit = 4294967295, by_circuit = false },
      { name = "Iron", surface = "nauvis", limit = 1, by_circuit = true },
    })
    is(json.encode(got),
      '[{"count":1,"name":"Copper","stops":[{"limit":null,"limit_by_circuit":false,"surface":"nauvis"}]},'
      .. '{"count":2,"name":"Iron","stops":[{"limit":1,"limit_by_circuit":true,"surface":"nauvis"},'
      .. '{"limit":2,"limit_by_circuit":false,"surface":"nauvis"}]}]')
  end,
  ["stops under one name are in a fixed order: surface, then limit"] = function()
    local got = export.train_stops({
      { name = "A", surface = "vulcanus", limit = 1, by_circuit = false },
      { name = "A", surface = "nauvis", limit = 5, by_circuit = false },
      { name = "A", surface = "nauvis", limit = 4294967295, by_circuit = false },
    })
    is(json.encode(got[1].stops),
      '[{"limit":5,"limit_by_circuit":false,"surface":"nauvis"},{"limit":null,"limit_by_circuit":false,"surface":"nauvis"},'
      .. '{"limit":1,"limit_by_circuit":false,"surface":"vulcanus"}]')
  end,
  ["the whole file has every part, empty lists as []"] = function()
    local got = export.document({
      save = { id = "w-1-2", name = nil, tick = 600, factorio_version = "2.1.28", mod_version = "0.1.0" },
      stops = {},
      trains = {},
      logistic_groups = {},
      research = {},
    })
    is(json.encode(got),
      '{"format":"world-export","format_version":1,"interrupts":[],"logistic_groups":[],"qualities":[],"recipes":[],"research":[],'
      .. '"save":{"factorio_version":"2.1.28","id":"w-1-2","mod_version":"0.1.0","name":null,"tick":600},"space_locations":[],"space_platforms":[],'
      .. '"train_groups":[],"train_stops":[]}')
  end,
  ["the document carries artillery's research as the game gives it"] = function()
    local function with(modifier)
      return export.document({
        save = { id = "w-1-2", tick = 600, factorio_version = "2.1.28", mod_version = "1.1.0" },
        artillery_range_modifier = modifier,
      }).artillery_range_modifier
    end
    is(with(0.5), 0.5)
    is(with(0), 0)
  end,
}
