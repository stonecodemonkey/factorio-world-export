-- What the team has unlocked, and its platforms, as the game reports them.
local function read(t)
  local text = remote.call("world-export", "export_json", t.player.index)
  return helpers.json_to_table(text), text
end

local function has(list, want)
  for _, v in pairs(list) do
    if v == want or (type(v) == "table" and v.name == want) then return v end
  end
end

return {
  ["a recipe is listed once it is unlocked"] = function(t)
    local recipe = t.player.force.recipes["long-handed-inserter"]
    t.ok(not has(read(t).recipes, "long-handed-inserter"), "not yet")
    t.ok(has(read(t).recipes, "iron-chest"), "known from the start")
    recipe.enabled = true
    t.ok(has(read(t).recipes, "long-handed-inserter"), "unlocked")
    recipe.enabled = false
  end,
  ["the game's own placeholders are left out"] = function(t)
    local doc = read(t)
    t.ok(not has(doc.recipes, "recipe-unknown"), "recipe")
    t.ok(not has(doc.recipes, "parameter-0"), "blueprint parameter")
    t.ok(not has(doc.qualities, "quality-unknown"), "quality")
    t.ok(not has(doc.space_locations, "space-location-unknown"), "place")
  end,
  ["quality levels are listed once they are unlocked"] = function(t)
    t.equal(read(t).qualities[1], "normal")
    if not prototypes.quality["rare"] then return end
    t.ok(not has(read(t).qualities, "rare"), "not yet")
    t.player.force.unlock_quality("rare")
    t.ok(has(read(t).qualities, "rare"), "unlocked")
    t.player.force.lock_quality("rare")
  end,
  ["planets are listed once they are found"] = function(t)
    t.equal(has(read(t).space_locations, "nauvis").planet, true)
    if not prototypes.space_location["vulcanus"] then return end
    local f = t.player.force
    t.ok(not has(read(t).space_locations, "vulcanus"), "not yet")
    f.unlock_space_location("vulcanus")
    f.unlock_space_location("solar-system-edge")
    t.equal(has(read(t).space_locations, "vulcanus").planet, true)
    t.equal(has(read(t).space_locations, "solar-system-edge").planet, false)
    f.lock_space_location("vulcanus")
    f.lock_space_location("solar-system-edge")
  end,
  ["platforms are listed until they are being deleted"] = function(t)
    if not prototypes.item["space-platform-starter-pack"] then
      local _, text = read(t)
      t.ok(text:find('"space_platforms":[]', 1, true), "an empty list without Space Age")
      return
    end
    local p = t.player.force.create_space_platform({ name = "Ice hauler", planet = "nauvis", starter_pack = "space-platform-starter-pack" })
    p.apply_starter_pack()
    t.equal(has(read(t).space_platforms, "Ice hauler").location, "nauvis")
    p.destroy(60)
    t.ok(not has(read(t).space_platforms, "Ice hauler"), "being deleted")
  end,
}
