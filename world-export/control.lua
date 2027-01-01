-- World export: when the player presses the button, write what the world knows to a JSON file.
-- This file reads the game. export.lua builds the document; json.lua writes it.
local export = require("export")
local json = require("json")
local names = require("names")

local SHORTCUT = "world-export"
local SETTING = "world-export-save-name"

-- The map's seed never changes and is in every copy of the save, saved or not, so nothing has to be stored.
local function save_id()
  local surface = game.surfaces["nauvis"] or game.surfaces[1]
  return names.save_id(surface.map_gen_settings.seed)
end

local function save_label()
  local s = settings.global[SETTING]
  return names.clean_label(s and s.value)
end

local function file_name()
  return names.file_name(save_label(), save_id())
end

local function read_stops(force)
  local stops = {}
  for _, e in ipairs(game.train_manager.get_train_stops({ force = force })) do
    if e.valid then
      local cb = e.get_control_behavior()
      stops[#stops + 1] = {
        name = e.backer_name or "",
        surface = e.surface.name,
        limit = e.trains_limit,
        by_circuit = cb and cb.set_trains_limit or false,
      }
    end
  end
  return stops
end

-- Each schedule as plain data. Trains in one group share one schedule (spec unknown 7), so a
-- group's schedule is read once, from its lowest train ID, and the other trains are only counted.
local function read_trains(force)
  local all = {}
  for _, train in ipairs(game.train_manager.get_trains({ force = force })) do
    if train.valid then all[#all + 1] = { id = train.id, train = train } end
  end
  table.sort(all, function(a, b) return a.id < b.id end)
  local trains, by_group = {}, {}
  for _, t in ipairs(all) do
    local schedule = t.train.get_schedule()
    local group = schedule.group
    if group == "" then group = nil end
    local seen = group and by_group[group]
    if seen then
      seen.count = seen.count + 1
    else
      local entry = { id = t.id, group = group, count = 1, records = schedule.get_records(), interrupts = schedule.get_interrupts() }
      trains[#trains + 1] = entry
      if group then by_group[group] = entry end
    end
  end
  return trains
end

-- The game gives some values as an object with a name, where the file needs the name.
local function name_of(v)
  if type(v) == "userdata" or type(v) == "table" then return v.name end
  return v
end

local function plain_filters(filters)
  local out = {}
  for i, f in ipairs(filters) do
    out[i] = { value = f.value, min = f.min, max = f.max, minimum_delivery_count = f.minimum_delivery_count,
      import_from = name_of(f.import_from), request_from = f.request_from }
  end
  return out
end

local function read_logistic_groups(force)
  local groups = {}
  for kind, type_id in pairs(defines.logistic_group_type) do
    for _, name in ipairs(force.get_logistic_groups(type_id)) do
      local g = force.get_logistic_group(name, type_id)
      if g then
        groups[#groups + 1] = { name = name, kind = kind, members = #g.members, filters = plain_filters(g.filters) }
      end
    end
  end
  return groups
end

local function read_research(force)
  local found = {}
  for name, tech in pairs(force.technologies) do
    if tech.researched then found[#found + 1] = name end
  end
  return found
end

-- Hidden recipes and places don't show in the game's own lists. Parameters are placeholders in blueprints.
local function read_recipes(force)
  local found = {}
  for name, recipe in pairs(force.recipes) do
    if recipe.enabled and not recipe.hidden and not recipe.prototype.parameter then found[#found + 1] = name end
  end
  return found
end

-- Not by `hidden`: without the Quality mod, the game hides even "normal". Its placeholder is never unlocked.
local function read_qualities(force)
  local found = {}
  for name, quality in pairs(prototypes.quality) do
    if force.is_quality_unlocked(name) then found[#found + 1] = { name = name, level = quality.level } end
  end
  return found
end

local function read_space_locations(force)
  local found = {}
  for name, place in pairs(prototypes.space_location) do
    if not place.hidden and force.is_space_location_unlocked(name) then
      found[#found + 1] = { name = name, planet = game.planets[name] ~= nil }
    end
  end
  return found
end

local function read_space_platforms(force)
  local found = {}
  for index, platform in pairs(force.platforms) do
    if platform.valid and platform.scheduled_for_deletion == 0 then
      local place = platform.space_location
      found[#found + 1] = { index = index, name = platform.name, location = place and place.name }
    end
  end
  return found
end

local function build(player)
  local force = player.force
  return export.document({
    save = {
      id = save_id(),
      name = save_label(),
      tick = game.tick,
      factorio_version = helpers.game_version,
      mod_version = script.active_mods[script.mod_name],
    },
    stops = read_stops(force),
    trains = read_trains(force),
    logistic_groups = read_logistic_groups(force),
    research = read_research(force),
    artillery_range_modifier = force.artillery_range_modifier,
    recipes = read_recipes(force),
    qualities = read_qualities(force),
    space_locations = read_space_locations(force),
    space_platforms = read_space_platforms(force),
  })
end

local function export_for(player)
  local text = json.encode(build(player))
  local file = file_name()
  helpers.write_file(file, text, false, player.index)
  player.print({ "world-export.exported", "script-output/" .. file })
  return file
end

script.on_event(defines.events.on_lua_shortcut, function(e)
  if e.prototype_name ~= SHORTCUT then return end
  local player = game.get_player(e.player_index)
  if not (player and player.valid) then return end
  local ok, err = pcall(export_for, player)
  if not ok then
    log(err)
    player.print({ "world-export.failed", tostring(err) })
  end
end)

-- For tests and other mods. "export" does what the button does.
remote.add_interface("world-export", {
  export_json = function(player_index)
    return json.encode(build(game.get_player(player_index)))
  end,
  export = function(player_index)
    return export_for(game.get_player(player_index))
  end,
  file_name = function()
      return file_name()
  end,
})
