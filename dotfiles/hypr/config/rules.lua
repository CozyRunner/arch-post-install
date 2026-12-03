-- ##############################
-- ### WINDOWS AND WORKSPACES ###
-- ##############################

-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- See https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

-- Suppress maximize events
hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

-- Fix XWayland drag issues
hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

-- Hyprland-run placement
hl.window_rule({
	name = "move-hyprland-run",
	match = { class = "hyprland-run" },
	move = "20 monitor_h-120",
	float = true,
})

-- Floating rules for common utilities
hl.window_rule({
	name = "floating-utilities",
	match = { class = "^(pavucontrol|blueman-manager|nm-connection-editor|nm-applet|nwg-look|Rofi|rofi)$" },
	float = true,
})

-- Explicit rule for Rofi (fallback floating and center if launched as normal client)
hl.window_rule({
	name = "rofi-rules",
	match = { class = "^(Rofi|rofi)$" },
	float = true,
	center = true,
})

-- Explicit size for GTK Settings (nwg-look)
hl.window_rule({
	name = "nwg-look-rules",
	match = { class = "^(nwg-look)$" },
	float = true,
	size = { 850, 600 },
	center = true,
})

-- Display layout GUI (nwg-displays)
hl.window_rule({
	name = "nwg-displays-rules",
	match = { class = "^(nwg-displays)$" },
	float = true,
	size = { 900, 620 },
	center = true,
})

-- WonderWall 4K wallpaper browser & downloader
hl.window_rule({
	name = "wonderwall-rules",
	match = { class = "^(wonderwall|WonderWall|com\\.ktechpit\\.wonderwall)$" },
	float = true,
	size = { 1150, 720 },
	center = true,
})


-- Floating media
hl.window_rule({
	name = "floating-media",
	match = { class = "^(imv|mpv|feh)$" },
	float = true,
})

-- Explicit rules for feh
hl.window_rule({
	name = "feh-rules",
	match = { class = "^(feh)$" },
	float = true,
	size = { 1000, 600 },
	center = true,
})

-- File managers
hl.window_rule({
	name = "floating-file-managers",
	match = { class = "^(nautilus|thunar)$" },
	float = true,
	size = { 1000, 600 },
})

-- File dialogs
hl.window_rule({
	name = "floating-file-dialogs",
	match = { title = "^(Open File|Save File|File Picker|Select a File|Choose Download Folder)$" },
	float = true,
	size = { 800, 500 },
})

-- Floating terminal (Quick Settings sub-panels)
hl.window_rule({
	name = "floating-term",
	match = { class = "^(floating-term)$" },
	float = true,
	size = { 650, 450 },
	center = true,
})

-- Clipse clipboard manager
hl.window_rule({
	name = "clipse-floating",
	match = { class = "^(clipse)$" },
	float = true,
	size = { 650, 650 },
	center = true,
})

-- Floating terminal (About PC)
hl.window_rule({
	name = "medium-floating-term",
	match = { class = "^(medium-floating-term)" },
	float = true,
	size = { 850, 650 },
	center = true,
})

-- Large floating terminal (Config editing)
hl.window_rule({
	name = "large-floating-term",
	match = { class = "^(large-floating-term)$" },
	float = true,
	size = { 1000, 750 },
	center = true,
})

-- Center all floating windows
hl.window_rule({
	name = "center-floating",
	match = { float = true },
	center = true,
})

-- Persistent Workspaces
for i = 1, 1 do
	hl.workspace_rule({
		workspace = i,
		persistent = true,
	})
end

-- Layer Rules for Notification Center
hl.layer_rule({ match = { namespace = "swaync-control-center" }, blur = true })
hl.layer_rule({ match = { namespace = "swaync-notification-window" }, blur = true })
