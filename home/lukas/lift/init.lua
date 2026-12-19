local wm = require("lift")
local bind, action = wm.bind, wm.action

wm.context("main")
wm.context("music")
wm.config({
    binding_layout = 0,
    inner_gap = 8,
    outer_gap = 8,
    border_width = 2,
    border_active = "#b4befe",
    border_inactive = "#6c7086",
})

wm.spawn_once("exec channel")
wm.spawn_once("exec kanshi")
wm.spawn_once("exec wl-paste --watch clipvault store --ignore-pattern '^<meta http-equiv='")
wm.spawn_once("exec wl-paste --type image --watch clipvault store")

wm.rule({ app_id = "dropdown", floating = true, floating_size = { 0.75, 0.5 } })

bind("Super+A", action.context("main"))
bind("Super+S", action.context("music"))
bind("Super+Tab", action.previous_workspace())
for i = 1, 9 do
    bind("Super+" .. i, action.focus_tile(i))
end
for i = 1, 6 do
    bind("Super+Shift+" .. i, action.toggle_workspace(i))
    bind("Super+Ctrl+" .. i, action.move_to_workspace(i))
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
    for _, alias in ipairs({ key, direction }) do
        bind("Super+" .. alias, action.focus(direction))
        bind("Super+Shift+" .. alias, action.move(direction))
    end
    bind("Super+Ctrl+" .. key, action.resize(direction))
end

bind("Super+Ctrl+Q", action.close())
bind("Super+Shift+E", action.exit_session())
bind("Super+F", action.fullscreen())
bind("Super+Ctrl+F", action.toggle_floating())
bind("Super+MouseLeft", action.drag_move())
bind("Super+MouseRight", action.drag_resize())

local function run(keys, command)
    bind(keys, action.exec(command))
end

run("Super+T", "foot")
run("Super+E", "foot -e yazi")
run("Super+R", "foot --app-id=dropdown")

local toggle = [[pkill -x -s 0 --env "WAYLAND_DISPLAY=$WAYLAND_DISPLAY" fuzzel || ]]
run("Super+D", toggle .. "fuzzel")
run("Super+G", toggle .. "niri-quicksearch")
run("Super+V", toggle .. [[{
    entry=$(clipvault list | fuzzel --dmenu --with-nth 2) || exit 0
    printf '%s\n' "$entry" | clipvault get | wl-copy
}]])

run("Print", "lift-screenshot region")
run("Super+Print", "lift-screenshot window")
run("Super+Shift+Print", "lift-screenshot screen")

run("XF86AudioRaiseVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.02+")
run("XF86AudioLowerVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.02-")
run("XF86AudioMute", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
run("XF86AudioPlay", "playerctl --ignore-player=firefox play-pause")
run("XF86AudioStop", "playerctl --all-players stop")
run("XF86AudioPrev", "playerctl previous")
run("XF86AudioNext", "playerctl next")
run("XF86MonBrightnessUp", "brightnessctl --class=backlight set +10%")
run("XF86MonBrightnessDown", "brightnessctl --class=backlight set 10%-")
