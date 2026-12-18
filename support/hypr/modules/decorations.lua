-----------------------
---- LOOK AND FEEL ----
-----------------------

-- window borders follow Lucid's palette. the shell's own colour cache is
-- written for every theme (matugen, pywal, the static ones, light mode), so
-- this reads that rather than a matugen-only template, and the shell calls
-- LucidBorders.apply() whenever the palette changes under a running session
local palette = os.getenv("HOME") .. "/.cache/quickshell/matugen.json"

local function role(json, name, fallback)
  local hex = json:match('"' .. name .. '"%s*:%s*"#(%x%x%x%x%x%x)')
  return "rgb(" .. string.lower(hex or fallback) .. ")"
end

local function borders()
  local f = io.open(palette, "r")
  local json = f and f:read("a") or ""
  if f then f:close() end
  -- the inactive one faint, as Settings > Windows draws it
  return role(json, "primary", "a8c7fa"), role(json, "outline_variant", "44474f")
end

LucidBorders = {}

function LucidBorders.apply()
  local active, inactive = borders()
  hl.config({
    ["general.col.active_border"]   = active,
    ["general.col.inactive_border"] = inactive,
  })
end

local active_border, inactive_border = borders()

hl.config({
  general = {
    gaps_in = 2,
    gaps_out = 20,
    border_size = 2,
    col = {
      active_border   = active_border,
      inactive_border = inactive_border,
    },
    resize_on_border = false,
    allow_tearing    = false,
    layout           = "dwindle",
  },

  decoration = {
    rounding       = 25,
    rounding_power = 2,
    active_opacity   = 1.0,
    inactive_opacity = 1.0,
    shadow = {
      enabled      = false,
      range        = 20,
      render_power = 3,
      color        = "rgba(00000099)",
    },
    blur = {
      enabled        = true,
      -- on vmware's software renderer the full blur is a slideshow;
      -- env.lua flags those machines and they get the cheap version
      size           = LUCID_VMWARE and 3 or 9,
      passes         = LUCID_VMWARE and 1 or 3,
      vibrancy       = 0,
      noise          = 0,
      ignore_opacity = true,
    },
  },

dwindle = {
    preserve_split = false,
},

  animations = {
    enabled = true,
  },
})