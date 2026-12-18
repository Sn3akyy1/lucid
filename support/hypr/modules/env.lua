-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

hl.env("XCURSOR_SIZE", "24")
-- needs the matching icon theme installed; Quickshell falls back without it
-- hl.env("QS_ICON_THEME", "FairyWren_Light")
-- needs the aosp-cursors package
-- hl.env("XCURSOR_THEME", "aosp-cursors")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

-- vmware's svga3d cannot finish hyprland's page flips — black desktop with
-- a live cursor. dmi-detected so it holds in any session; decorations.lua
-- reads the same flag for its cheaper blur
LUCID_VMWARE = false
do
  local f = io.open("/sys/class/dmi/id/sys_vendor", "r")
  if f then
    LUCID_VMWARE = (f:read("*l") or ""):lower():find("vmware", 1, true) ~= nil
    f:close()
  end
end

if LUCID_VMWARE then
  -- the dri override does the real work: aquamarine's egl path ignores
  -- LIBGL_ALWAYS_SOFTWARE and keeps picking svga3d without it
  hl.env("LIBGL_ALWAYS_SOFTWARE", "1")
  hl.env("GALLIUM_DRIVER", "llvmpipe")
  hl.env("MESA_LOADER_DRIVER_OVERRIDE", "llvmpipe")
  hl.env("WLR_NO_HARDWARE_CURSORS", "1")
end
