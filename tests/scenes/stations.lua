-- A scene to try the button: python tools/modkit.py look stations
-- Three stops: two named Iron (limits 1 and 2), one named Copper (no limit).
return function(s)
  for x = -21, 21, 2 do
    s.surface.create_entity({ name = "straight-rail", position = { x, 1 }, direction = defines.direction.east, force = s.player.force })
  end
  local function stop(x, name, limit)
    local e = s.surface.create_entity({ name = "train-stop", position = { x, 3 }, direction = defines.direction.east, force = s.player.force })
    e.backer_name = name
    if limit then e.trains_limit = limit end
  end
  stop(-9, "Iron", 1)
  stop(1, "Iron", 2)
  stop(11, "Copper")
end
