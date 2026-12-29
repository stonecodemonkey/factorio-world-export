-- The mod's own JSON writer: lists, objects, null, numbers and text.
local json = require("json")

local function is(got, want)
  assert(got == want, "\n got: " .. tostring(got) .. "\nwant: " .. tostring(want))
end

return {
  ["an empty list is [] and an empty object is {}"] = function()
    is(json.encode(json.list({})), "[]")
    is(json.encode({}), "{}")
  end,
  ["a list keeps its order"] = function()
    is(json.encode({ 3, 1, 2 }), "[3,1,2]")
    is(json.encode(json.list({ "b", "a" })), '["b","a"]')
  end,
  ["object keys are sorted"] = function()
    is(json.encode({ b = 1, a = 2, c = { z = true, y = false } }), '{"a":2,"b":1,"c":{"y":false,"z":true}}')
  end,
  ["null is written as null"] = function()
    is(json.encode({ a = json.null }), '{"a":null}')
    is(json.encode(json.list({ json.null })), "[null]")
  end,
  ["whole numbers have no decimal point, others keep their value"] = function()
    is(json.encode({ 0, -5, 4294967295, 0.5 }), "[0,-5,4294967295,0.5]")
  end,
  ["text is escaped"] = function()
    is(json.encode('a"b\\c\nd\te' .. string.char(1)), '"a\\"b\\\\c\\nd\\te\\u0001"')
  end,
  ["text that is not plain English passes through"] = function()
    is(json.encode("Eisen-Bahnhof ü [item=iron-plate]"), '"Eisen-Bahnhof ü [item=iron-plate]"')
  end,
  ["something it can't write is an error, never a silent null"] = function()
    local ok, err = pcall(json.encode, { a = { b = print } })
    assert(not ok and tostring(err):find("function", 1, true), tostring(err))
  end,
  ["numbers that JSON can't hold become null"] = function()
    is(json.encode({ 1 / 0, -1 / 0, 0 / 0 }), "[null,null,null]")
  end,
}
