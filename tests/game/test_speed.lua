-- Cost: one export in a large base of 1,000 trains and 2,000 stops (spec section 5: target under 50 ms).
local ROWS, LENGTH = 10, 1200

return {
  ["one export in a base with 1,000 trains and 2,000 stops"] = function(t)
    local f = t.player.force
    local trains, stops = 0, 0
    for row = 0, ROWS - 1 do
      local y = row * 10 + 1
      for x = 1, LENGTH, 2 do
        t.surface.create_entity({ name = "straight-rail", position = { x, y }, direction = defines.direction.east, force = f })
      end
      for i = 0, 99 do
        local loco = t.surface.create_entity({ name = "locomotive", position = { 6 + i * 12, y }, direction = defines.direction.east, force = f })
        if loco then
          trains = trains + 1
          local s = loco.train.get_schedule()
          if i % 2 == 0 then
            s.group = "Group " .. (row * 5 + i % 10)
          end
          s.add_record({ station = "Load " .. (i % 40), wait_conditions = { { type = "full", compare_type = "and" } } })
          s.add_record({ station = "Unload " .. (i % 40), wait_conditions = { { type = "empty", compare_type = "and" }, { type = "time", ticks = 600, compare_type = "or" } } })
          s.add_interrupt({ name = "Refuel " .. (i % 5), conditions = { { type = "fuel_item_count_any", compare_type = "and",
            condition = { first_signal = { type = "item", name = "coal" }, comparator = "<", constant = 10 } } },
            targets = { { station = "Fuel", wait_conditions = { { type = "inactivity", ticks = 120, compare_type = "and" } } } } })
        end
      end
      for i = 0, 199 do
        local e = t.surface.create_entity({ name = "train-stop", position = { 3 + i * 6, y + 2 }, direction = defines.direction.east, force = f })
        if e then
          stops = stops + 1
          e.backer_name = "Station " .. (i % 300) .. " row " .. row
          if i % 3 == 0 then e.trains_limit = 2 end
        end
      end
    end
    t.equal(trains, 1000, "trains built")
    t.equal(stops, 2000, "stops built")
    local text = remote.call("world-export", "export_json", t.player.index)
    t.note(string.format("file size %d kB", math.floor(#text / 1024)))
    local doc = helpers.json_to_table(text)
    t.equal(#doc.train_stops, 2000)
    t.ok(#doc.train_groups > 0 and #doc.interrupts == 5, "groups " .. #doc.train_groups .. " interrupts " .. #doc.interrupts)
    t.measure("build the export text (1,000 trains, 2,000 stops)", 5, function()
      remote.call("world-export", "export_json", t.player.index)
    end)
    t.measure("press the button: build and write the file", 5, function()
      remote.call("world-export", "export", t.player.index)
    end)
  end,
}
