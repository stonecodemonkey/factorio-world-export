-- The export as the game builds it, read through the mod's remote interface.
local function stop(t, x, y, name)
  local e = t.surface.create_entity({ name = "train-stop", position = { x, y }, direction = defines.direction.east, force = t.player.force })
  e.backer_name = name
  return e
end

local function read(t)
  local text = remote.call("world-export", "export_json", t.player.index)
  return helpers.json_to_table(text), text
end

local function find(list, name)
  for _, v in pairs(list) do
    if v.name == name then return v end
  end
end

return {
  ["the file has the save and the train stops with their limits"] = function(t)
    local a = stop(t, 11, 3, "Iron")
    local b = stop(t, 11, 13, "Iron")
    stop(t, 11, 23, "Copper")
    a.trains_limit = 2
    b.trains_limit = 1
    local doc, text = read(t)
    t.equal(doc.format, "world-export")
    t.equal(doc.format_version, 1)
    t.ok(doc.save.id:match("^w%-%d+$"), "save id " .. tostring(doc.save.id))
    t.equal(doc.save.factorio_version, helpers.game_version)
    t.equal(doc.save.mod_version, script.active_mods["world-export"])
    t.equal(doc.save.tick, game.tick)
    local iron = find(doc.train_stops, "Iron")
    t.ok(iron, "Iron is listed")
    t.equal(iron.count, 2)
    t.equal(iron.stops[1].limit, 1)
    t.equal(iron.stops[2].limit, 2)
    t.equal(iron.stops[1].surface, t.surface.name)
    t.equal(iron.stops[1].limit_by_circuit, false)
    t.ok(text:find('"name":"Copper","stops":%[{"limit":null'), "Copper has no limit: " .. text)
    t.ok(text:find('"name":null'), "no save name is null")
  end,
  ["a stop whose limit is set by a circuit says so"] = function(t)
    local a = stop(t, 11, 3, "Circuit stop")
    a.get_or_create_control_behavior().set_trains_limit = true
    local doc = read(t)
    t.equal(find(doc.train_stops, "Circuit stop").stops[1].limit_by_circuit, true)
  end,
  ["the example for docs/export-format.md"] = function(t)
    for x = -21, 21, 2 do
      t.surface.create_entity({ name = "straight-rail", position = { x, 1 }, direction = defines.direction.east, force = t.player.force })
    end
    local s1 = stop(t, 11, 3, "Iron [item=iron-ore]")
    s1.trains_limit = 2
    stop(t, -9, 3, "Smelter")
    local loco = t.surface.create_entity({ name = "locomotive", position = { 0, 1 }, direction = defines.direction.east, force = t.player.force })
    local s = loco.train.get_schedule()
    s.add_record({ station = "Iron [item=iron-ore]", wait_conditions = { { type = "full", compare_type = "and" } } })
    s.add_record({ station = "Smelter", wait_conditions = { { type = "empty", compare_type = "and" }, { type = "time", ticks = 1800, compare_type = "or" } } })
    s.add_interrupt({ name = "Refuel", conditions = { { type = "fuel_item_count_any", compare_type = "and",
      condition = { first_signal = { type = "item", name = "coal" }, comparator = "<", constant = 10 } } },
      targets = { { station = "Fuel", wait_conditions = { { type = "inactivity", ticks = 120, compare_type = "and" } } } } })
    s.group = "Iron ore"
    local cc = t.surface.create_entity({ name = "constant-combinator", position = { 3, 8 }, force = t.player.force })
    cc.get_control_behavior().add_section("Mall").set_slot(1, { value = { type = "item", name = "iron-gear-wheel", quality = "normal", comparator = "=" }, min = 200 })
    t.player.force.technologies["automation"].researched = true
    local text = remote.call("world-export", "export_json", t.player.index)
    t.note(text)
    t.player.force.technologies["automation"].researched = false
    cc.destroy()
  end,
  ["a signal with a quality in a train's condition keeps it as text"] = function(t)
    local quality = prototypes.quality["rare"] and "rare" or "normal"
    for x = -3, 3, 2 do
      t.surface.create_entity({ name = "straight-rail", position = { x, 1 }, direction = defines.direction.east, force = t.player.force })
    end
    local loco = t.surface.create_entity({ name = "locomotive", position = { 0, 1 }, direction = defines.direction.east, force = t.player.force })
    local s = loco.train.get_schedule()
    s.add_record({ station = "Rare stop", wait_conditions = { { type = "item_count", compare_type = "and",
      condition = { first_signal = { type = "item", name = "iron-plate", quality = quality }, comparator = ">", constant = 5 } } } })
    s.group = "Quality check"
    local doc, text = read(t)
    t.ok(find(doc.train_groups, "Quality check"), "the group is listed")
    t.ok(quality == "normal" or text:find('"quality":"rare"', 1, true), "the signal's quality is text: " .. text)
  end,
  ["a stop of another team is not listed"] = function(t)
    local other = game.forces["enemy"]
    local e = t.surface.create_entity({ name = "train-stop", position = { 11, 3 }, direction = defines.direction.east, force = other })
    e.backer_name = "Theirs"
    local doc = read(t)
    t.ok(not find(doc.train_stops, "Theirs"), "the other team's stop is left out")
  end,
  -- The save name setting is checked in tests/inside: only the mod itself may change its setting.
  ["without a save name the file is named after the ID"] = function(t)
    local doc = read(t)
    t.equal(remote.call("world-export", "file_name"), "world-export/" .. doc.save.id .. ".json")
  end,
  ["exporting writes the file and returns its name"] = function(t)
    local name = remote.call("world-export", "export", t.player.index)
    t.equal(name, remote.call("world-export", "file_name"))
  end,
  ["the save's ID stays the same after loading"] = {
    before = function(t) t.data.id = read(t).save.id end,
    after = function(t) t.equal(read(t).save.id, t.data.id) end,
  },
}
