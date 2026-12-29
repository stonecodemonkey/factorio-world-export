-- Unlocked recipes and quality levels, places in space, and platforms, from plain data.
local export = require("export")
local json = require("json")

local function is(got, want)
  assert(got == want, "\n got: " .. tostring(got) .. "\nwant: " .. tostring(want))
end

return {
  ["recipes are the sorted names"] = function()
    is(json.encode(export.sorted_names({ "pipe", "iron-chest" })), '["iron-chest","pipe"]')
    is(json.encode(export.sorted_names({})), "[]")
  end,
  ["quality levels go from lowest to highest"] = function()
    is(json.encode(export.qualities({ { name = "rare", level = 2 }, { name = "normal", level = 0 }, { name = "uncommon", level = 1 } })),
      '["normal","uncommon","rare"]')
  end,
  ["places are sorted by name and say whether they are planets"] = function()
    is(json.encode(export.space_locations({ { name = "vulcanus", planet = true }, { name = "solar-system-edge", planet = false } })),
      '[{"name":"solar-system-edge","planet":false},{"name":"vulcanus","planet":true}]')
  end,
  ["platforms are sorted by name; one on its way has no location"] = function()
    is(json.encode(export.space_platforms({ { index = 2, name = "B" }, { index = 3, name = "A", location = "nauvis" }, { index = 1, name = "B", location = "gleba" } })),
      '[{"location":"nauvis","name":"A"},{"location":"gleba","name":"B"},{"location":null,"name":"B"}]')
  end,
}
