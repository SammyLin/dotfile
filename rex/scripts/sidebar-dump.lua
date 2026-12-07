-- Print this server's sessions and their tabs in sidebar order, with each tab's blocks.
-- Used by the sidebar_step action in init.lua (run through `rex -S HOST do`).
local out = {}
local list = rex.call("session.list", {})
for _, s in ipairs((list and list.sessions) or {}) do
  rex.session.attach{ session_id = s.session_id }
  local v = rex.session.view{ session_id = s.session_id }
  local wins = {}
  for _, w in ipairs((v and v.windows) or {}) do
    local blocks = {}
    for _, l in ipairs(w.layers or {}) do
      for _, b in ipairs(l.blocks or {}) do blocks[#blocks + 1] = b.block_id end
    end
    wins[#wins + 1] = { window_id = w.window_id, blocks = blocks }
  end
  out[#out + 1] = { session_id = s.session_id, label = s.label, windows = wins }
end
return out
