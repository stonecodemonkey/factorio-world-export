-- Logistic groups and research, from plain data shaped like LuaForce.get_logistic_group() and technologies.
local export = require("export")
local json = require("json")

local function is(got, want)
  assert(got == want, "\n got: " .. tostring(got) .. "\nwant: " .. tostring(want))
end

return {
  ["no groups and no research give empty lists"] = function()
    is(json.encode(export.logistic_groups({})), "[]")
    is(json.encode(export.sorted_names({})), "[]")
  end,
  ["a group keeps its items in slot order, with quality and amounts"] = function()
    local got = export.logistic_groups({
      { name = "Mall", kind = "with_trash", members = 3, filters = {
        { value = { type = "item", name = "iron-plate", quality = "normal", comparator = "=" }, min = 100 },
        { value = { type = "virtual", name = "signal-A", quality = "normal", comparator = "=" }, min = 5 },
        { value = { type = "item", name = "copper-plate", quality = "rare", comparator = "=" }, min = 50, max = 200, import_from = "vulcanus" },
      } },
    })
    is(json.encode(got),
      '[{"items":[{"comparator":"=","min":100,"name":"iron-plate","quality":"normal","type":"item"},'
      .. '{"comparator":"=","min":5,"name":"signal-A","quality":"normal","type":"virtual"},'
      .. '{"comparator":"=","import_from":"vulcanus","max":200,"min":50,"name":"copper-plate","quality":"rare","type":"item"}],'
      .. '"kind":"with_trash","members":3,"name":"Mall"}]')
  end,
  ["an empty slot is left out"] = function()
    local got = export.logistic_groups({ { name = "G", kind = "with_trash", members = 1, filters = { {}, { value = { type = "item", name = "coal" }, min = 1 } } } })
    is(#got[1].items, 1)
    is(got[1].items[1].name, "coal")
  end,
  ["an empty group has an empty list of items"] = function()
    is(json.encode(export.logistic_groups({ { name = "Robots", kind = "roboport", members = 1, filters = {} } })),
      '[{"items":[],"kind":"roboport","members":1,"name":"Robots"}]')
  end,
  ["groups are sorted by kind, then name"] = function()
    local got = export.logistic_groups({
      { name = "B", kind = "with_trash", members = 1, filters = {} },
      { name = "Z", kind = "roboport", members = 1, filters = {} },
      { name = "A", kind = "with_trash", members = 1, filters = {} },
    })
    is(got[1].kind .. got[1].name .. got[2].kind .. got[2].name .. got[3].kind .. got[3].name, "roboportZwith_trashAwith_trashB")
  end,
  ["a filter given as a plain name keeps the name"] = function()
    local got = export.logistic_groups({ { name = "G", kind = "with_trash", members = 1, filters = { { value = "iron-plate", min = 1 } } } })
    is(json.encode(got[1].items[1]), '{"min":1,"name":"iron-plate"}')
  end,
  ["research is the sorted names"] = function()
    is(json.encode(export.sorted_names({ "logistics", "automation", "steel-processing" })), '["automation","logistics","steel-processing"]')
  end,
}
