-- Write the sidebar's rows (every tab of every session, This Mac first, then
-- otto) to ~/.cache/rex-sidebar.json, for the sidebar_step action in init.lua.
-- Run with `rex do`; the action starts it in the background after each step.
local HOME = os.getenv("HOME")
local REX = HOME .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
local DUMP = HOME .. "/.config/rex/scripts/sidebar-dump.lua"
local CACHE = HOME .. "/.cache/rex-sidebar.json"
local HOSTS = {
  "unix://" .. HOME:gsub(" ", "%%20") .. "/Library/Application%20Support/rex/server.sock",
  "OttoMacmini",
}

local rows = {}
for i, host in ipairs(HOSTS) do
  local r = rex.exec({ REX, "-S", host, "do", DUMP, "--json" }, { timeout = 3 }) -- otto offline: skip its rows
  local sessions = r and r.ok and rex.json.decode(r.stdout)
  for _, s in ipairs(sessions or {}) do
    for _, w in ipairs(s.windows or {}) do
      rows[#rows + 1] = { host = i > 1 and host or nil, session_id = s.session_id, window_id = w.window_id, blocks = w.blocks }
    end
  end
end

if #rows > 0 then
  local tmp = CACHE .. ".tmp"
  local f = io.open(tmp, "w")
  f:write(rex.json.encode(rows))
  f:close()
  os.rename(tmp, CACHE)
end
return { rows = #rows }
