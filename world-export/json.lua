-- A small JSON writer. Plain Lua with no game calls, so it can be tested by itself.
-- Unlike helpers.table_to_json it writes empty lists as [], writes null, and sorts object keys,
-- so the same world always gives the same file.
local json = {}

local LIST = {}
json.null = setmetatable({}, { __tostring = function() return "null" end })
local null = json.null

-- Marks a table as a list, so it is written as [] even when empty.
function json.list(t)
  return setmetatable(t or {}, LIST)
end

local escapes = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function escape_char(c) return escapes[c] or string.format("\\u%04x", c:byte()) end

local function encode_number(n)
  if n ~= n or n == math.huge or n == -math.huge then return "null" end
  if n == math.floor(n) and n < 2 ^ 53 and n > -2 ^ 53 then return string.format("%d", n) end
  return string.format("%.17g", n)
end

local sort = table.sort
local concat = table.concat
local tostring_ = tostring

-- Returns an encode function that remembers escaped text between calls. Use one for many
-- small encodes in a row; drop it afterwards.
function json.encoder()
  local strings = {} -- the same text is escaped once
  local key_strings = {} -- "key": for object keys
  local out, n

  local function str(s)
    local e = strings[s]
    if not e then
      if s:find('[%c"\\]') then
        e = '"' .. s:gsub('[%c"\\]', escape_char) .. '"'
      else
        e = '"' .. s .. '"'
      end
      strings[s] = e
    end
    return e
  end

  local encode
  encode = function(v)
    local kind = type(v)
    if kind == "string" then
      n = n + 1; out[n] = str(v)
    elseif kind == "number" then
      n = n + 1; out[n] = encode_number(v)
    elseif kind == "boolean" then
      n = n + 1; out[n] = v and "true" or "false"
    elseif kind == "table" then
      if v == null then
        n = n + 1; out[n] = "null"
      elseif getmetatable(v) == LIST or v[1] ~= nil then
        local len = #v
        if len == 0 then
          n = n + 1; out[n] = "[]"
        else
          n = n + 1; out[n] = "["
          for i = 1, len do
            if i > 1 then n = n + 1; out[n] = "," end
            encode(v[i])
          end
          n = n + 1; out[n] = "]"
        end
      else
        local keys, count = {}, 0
        for k in pairs(v) do count = count + 1; keys[count] = k end
        if count == 0 then
          n = n + 1; out[n] = "{}"
        else
          for i = 1, count do
            local k = keys[i]
            if type(k) ~= "string" then keys[i] = tostring_(k) end
          end
          sort(keys)
          for i = 1, count do
            local k = keys[i]
            local ks = key_strings[k]
            if not ks then
              ks = str(k) .. ":"
              key_strings[k] = ks
            end
            n = n + 1; out[n] = (i == 1) and ("{" .. ks) or ("," .. ks)
            local item = v[k]
            if item == nil then item = v[tonumber(k)] end
            encode(item)
          end
          n = n + 1; out[n] = "}"
        end
      end
    else -- a game object, for example: writing null would lose it without a word
      error("can't write a " .. kind .. " to the file: " .. tostring_(v))
    end
  end

  return function(value)
    out, n = {}, 0
    encode(value)
    return concat(out)
  end
end

function json.encode(value)
  return json.encoder()(value)
end

return json
