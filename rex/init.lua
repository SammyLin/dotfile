-- Migrated from tmux, Herdr, Ghostty and iTerm2.

-- tmux (~/.tmux.conf), prefix ctrl+a
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
rex.bind("ctrl+a>r", "client.config.reload")
rex.bind("ctrl+a>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+a>-", "pane.split", { direction = "down" })
rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+a>shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("ctrl+a>shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("ctrl+a>shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("ctrl+a>shift+l", "pane.resize", { amount = 5, direction = "right" })
rex.bind("ctrl+a>n", "client.tab.next")
rex.bind("ctrl+a>p", "client.tab.previous")

-- tmux bind -r: repeat mode (ctrl+a ctrl+r enters; enter or escape leaves)
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("repeat/shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("repeat/shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("repeat/shift+l", "pane.resize", { amount = 5, direction = "right" })
rex.bind("repeat/n", "client.tab.next")
rex.bind("repeat/p", "client.tab.previous")

-- Herdr (~/.config/herdr/config.toml), prefix ctrl+b
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })
rex.bind("ctrl+b>up", "session.previous")
rex.bind("ctrl+b>down", "session.next")

-- Ghostty
rex.bind("shift+cmd+r", "client.config.reload")
rex.bind("ctrl+cmd+t", "client.tab.new")
rex.bind("ctrl+cmd+w", "pane.close")
rex.bind("ctrl+cmd+d", "pane.split", { direction = "right" })

-- iTerm2 GlobalKeyMap
rex.bind("ctrl+alt+cmd+right", "pane.focus_next")
rex.bind("ctrl+alt+cmd+left", "pane.focus_previous")
rex.bind("shift+enter", "pane.send_key", { key = "ctrl+j" })

-- alt+cmd arrows: left/right switch tab, up/down switch session (built-in, instant)
rex.bind("alt+cmd+left", "client.tab.previous")
rex.bind("alt+cmd+right", "client.tab.next")
rex.bind("alt+cmd+up", "session.previous")
rex.bind("alt+cmd+down", "session.next")
-- up/down walk the sidebar row by row (every tab of every session, This Mac
-- first, then otto), wrapping at the ends. Rex's own session.next jumps whole
-- sessions in its own order. Rows come from a cache that scripts/sidebar-refresh.lua
-- rewrites in the background after each step, so a press never waits on otto.
-- ponytail: a tab opened since the last press is reached one press late.
local HOME = os.getenv("HOME")
local REX = HOME .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
local SIDEBAR_CACHE = HOME .. "/.cache/rex-sidebar.json"
local SIDEBAR_REFRESH = HOME .. "/.config/rex/scripts/sidebar-refresh.lua"
-- The label of the app that pressed the key: a remote host knows the app by it.
local function client_label(client_id)
  local r = rex.call("client.list", {})
  for _, c in ipairs((r and r.clients) or {}) do
    if c.client_id == client_id and c.info and c.info.label then return c.info.label end
  end
end

local function sidebar_rows()
  local f = io.open(SIDEBAR_CACHE, "r")
  if not f then
    rex.exec({ REX, "do", SIDEBAR_REFRESH }, { timeout = 8 })
    f = io.open(SIDEBAR_CACHE, "r")
    if not f then return {} end
  end
  local text = f:read("*a")
  f:close()
  return rex.json.decode(text) or {}
end

rex.action{
  name = "sidebar_step", title = "Sidebar: Next/Previous Row",
  args = { direction = "string" },
  run = function(ctx, args)
    local rows = sidebar_rows()
    if #rows == 0 then return end
    local here
    for i, row in ipairs(rows) do
      if row.session_id == ctx.session_id then
        here = here or i
        for _, b in ipairs(row.blocks or {}) do
          if b == ctx.block_id then here = i end
        end
      end
    end
    local step = args.direction == "up" and -1 or 1
    local i = here and ((here - 1 + step) % #rows) + 1 or 1
    local row = rows[i]
    if row.host then
      -- The app finds a remote session only when asked through that host's server.
      rex.exec.start({ REX, "-S", row.host, "-C", client_label(ctx.client_id) or "", "do", "session.select",
        "session_id=" .. row.session_id, "window_id=" .. row.window_id },
        { detach = true, stdout = false, stderr = false })
    else
      rex.client.queue("session.select", { session_id = row.session_id, window_id = row.window_id })
    end
    -- Refresh the cache at most every 5s: each refresh asks otto over the network,
    -- and held-down arrows would otherwise pile those up.
    local stamp = SIDEBAR_CACHE .. ".refreshed"
    local f = io.open(stamp, "r")
    local last = f and tonumber(f:read("*a")) or 0
    if f then f:close() end
    if os.time() - last >= 5 then
      f = io.open(stamp, "w")
      if f then f:write(tostring(os.time())) f:close() end
      rex.exec.start({ REX, "do", SIDEBAR_REFRESH }, { detach = true, stdout = false, stderr = false })
    end
  end,
}

-- Unbound while tabs sit above; with a sidebar layout, bind it to step its rows:
-- rex.bind("alt+cmd+up", "sidebar_step", { direction = "up" })
-- rex.bind("alt+cmd+down", "sidebar_step", { direction = "down" })

-- Ask before closing, so a slip on cmd+w / alt+cmd+w doesn't lose a pane or tab.
-- Closes through the server (undoable, so shift+cmd+t still brings it back):
-- an action queued to the client after the palette closes found no focused pane.
local function confirmed(what)
  return rex.ui.pick{
    title = "Close " .. what .. "?",
    items = {
      { id = "close", title = "Close " .. what, icon = "terminal" },
      { id = "cancel", title = "Cancel" },
    },
    timeout = 30,
  } == "close"
end

rex.action{
  name = "confirm_close_pane", title = "Close Pane (Confirm)",
  run = function(ctx)
    if not confirmed("pane") then return end
    local _, err = rex.call("block.close", { session_id = ctx.session_id, block_id = ctx.block_id, undoable = true })
    if err then rex.log("warn", "confirm_close_pane: " .. tostring(err)) end
  end,
}

rex.action{
  name = "confirm_close_tab", title = "Close Tab (Confirm)",
  run = function(ctx)
    if not confirmed("tab") then return end
    local info = rex.session.describe_block{ block_id = ctx.block_id }
    local _, err = rex.session.close_window{ window_id = info and info.block and info.block.window_id, undoable = true }
    if err then rex.log("warn", "confirm_close_tab: " .. tostring(err)) end
  end,
}

rex.bind("cmd+w", "confirm_close_pane")
rex.bind("alt+cmd+w", "confirm_close_tab")

-- rex-github: the PR and issue panel (https://github.com/luongnv89/rex-extensions/tree/main/github)
dofile(os.getenv("HOME") .. "/.config/rex/rex-extensions/github/rex-github.lua")
rex.bind("ctrl+cmd+g", "github_panel")

-- rex-sshtab: new tabs open on the machine the current tab is ssh'd into (https://github.com/luongnv89/rex-extensions/tree/main/sshtab)
dofile(os.getenv("HOME") .. "/.config/rex/rex-extensions/sshtab/rex-sshtab.lua")
rex.bind("ctrl+alt+t", "same_host_tabs")

-- ===== Migration 2026-12-07: tmux (~/.tmux.conf) =====
-- Every tmux binding is already bound above with the same action (lines 4-30, incl. repeat mode);
-- conflicting keys kept init.lua's lines by decision. Nothing new to add.

-- ===== Migration 2026-12-07: Herdr (~/.config/herdr/config.toml) =====
-- ctrl+b>up / ctrl+b>down already bound above (lines 34-35); init.lua kept by decision.

-- ===== Migration 2026-12-07: Ghostty (~/.config/ghostty/config, ~/.dotfiles/ghostty-herdr.conf) =====
-- shift+cmd+r, ctrl+cmd+t, ctrl+cmd+w, ctrl+cmd+d already bound above (lines 38-41); init.lua kept by decision.

-- ===== Migration 2026-12-07: iTerm2 (com.googlecode.iterm2.plist) =====
-- ctrl+alt+cmd+right/left and shift+enter already bound above (lines 44-46); init.lua kept by decision.
-- Profile "Default" ctrl+i (sends "clear\n") has no counterpart and is not migrated.
