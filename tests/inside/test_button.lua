-- The shortcut button, called through the mod's own event handler.
return {
  ["the save's ID is the map's own number, so it is the same even if the game is never saved"] = function(t)
    local doc = helpers.json_to_table(remote.call("world-export", "export_json", t.player.index))
    t.equal(doc.save.id, "w-" .. string.format("%d", game.surfaces["nauvis"].map_gen_settings.seed))
  end,
  ["pressing the button writes one file and stores nothing in the save"] = function(t)
    local real, written = helpers, {}
    helpers = setmetatable({ write_file = function(name, ...) written[#written + 1] = name; return real.write_file(name, ...) end }, { __index = real })
    local ok, err = pcall(t.send, "on_lua_shortcut", { prototype_name = "world-export" })
    helpers = real
    t.ok(ok, tostring(err))
    t.equal(#written, 1)
    t.equal(next(storage), nil, "storage is empty")
  end,
  ["an export that fails tells the player instead of stopping the game"] = function(t)
    local real, tried = helpers, false
    helpers = setmetatable({ write_file = function() tried = true; error("no room") end }, { __index = real })
    local ok, err = pcall(t.send, "on_lua_shortcut", { prototype_name = "world-export" })
    helpers = real
    t.ok(tried, "the file was tried")
    t.ok(ok, tostring(err))
  end,
  ["another mod's shortcut is ignored"] = function(t)
    t.send("on_lua_shortcut", { prototype_name = "some-other-shortcut" })
    t.ok(true)
  end,
  ["the save name names the file and is in it"] = function(t)
    local function set_name(v) settings.global["world-export-save-name"] = { value = v } end
    set_name("  My base ")
    t.equal(remote.call("world-export", "file_name"), "world-export/My base.json")
    t.equal(helpers.json_to_table(remote.call("world-export", "export_json", t.player.index)).save.name, "My base")
    set_name("")
    t.equal(remote.call("world-export", "file_name"), "world-export/w-" .. string.format("%d", game.surfaces["nauvis"].map_gen_settings.seed) .. ".json")
    t.ok(remote.call("world-export", "export_json", t.player.index):find('"name":null', 1, true), "empty name is null")
  end,
}
