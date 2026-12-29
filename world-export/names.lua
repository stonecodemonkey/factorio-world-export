-- The save's ID and the file name. Plain Lua with no game calls.
local names = {}

names.folder = "world-export/"
local MAX_LENGTH = 100

function names.save_id(seed)
  return string.format("w-%d", seed)
end

-- The player's "Save name" setting, trimmed. nil when empty.
function names.clean_label(label)
  if type(label) ~= "string" then return nil end
  local trimmed = label:match("^%s*(.-)%s*$")
  if trimmed == "" then return nil end
  return trimmed
end

-- At most `max` bytes, without cutting a letter that takes several bytes in two.
local function cut(text, max)
  if #text <= max then return text end
  while max > 0 and text:byte(max + 1) >= 128 and text:byte(max + 1) < 192 do max = max - 1 end
  return text:sub(1, max)
end

-- Older versions of Windows can't open files with these names, whatever follows the first dot.
local function reserved(stem)
  stem = stem:upper()
  return stem == "CON" or stem == "PRN" or stem == "AUX" or stem == "NUL" or stem:match("^COM%d$") or stem:match("^LPT%d$")
end

function names.file_name(label, save_id)
  local base = names.clean_label(label)
  if base then
    base = cut(base:gsub('[%c<>:"/\\|?*]', "_"), MAX_LENGTH):match("^%s*(.-)%s*$")
    local stem, rest = base:match("^([^.]*)(.*)$")
    if reserved(stem) then base = stem .. "_" .. rest end
    if base:match("^%.*$") then base = nil end
  end
  return names.folder .. (base or save_id) .. ".json"
end

return names
