-- Train groups and interrupts from real trains, built by script. Also keeps the game's answers
-- to spec unknowns 1, 4 and 7, so a game update that changes them is noticed.
local function rails(t, y)
  for x = -41, 41, 2 do
    t.surface.create_entity({ name = "straight-rail", position = { x, y }, direction = defines.direction.east, force = t.player.force })
  end
end

local function train(t, y)
  rails(t, y)
  local loco = t.surface.create_entity({ name = "locomotive", position = { 0, y }, direction = defines.direction.east, force = t.player.force })
  t.ok(loco, "locomotive built at y " .. y)
  return loco.train
end

local REFUEL = {
  name = "Refuel",
  conditions = { { type = "fuel_item_count_any", compare_type = "and",
    condition = { first_signal = { type = "item", name = "coal" }, comparator = "<", constant = 10 } } },
  targets = { { station = "Fuel", wait_conditions = { { type = "inactivity", ticks = 120, compare_type = "and" } } } },
}

local function read(t)
  return helpers.json_to_table(remote.call("world-export", "export_json", t.player.index))
end

local function find(list, name)
  for _, v in pairs(list) do
    if v.name == name then return v end
  end
end

return {
  ["a group with two trains is listed once with its schedule and interrupt"] = function(t)
    local a, b = train(t, 1), train(t, 11)
    local sa = a.get_schedule()
    sa.add_record({ station = "Iron", wait_conditions = { { type = "full", compare_type = "and" } } })
    sa.add_record({ station = "Smelter", wait_conditions = { { type = "empty", compare_type = "and" } } })
    sa.add_interrupt(REFUEL)
    sa.group = "Ore"
    b.get_schedule().group = "Ore"
    local doc = read(t)
    local ore = find(doc.train_groups, "Ore")
    t.ok(ore, "group Ore listed")
    t.equal(ore.trains, 2)
    t.equal(#ore.records, 2)
    t.equal(ore.records[1].station, "Iron")
    t.equal(ore.records[1].wait_conditions[1].type, "full")
    t.equal(ore.records[2].station, "Smelter")
    t.equal(ore.interrupts[1], "Refuel")
    local refuel = find(doc.interrupts, "Refuel")
    t.ok(refuel, "interrupt listed")
    t.equal(#refuel.versions, 1, "trains in a group share one schedule (unknown 7)")
    local v = refuel.versions[1]
    t.equal(v.trains, 2)
    t.equal(v.inside_interrupt, false)
    t.equal(v.conditions[1].type, "fuel_item_count_any")
    t.equal(v.conditions[1].condition.first_signal.name, "coal")
    t.equal(v.conditions[1].condition.first_signal.type, "item")
    t.equal(v.conditions[1].condition.comparator, "<")
    t.equal(v.conditions[1].condition.constant, 10)
    t.equal(v.targets[1].station, "Fuel")
    t.equal(v.targets[1].wait_conditions[1].type, "inactivity")
    t.equal(v.targets[1].wait_conditions[1].ticks, 120)
  end,
  ["two trains outside a group may have different interrupts with the same name (unknown 1)"] = function(t)
    local a, b = train(t, 1), train(t, 11)
    a.get_schedule().add_interrupt(REFUEL)
    b.get_schedule().add_interrupt({ name = "Refuel", conditions = { { type = "empty", compare_type = "and" } }, targets = { { station = "Other" } } })
    local doc = read(t)
    t.equal(#doc.train_groups, 0, "no groups")
    local refuel = find(doc.interrupts, "Refuel")
    t.equal(#refuel.versions, 2)
    t.equal(refuel.versions[1].trains, 1)
    t.equal(refuel.versions[2].trains, 1)
  end,
  ["a stop with no limit reads as the largest number (unknown 4)"] = function(t)
    rails(t, 1)
    local s = t.surface.create_entity({ name = "train-stop", position = { 11, 3 }, direction = defines.direction.east, force = t.player.force })
    t.equal(s.trains_limit, 4294967295)
    s.trains_limit = 3
    s.trains_limit = nil
    t.equal(s.trains_limit, 4294967295)
  end,
  ["a train of another team is left out"] = function(t)
    rails(t, 1)
    local loco = t.surface.create_entity({ name = "locomotive", position = { 0, 1 }, direction = defines.direction.east, force = game.forces["enemy"] })
    loco.train.get_schedule().group = "Theirs"
    t.ok(not find(read(t).train_groups, "Theirs"))
  end,
}
