-- "Save name": a per-save name for the export file. Map settings are kept in each save.
data:extend({
  {
    type = "string-setting",
    name = "world-export-save-name",
    setting_type = "runtime-global",
    default_value = "",
    allow_blank = true,
    order = "a",
  },
})
