-- The save's ID and the file name.
local names = require("names")

local function is(got, want)
  assert(got == want, "\n got: " .. tostring(got) .. "\nwant: " .. tostring(want))
end

return {
  ["the ID is made from the map's seed"] = function()
    is(names.save_id(1234567890), "w-1234567890")
  end,
  ["without a save name the file is named after the ID"] = function()
    is(names.file_name("", "w-1-2"), "world-export/w-1-2.json")
    is(names.file_name(nil, "w-1-2"), "world-export/w-1-2.json")
    is(names.file_name("   ", "w-1-2"), "world-export/w-1-2.json")
  end,
  ["a save name is used, trimmed"] = function()
    is(names.file_name("  Megabase 2 ", "w-1-2"), "world-export/Megabase 2.json")
  end,
  ["characters that can't be in a file name become _"] = function()
    is(names.file_name('a/b\\c:d*e?f"g<h>i|j', "w-1-2"), "world-export/a_b_c_d_e_f_g_h_i_j.json")
    is(names.file_name("a\nb", "w-1-2"), "world-export/a_b.json")
  end,
  ["letters of every language are kept, so two names stay different"] = function()
    is(names.file_name("Ölwerk", "w-1-2"), "world-export/Ölwerk.json")
    is(names.file_name("База 1", "w-1-2"), "world-export/База 1.json")
  end,
  ["a long name is never cut in the middle of a letter"] = function()
    is(names.file_name(string.rep("a", 99) .. "Ö", "w-1-2"), "world-export/" .. string.rep("a", 99) .. ".json")
    is(names.file_name(string.rep("a", 98) .. "Öb", "w-1-2"), "world-export/" .. string.rep("a", 98) .. "Ö.json")
    is(names.file_name(string.rep("a", 98) .. "基地", "w-1-2"), "world-export/" .. string.rep("a", 98) .. ".json")
  end,
  ["names that Windows keeps for itself get a _"] = function()
    is(names.file_name("con", "w-1-2"), "world-export/con_.json")
    is(names.file_name("NUL.x", "w-1-2"), "world-export/NUL_.x.json")
    is(names.file_name("COM1", "w-1-2"), "world-export/COM1_.json")
    is(names.file_name("Console", "w-1-2"), "world-export/Console.json")
  end,
  ["a name that is only dots, or would climb out of the folder, falls back to the ID"] = function()
    is(names.file_name("..", "w-1-2"), "world-export/w-1-2.json")
    is(names.file_name(".", "w-1-2"), "world-export/w-1-2.json")
    is(names.file_name("../../x", "w-1-2"), "world-export/.._.._x.json")
  end,
  ["a very long name is cut to 100 characters"] = function()
    local f = names.file_name(string.rep("a", 300), "w-1-2")
    is(f, "world-export/" .. string.rep("a", 100) .. ".json")
  end,
  ["the save name for the file is null when empty"] = function()
    is(names.clean_label("  x  "), "x")
    is(names.clean_label("   "), nil)
    is(names.clean_label(nil), nil)
  end,
}
