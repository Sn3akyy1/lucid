--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

local suppressMaximizeRule = hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})

hl.window_rule({
    name  = "float-lucid-settings",
    match = { class = "org.quickshell", title = "Lucid Settings" },

    float  = true,
    size   = "1180 800",
    center = true,
})

-- lucid's clock app keeps a window of its own size, floated in the middle
hl.window_rule({
    name  = "float-lucid-clock",
    match = { class = "^(lucid\\.clock)$" },

    float  = true,
    center = true,
})

-- and so does print, the printers app
hl.window_rule({
    name  = "float-lucid-print",
    match = { class = "^(lucid\\.print)$" },

    float  = true,
    center = true,
})

hl.window_rule({
    match = { class = "org.gnome.Calculator" },

    float  = true,
    size   = "200 400",
    center = true,
})

-- lucid's file choosers. the portal opens them with no parent window to hang
-- off, so they would tile. matched by the titles lucidprefs/pickfile.py and
-- the kde connect bridge pass, so the file manager itself is left alone
hl.window_rule({
    name  = "float-lucid-choosers",
    match = {
        class = "^(org\\.gnome\\.Nautilus|xdg-desktop-portal-gtk|xdg-desktop-portal-gnome|zenity|org\\.kde\\.kdialog|kdialog)$",
        title = "^(Choose an account picture|Choose a template|Choose a colour scheme|Export the palette|Add wallpaper|Choose image|Görsel seç|Bild auswählen|Elegir imagen|Выбрать изображение|Save received files to|Send files|Send to .+)$",
    },

    float  = true,
    center = true,
})

-- spotify runs under xwayland, where chromium draws its menus (the "..." app
-- menu among them) as windows of their own, each with a soft transparent
-- shadow round it. blurred, shadowed and rounded like a window, that margin
-- became a frosted frame round every menu. untitled floating xwayland windows
-- with no class are popups too (the drag fix above matches the same ones)
hl.window_rule({
    name  = "plain-xwayland-menus",
    match = {
        class    = "^([Ss]potify)?$",
        title    = "^$",
        xwayland = true,
        float    = true,
    },

    no_blur   = true,
    no_shadow = true,
    rounding  = 0,
    decorate  = false,
})
