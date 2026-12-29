-- Train groups and interrupts, from plain data shaped like LuaSchedule.get_records() and get_interrupts().
local export = require("export")
local json = require("json")

local function is(got, want)
  assert(got == want, "\n got: " .. tostring(got) .. "\nwant: " .. tostring(want))
end

local refuel = {
  name = "Refuel",
  inside_interrupt = false,
  conditions = { { type = "fuel_item_count_any", compare_type = "and",
    condition = { first_signal = { name = "coal" }, comparator = "<", constant = 10 } } },
  targets = { { station = "Fuel", allows_unloading = true, temporary = false, created_by_interrupt = false,
    wait_conditions = { { type = "inactivity", compare_type = "and", ticks = 120 } } } },
}

local function records(...)
  local r = {}
  for i, name in ipairs({ ... }) do
    r[i] = { station = name, temporary = false, created_by_interrupt = false, wait_conditions = { { type = "full", compare_type = "and" } } }
  end
  return r
end

return {
  ["no trains give empty lists"] = function()
    local groups, interrupts = export.trains({})
    is(json.encode(groups), "[]")
    is(json.encode(interrupts), "[]")
  end,
  ["a wait condition keeps what the game gives, with a signal's type filled in"] = function()
    is(json.encode(export.wait_condition(refuel.conditions[1])),
      '{"compare_type":"and","condition":{"comparator":"<","constant":10,"first_signal":{"name":"coal","type":"item"}},"type":"fuel_item_count_any"}')
    is(json.encode(export.wait_condition({ type = "time", compare_type = "or", ticks = 300 })), '{"compare_type":"or","ticks":300,"type":"time"}')
    is(json.encode(export.wait_condition({ type = "specific_destination_full", compare_type = "and", station = "Iron" })),
      '{"compare_type":"and","station":"Iron","type":"specific_destination_full"}')
    is(json.encode(export.wait_condition({ type = "at_station", compare_type = "and", planet = "vulcanus", damage = 5 })),
      '{"compare_type":"and","damage":5,"planet":"vulcanus","type":"at_station"}')
  end,
  ["a circuit condition between two signals keeps both, with quality"] = function()
    is(json.encode(export.wait_condition({ type = "circuit", compare_type = "and", condition = {
      first_signal = { type = "virtual", name = "signal-A" }, comparator = ">=",
      second_signal = { type = "item", name = "iron-plate", quality = "rare" } } })),
      '{"compare_type":"and","condition":{"comparator":">=","first_signal":{"name":"signal-A","type":"virtual"},'
      .. '"second_signal":{"name":"iron-plate","quality":"rare","type":"item"}},"type":"circuit"}')
  end,
  ["an item with quality, instead of a circuit condition, is kept as an item"] = function()
    is(json.encode(export.wait_condition({ type = "item_count", compare_type = "and", condition = { name = "iron-plate", quality = "normal" } })),
      '{"compare_type":"and","item":{"name":"iron-plate","quality":"normal"},"type":"item_count"}')
  end,
  ["a rail target has a null station; temporary stops are left out of a schedule"] = function()
    is(json.encode(export.records({
      { station = "A", wait_conditions = {} },
      { rail = {}, wait_conditions = {} },
      { station = "Temp", temporary = true, wait_conditions = {} },
      { station = "ByInterrupt", created_by_interrupt = true, wait_conditions = {} },
    }, true)), '[{"station":"A","wait_conditions":[]},{"station":null,"wait_conditions":[]}]')
  end,
  ["a group is listed once with its schedule, train count and interrupt names"] = function()
    local groups, interrupts = export.trains({
      { id = 7, group = "Ore", records = records("Iron", "Smelter"), interrupts = { refuel } },
      { id = 3, group = "Ore", records = records("Iron", "Smelter"), interrupts = { refuel } },
      { id = 9, group = nil, records = records("X"), interrupts = {} },
    })
    is(json.encode(groups),
      '[{"interrupts":["Refuel"],"name":"Ore","records":[{"station":"Iron","wait_conditions":[{"compare_type":"and","type":"full"}]},'
      .. '{"station":"Smelter","wait_conditions":[{"compare_type":"and","type":"full"}]}],"trains":2}]')
    is(json.encode(interrupts),
      '[{"name":"Refuel","versions":[{"conditions":[{"compare_type":"and","condition":{"comparator":"<","constant":10,'
      .. '"first_signal":{"name":"coal","type":"item"}},"type":"fuel_item_count_any"}],"inside_interrupt":false,'
      .. '"targets":[{"station":"Fuel","wait_conditions":[{"compare_type":"and","ticks":120,"type":"inactivity"}]}],"trains":2}]}]')
  end,
  ["groups and interrupts are sorted by name"] = function()
    local i2 = { name = "B", inside_interrupt = true, conditions = {}, targets = {} }
    local i1 = { name = "A", inside_interrupt = false, conditions = {}, targets = {} }
    local groups, interrupts = export.trains({
      { id = 1, group = "Zinc", records = {}, interrupts = { i2, i1 } },
      { id = 2, group = "Apple", records = {}, interrupts = {} },
    })
    is(groups[1].name, "Apple")
    is(groups[2].name, "Zinc")
    is(json.encode(groups[2].interrupts), '["B","A"]')
    is(interrupts[1].name, "A")
    is(interrupts[2].name, "B")
  end,
  ["the same interrupt name with different content gives two versions, most used first"] = function()
    local other = { name = "Refuel", inside_interrupt = false, conditions = { { type = "empty", compare_type = "and" } },
      targets = { { station = "Other", wait_conditions = {} } } }
    local _, interrupts = export.trains({
      { id = 1, records = {}, interrupts = { other } },
      { id = 2, records = {}, interrupts = { refuel } },
      { id = 3, records = {}, interrupts = { refuel } },
    })
    is(#interrupts, 1)
    is(#interrupts[1].versions, 2)
    is(interrupts[1].versions[1].trains, 2)
    is(interrupts[1].versions[1].targets[1].station, "Fuel")
    is(interrupts[1].versions[2].trains, 1)
    is(interrupts[1].versions[2].targets[1].station, "Other")
  end,
  ["a group read once for many trains counts them all, also for its interrupts"] = function()
    local groups, interrupts = export.trains({
      { id = 1, group = "Ore", count = 5, records = records("Iron"), interrupts = { refuel } },
      { id = 2, records = {}, interrupts = { refuel } },
    })
    is(groups[1].trains, 5)
    is(interrupts[1].versions[1].trains, 6)
  end,
  ["the group's schedule comes from its lowest train ID, whatever the order"] = function()
    local groups = export.trains({
      { id = 8, group = "G", records = records("Late"), interrupts = {} },
      { id = 2, group = "G", records = records("Early"), interrupts = {} },
    })
    is(groups[1].records[1].station, "Early")
  end,
}
