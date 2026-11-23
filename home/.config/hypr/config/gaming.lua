-- Auto-enable kanata's `gaming` layer while a game is running.
--
-- Detection: see is_game below. The layer is armed by pressing the
-- `gaming-auto` kanata virtual key (defvirtualkeys in
-- ~/.config/kanata/linux.kbd). ScrollLock remains a manual toggle of the
-- same layer.
--
-- Requires kanata's TCP control port (--port 127.0.0.1:7070), enabled in
-- the dev.mise.kanata systemd unit (source: mise config.desktop.toml).

local KANATA = "/usr/bin/kanata"
local PORT   = "7070"
local VKEY   = "gaming-auto"
local RESYNC = 15 -- seconds; resend state periodically so kanata restarts recover

local sent, sent_at = nil, 0

local function has_game_tag(tag)
    if type(tag) == "string" then
        return tag:lower():find("game", 1, true) ~= nil
    elseif type(tag) == "table" then
        for _, t in ipairs(tag) do
            if type(t) == "string" and t:lower():find("game", 1, true) then return true end
        end
    end
    return false
end

local function is_game(w)
    local c = (w.class or ""):lower()
    if c == "gamescope" or c:match("^steam_app") or c == "factorio" then return true end
    if (w.content_type or "") == "game" then return true end
    if has_game_tag(w.xdg_tag) then return true end

    local fs    = (w.fullscreen or 0) >= 2
    local on_ws = w.workspace ~= nil and w.workspace.name == GAMING_WORKSPACE
    if c:match("%.exe$") then return fs or on_ws end -- Proton/Wine: windowed launchers don't count
    return on_ws and fs                              -- unknown: fullscreen on the gaming workspace
end

local function game_present()
    for _, w in ipairs(hl.get_windows() or {}) do
        if w.mapped ~= false and is_game(w) then return true end
    end
    return false
end

local function sync()
    local want = game_present()
    local now = os.time()
    if want == sent and now - sent_at < RESYNC then return end
    local action = want and "press" or "release"
    local wrapper = os.getenv("HOME") .. "/.local/bin/kanata-msg.py"
    hl.exec_cmd(("/usr/bin/timeout 3 " .. wrapper .. " -p " .. PORT
        .. " act-on-fake-key " .. VKEY .. " " .. action .. " >/dev/null 2>&1"))
    if want ~= sent then
        print(("[gaming] %s (game %s)"):format(action, want and "present" or "gone"))
    end
    sent, sent_at = want, now
end

for _, ev in ipairs({
    "hyprland.start", "config.reloaded",
    "window.open", "window.open_early", "window.close", "window.destroy",
    "window.move_to_workspace", "window.update_rules", "window.fullscreen",
}) do
    hl.on(ev, sync)
end
hl.timer(sync, { timeout = 1000, type = "repeat" })
