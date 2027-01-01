-- Builds the export document from plain data that control.lua reads from the game.
-- Plain Lua with no game calls, so it can be tested by itself.
-- The layout is described in docs/export-format.md. Change both together.
local json = require("json")

local export = {}

export.FORMAT_VERSION = 1
local NO_LIMIT = 4294967295

local function or_null(v)
  if v == nil then return json.null end
  return v
end

-- stops: array of { name, surface, limit, by_circuit }
function export.train_stops(stops)
  local by_name, order = {}, {}
  for _, s in ipairs(stops) do
    local entry = by_name[s.name]
    if not entry then
      entry = { name = s.name, stops = json.list() }
      by_name[s.name] = entry
      order[#order + 1] = s.name
    end
    local limit = s.limit
    if limit == nil or limit >= NO_LIMIT then limit = json.null end
    entry.stops[#entry.stops + 1] = { surface = s.surface, limit = limit, limit_by_circuit = s.by_circuit and true or false }
  end
  table.sort(order)
  local result = json.list()
  for _, name in ipairs(order) do
    local entry = by_name[name]
    table.sort(entry.stops, function(a, b)
      if a.surface ~= b.surface then return a.surface < b.surface end
      local la = a.limit == json.null and NO_LIMIT or a.limit
      local lb = b.limit == json.null and NO_LIMIT or b.limit
      if la ~= lb then return la < lb end
      return a.limit_by_circuit and not b.limit_by_circuit
    end)
    entry.count = #entry.stops
    result[#result + 1] = entry
  end
  return result
end

local function signal(s)
  if type(s) ~= "table" then return nil end
  return { type = s.type or "item", name = s.name, quality = s.quality }
end

-- A WaitCondition, keeping only what the game gave. The game's `condition` is either a circuit
-- condition or an item with quality; the file names them `condition` and `item`.
function export.wait_condition(c)
  local out = {
    type = c.type,
    compare_type = c.compare_type or "and",
    ticks = c.ticks,
    station = c.station,
    planet = c.planet,
    damage = c.damage,
  }
  local cond = c.condition
  if type(cond) == "table" then
    if cond.first_signal or cond.second_signal or cond.comparator or cond.constant then
      out.condition = {
        first_signal = signal(cond.first_signal),
        comparator = cond.comparator,
        constant = cond.constant,
        second_signal = signal(cond.second_signal),
      }
    elseif cond.name then
      out.item = { name = cond.name, quality = cond.quality }
    end
  end
  return out
end

local function wait_conditions(list)
  local out = json.list()
  for i, c in ipairs(list or {}) do out[i] = export.wait_condition(c) end
  return out
end

-- ScheduleRecords. In a train's schedule, stops added for a moment or by an interrupt are left out.
function export.records(list, schedule_only)
  local out = json.list()
  for _, r in ipairs(list or {}) do
    if not (schedule_only and (r.temporary or r.created_by_interrupt)) then
      out[#out + 1] = { station = or_null(r.station), wait_conditions = wait_conditions(r.wait_conditions) }
    end
  end
  return out
end

local function interrupt_version(i)
  local conditions = wait_conditions(i.conditions)
  return {
    inside_interrupt = i.inside_interrupt and true or false,
    conditions = conditions,
    targets = export.records(i.targets, false),
  }
end

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

-- trains: array of { id, group (or nil), records, interrupts, count (optional) }
-- `count` says how many trains the entry stands for: control.lua reads a group's shared schedule once.
-- Returns the train groups and the interrupts, each sorted by name.
function export.trains(trains)
  table.sort(trains, function(a, b) return a.id < b.id end)
  local groups = {}
  local interrupts = {} -- name -> key -> version
  local encode = json.encoder()
  for _, train in ipairs(trains) do
    local count = train.count or 1
    if train.group then
      local g = groups[train.group]
      if not g then
        local names = json.list()
        for i, interrupt in ipairs(train.interrupts or {}) do names[i] = interrupt.name end
        g = { name = train.group, trains = 0, records = export.records(train.records, true), interrupts = names }
        groups[train.group] = g
      end
      g.trains = g.trains + count
    end
    for _, interrupt in ipairs(train.interrupts or {}) do
      local name = interrupt.name or ""
      local version = interrupt_version(interrupt)
      local key = encode(version)
      interrupts[name] = interrupts[name] or {}
      local seen = interrupts[name][key]
      if seen then
        seen.trains = seen.trains + count
      else
        version.trains = count
        interrupts[name][key] = version
      end
    end
  end

  local group_list = json.list()
  for _, name in ipairs(sorted_keys(groups)) do group_list[#group_list + 1] = groups[name] end

  local interrupt_list = json.list()
  for _, name in ipairs(sorted_keys(interrupts)) do
    local versions = json.list()
    local by_key = interrupts[name]
    for _, key in ipairs(sorted_keys(by_key)) do versions[#versions + 1] = { key = key, version = by_key[key] } end
    table.sort(versions, function(a, b)
      if a.version.trains ~= b.version.trains then return a.version.trains > b.version.trains end
      return a.key < b.key
    end)
    for i, v in ipairs(versions) do versions[i] = v.version end
    interrupt_list[#interrupt_list + 1] = { name = name, versions = versions }
  end
  return group_list, interrupt_list
end

local function logistic_item(f)
  local v = f.value
  if v == nil then return nil end
  local item = { min = f.min, max = f.max, import_from = f.import_from, request_from = f.request_from, minimum_delivery_count = f.minimum_delivery_count }
  if type(v) == "string" then
    item.name = v
  else
    if v.name == nil then return nil end
    item.type, item.name, item.quality, item.comparator = v.type, v.name, v.quality, v.comparator
  end
  return item
end

-- groups: array of { name, kind, members, filters }
function export.logistic_groups(groups)
  local result = json.list()
  for _, g in ipairs(groups) do
    local items = json.list()
    for _, f in ipairs(g.filters or {}) do
      local item = logistic_item(f)
      if item then items[#items + 1] = item end
    end
    result[#result + 1] = { name = g.name, kind = g.kind, members = g.members, items = items }
  end
  table.sort(result, function(a, b)
    if a.kind ~= b.kind then return a.kind < b.kind end
    return a.name < b.name
  end)
  return result
end

-- names: array of names, in any order
function export.sorted_names(names)
  local result = json.list()
  for i, n in ipairs(names) do result[i] = n end
  table.sort(result)
  return result
end

-- qualities: array of { name, level }. Lowest level first.
function export.qualities(qualities)
  table.sort(qualities, function(a, b)
    if a.level ~= b.level then return a.level < b.level end
    return a.name < b.name
  end)
  local result = json.list()
  for i, q in ipairs(qualities) do result[i] = q.name end
  return result
end

-- locations: array of { name, planet }
function export.space_locations(locations)
  table.sort(locations, function(a, b) return a.name < b.name end)
  local result = json.list()
  for i, l in ipairs(locations) do result[i] = { name = l.name, planet = l.planet } end
  return result
end

-- platforms: array of { index, name, location (or nil) }. Two platforms may share a name.
function export.space_platforms(platforms)
  table.sort(platforms, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.index < b.index
  end)
  local result = json.list()
  for i, p in ipairs(platforms) do result[i] = { name = p.name, location = or_null(p.location) } end
  return result
end

-- world: { save, stops, trains, logistic_groups, research, artillery_range_modifier, recipes, qualities, space_locations, space_platforms }
function export.document(world)
  local save = world.save
  local groups, interrupts = export.trains(world.trains or {})
  return {
    train_groups = groups,
    interrupts = interrupts,
    logistic_groups = export.logistic_groups(world.logistic_groups or {}),
    research = export.sorted_names(world.research or {}),
    artillery_range_modifier = world.artillery_range_modifier,
    recipes = export.sorted_names(world.recipes or {}),
    qualities = export.qualities(world.qualities or {}),
    space_locations = export.space_locations(world.space_locations or {}),
    space_platforms = export.space_platforms(world.space_platforms or {}),
    format = "world-export",
    format_version = export.FORMAT_VERSION,
    save = {
      id = save.id,
      name = or_null(save.name),
      tick = save.tick,
      factorio_version = save.factorio_version,
      mod_version = save.mod_version,
    },
    train_stops = export.train_stops(world.stops or {}),
  }
end

return export
