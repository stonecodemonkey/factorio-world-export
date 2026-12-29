-- Builds one scene in the visible game, for a person to look at.
local scene = require("scene")
script.on_init(function()
  game.autosave_enabled = false -- never push out the player's own autosaves
  local s = game.create_surface("modkit-look")
  s.generate_with_lab_tiles = true
  s.always_day = true
  s.request_to_generate_chunks({ 0, 0 }, 5)
  s.force_generate_chunk_requests()
end)
script.on_event(defines.events.on_player_created, function(e)
  local player = game.get_player(e.player_index)
  player.teleport({ 0, 0 }, game.surfaces["modkit-look"])
  player.force.research_all_technologies()
  scene({ player = player, surface = game.surfaces["modkit-look"] })
end)
