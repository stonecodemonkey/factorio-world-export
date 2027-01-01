-- Logistic groups and research from a real game.
local function read(t)
  return helpers.json_to_table(remote.call("world-export", "export_json", t.player.index))
end

local function find(list, name, kind)
  for _, v in pairs(list) do
    if v.name == name and (kind == nil or v.kind == kind) then return v end
  end
end

return {
  ["the planet an item is imported from is written by name, and only when set"] = function(t)
    local chest = t.surface.create_entity({ name = "requester-chest", position = { 3, 8 }, force = t.player.force })
    local section = chest.get_logistic_sections().add_section("Imports")
    local function item(name) return { type = "item", name = name, quality = "normal", comparator = "=" } end
    section.set_slot(1, { value = item("iron-plate"), min = 5, import_from = "nauvis" })
    section.set_slot(2, { value = item("coal"), min = 5 })
    local text = remote.call("world-export", "export_json", t.player.index)
    local found
    for _, g in pairs(helpers.json_to_table(text).logistic_groups) do
      if g.name == "Imports" then found = g end
    end
    t.equal(found.items[1].import_from, "nauvis")
    t.ok(not text:find('"import_from":null', 1, true), "no null: " .. text)
    t.equal(found.items[2].import_from, nil)
  end,
  ["logistic groups of both kinds are listed with their items"] = function(t)
    local f = t.player.force
    local cc = t.surface.create_entity({ name = "constant-combinator", position = { 3, 3 }, force = f })
    local s = cc.get_control_behavior().add_section("Mall test")
    s.set_slot(1, { value = { type = "item", name = "iron-plate", quality = "normal", comparator = "=" }, min = 100 })
    s.set_slot(2, { value = { type = "virtual", name = "signal-A", quality = "normal", comparator = "=" }, min = 5 })
    local chest = t.surface.create_entity({ name = "requester-chest", position = { 6, 3 }, force = f })
    chest.get_logistic_sections().add_section("Mall test")
    local rp = t.surface.create_entity({ name = "roboport", position = { 12, 12 }, force = f })
    rp.get_logistic_sections().add_section("Robots test")

    local doc = read(t)
    local mall = find(doc.logistic_groups, "Mall test", "with_trash")
    t.ok(mall, "Mall test listed")
    t.equal(mall.members, 2)
    t.equal(#mall.items, 2)
    t.equal(mall.items[1].name, "iron-plate")
    t.equal(mall.items[1].type, "item")
    t.equal(mall.items[1].quality, "normal")
    t.equal(mall.items[1].min, 100)
    t.equal(mall.items[2].name, "signal-A")
    t.equal(mall.items[2].type, "virtual")
    local robots = find(doc.logistic_groups, "Robots test", "roboport")
    t.ok(robots, "roboport group listed")
    t.equal(#robots.items, 0)
  end,
  ["research without an end is not listed, as the format says"] = function(t)
    local f, tried = t.player.force, 0
    for name, tech in pairs(f.technologies) do
      if tried < 3 and tech.prototype.max_level > 1000 then
        tried = tried + 1
        local before = tech.level
        tech.level = before + 2
        t.equal(tech.level, before + 2)
        for _, n in pairs(helpers.json_to_table(remote.call("world-export", "export_json", t.player.index)).research) do
          t.ok(n ~= name, name .. " is not listed")
        end
        tech.level = before
      end
    end
    t.ok(tried > 0, "the game has research without an end")
  end,
  ["the file has how much research adds to artillery's range"] = function(t)
    local f = t.player.force
    t.equal(read(t).artillery_range_modifier, 0)
    -- By the technology itself, so the file is checked against what the player researches.
    local tech
    for _, v in pairs(f.technologies) do
      for _, effect in pairs(v.prototype.effects) do
        if effect.type == "artillery-range" and v.prototype.max_level > 1000 then tech = v end
      end
    end
    t.ok(tech, "the game has a technology for artillery's range")
    local before = tech.level
    tech.level = before + 3
    local added = f.artillery_range_modifier
    t.ok(math.abs(added - 0.9) < 1e-9, "three levels add 0.9, not " .. added)
    -- The game's own JSON reader can be off in the last digit.
    t.ok(math.abs(read(t).artillery_range_modifier - added) < 1e-12, "the file has what the game has")
    tech.level = before
    t.equal(read(t).artillery_range_modifier, 0)
  end,
  ["research lists what is researched, and only that"] = function(t)
    local f = t.player.force
    f.technologies["automation"].researched = true
    f.technologies["logistics"].researched = true
    local doc = read(t)
    local seen = {}
    for _, n in pairs(doc.research) do seen[n] = true end
    t.ok(seen["automation"] and seen["logistics"], "both listed")
    local count = 0
    for _, tech in pairs(f.technologies) do if tech.researched then count = count + 1 end end
    t.equal(#doc.research, count)
    t.ok(not seen["steel-processing"] or f.technologies["steel-processing"].researched, "unresearched is left out")
    f.technologies["automation"].researched = false
    f.technologies["logistics"].researched = false
  end,
}
