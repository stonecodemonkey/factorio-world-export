-- The "Export world" button on the shortcut bar.
data:extend({
  {
    type = "shortcut",
    name = "world-export",
    order = "z[world-export]",
    action = "lua",
    icon = "__world-export__/graphics/export-x56.png",
    icon_size = 56,
    small_icon = "__world-export__/graphics/export-x24.png",
    small_icon_size = 24,
  },
})
