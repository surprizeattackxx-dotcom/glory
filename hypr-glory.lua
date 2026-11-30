-- GLORY: Hyprland side. `require("glory")` from hyprland.lua (copy or symlink next to it).
-- Frosted glass for every GLORY layer, and the binds that talk to the shell.

hl.layer_rule({
    name  = "glory-blur",
    match = { namespace = "^glory-(bar|launcher|osd|notif|overview|session|drawer|picker|team)$" },
    ignore_alpha = 0.3,
    blur         = true,
    blur_popups  = true,
})
-- the wallpaper layer must never animate in
hl.layer_rule({
    name  = "glory-viewport-noanim",
    match = { namespace = "^glory-viewport$" },
    no_anim = true,
})

-- Shell binds go through Quickshell's global shortcuts (low latency, no process spawn).
hl.bind("SUPER + CTRL + SPACE", hl.dsp.global("glory:launcher"),  { description = "Glory: launcher" })
hl.bind("SUPER + CTRL + TAB",   hl.dsp.global("glory:overview"),  { description = "Glory: overview" })
hl.bind("SUPER + CTRL + ESCAPE", hl.dsp.global("glory:session"),  { description = "Glory: session menu" })

-- Start the shell with the session (uncomment once Noctalia's bar/wallpaper are off):
-- hl.on("hyprland.start", function() hl.exec_cmd("qs -c glory --daemonize") end)
hl.bind("SUPER + CTRL + W", hl.dsp.global("glory:wallpaper"), { description = "Glory: wallpaper picker" })
hl.bind("SUPER + CTRL + O", hl.dsp.global("glory:team"), { description = "Glory: Pokemon team" })
hl.bind("SUPER + SHIFT + V", hl.dsp.global("glory:clips"), { description = "Glory: clipboard history" })
hl.bind("SUPER + SHIFT + S", hl.dsp.global("glory:shot"), { description = "Glory: region screenshot to the shelf" })
