-- ---------------------------------------------------------------------------
-- Core keymaps (ported from LazyVim's config/keymaps.lua + the snacks picker
-- keymap set from the `snacks_picker` extra).
-- `Snacks.keymap.set` is used directly as the map function: it defaults to
-- silent and registers the desc for which-key.
-- Dropped: <leader>l (Lazy), <leader>L (LazyVim changelog), <leader>sp
-- (lazy.nvim plugin spec search).
-- ---------------------------------------------------------------------------

local Snacks = require("snacks")
local map = Snacks.keymap.set
local pick = require("util.pick")

-- better up/down
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { desc = "Down", expr = true })
map({ "n", "x" }, "<Down>", "v:count == 0 ? 'gj' : 'j'", { desc = "Down", expr = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { desc = "Up", expr = true })
map({ "n", "x" }, "<Up>", "v:count == 0 ? 'gk' : 'k'", { desc = "Up", expr = true })

-- Move to window using the <ctrl> hjkl keys
map("n", "<C-h>", "<C-w>h", { desc = "Go to Left Window", remap = true })
map("n", "<C-j>", "<C-w>j", { desc = "Go to Lower Window", remap = true })
map("n", "<C-k>", "<C-w>k", { desc = "Go to Upper Window", remap = true })
map("n", "<C-l>", "<C-w>l", { desc = "Go to Right Window", remap = true })

-- Resize window using <ctrl> arrow keys
map("n", "<C-Up>", "<cmd>resize +2<cr>", { desc = "Increase Window Height" })
map("n", "<C-Down>", "<cmd>resize -2<cr>", { desc = "Decrease Window Height" })
map("n", "<C-Left>", "<cmd>vertical resize -2<cr>", { desc = "Decrease Window Width" })
map("n", "<C-Right>", "<cmd>vertical resize +2<cr>", { desc = "Increase Window Width" })

-- Move Lines
map("n", "<A-j>", "<cmd>execute 'move .+' . v:count1<cr>==", { desc = "Move Down" })
map("n", "<A-k>", "<cmd>execute 'move .-' . (v:count1 + 1)<cr>==", { desc = "Move Up" })
map("i", "<A-j>", "<esc><cmd>m .+1<cr>==gi", { desc = "Move Down" })
map("i", "<A-k>", "<esc><cmd>m .-2<cr>==gi", { desc = "Move Up" })
map("v", "<A-j>", ":<C-u>execute \"'<,'>move '>+\" . v:count1<cr>gv=gv", { desc = "Move Down" })
map("v", "<A-k>", ":<C-u>execute \"'<,'>move '<-\" . (v:count1 + 1)<cr>gv=gv", { desc = "Move Up" })

-- buffers
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Prev Buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next Buffer" })
map("n", "[b", "<cmd>bprevious<cr>", { desc = "Prev Buffer" })
map("n", "]b", "<cmd>bnext<cr>", { desc = "Next Buffer" })
map("n", "<leader>bb", "<cmd>e #<cr>", { desc = "Switch to Other Buffer" })
map("n", "<leader>`", "<cmd>e #<cr>", { desc = "Switch to Other Buffer" })
map("n", "<leader>bd", function()
  Snacks.bufdelete()
end, { desc = "Delete Buffer" })
map("n", "<leader>bo", function()
  Snacks.bufdelete.other()
end, { desc = "Delete Other Buffers" })
map("n", "<leader>bi", function()
  Snacks.bufdelete.invisible()
end, { desc = "Delete Invisible Buffers" })
map("n", "<leader>bD", "<cmd>:bd<cr>", { desc = "Delete Buffer and Window" })

-- Clear search and stop snippet on escape
map({ "i", "n", "s" }, "<esc>", function()
  vim.cmd("noh")
  require("util.cmp").snippet_stop()
  return "<esc>"
end, { expr = true, desc = "Escape and Clear hlsearch" })

-- Clear search, diff update and redraw
-- taken from runtime/lua/_editor.lua
map(
  "n",
  "<leader>ur",
  "<Cmd>nohlsearch<Bar>diffupdate<Bar>normal! <C-L><CR>",
  { desc = "Redraw / Clear hlsearch / Diff Update" }
)

-- https://github.com/mhinz/vim-galore#saner-behavior-of-n-and-n
map("n", "n", "'Nn'[v:searchforward].'zv'", { expr = true, desc = "Next Search Result" })
map("x", "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next Search Result" })
map("o", "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next Search Result" })
map("n", "N", "'nN'[v:searchforward].'zv'", { expr = true, desc = "Prev Search Result" })
map("x", "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev Search Result" })
map("o", "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev Search Result" })

-- Add undo break-points
map("i", ",", ",<c-g>u")
map("i", ".", ".<c-g>u")
map("i", ";", ";<c-g>u")

-- save file (insert <C-s> is reserved for native LSP signature help)
map({ "x", "n", "s" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save File" })

--keywordprg
map("n", "<leader>K", "<cmd>norm! K<cr>", { desc = "Keywordprg" })

-- better indenting
map("x", "<", "<gv")
map("x", ">", ">gv")

-- commenting
map("n", "gco", "o<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>", { desc = "Add Comment Below" })
map("n", "gcO", "O<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>", { desc = "Add Comment Above" })

-- packages (replaces <leader>l Lazy)
map("n", "<leader>Pu", function()
  require("util.pack_check").update(false)
end, { desc = "Update Plugins" })
map("n", "<leader>PU", function()
  require("util.pack_check").update(true)
end, { desc = "Update Plugins without review prompt" })
map("n", "<leader>Ps", function()
  require("util.pack_check").report()
end, { desc = "Check Plugin Updates" })
map("n", "<leader>PM", function()
  local ok_registry, registry = pcall(require, "mason-registry")
  if not ok_registry or not registry then
    vim.notify("Mason registry is unavailable; unable to update installed tools.", vim.log.levels.ERROR)
    return
  end

  local ok_refresh = pcall(registry.refresh, function(success)
    if not success then
      vim.notify("Failed to refresh the Mason registry.", vim.log.levels.ERROR)
      return
    end

    local packages = registry.get_installed_packages() or {}
    local updates = {}

    for _, pkg in ipairs(packages) do
      local installed = pkg:get_installed_version()
      local latest = pkg:get_latest_version()
      if installed and latest and installed ~= latest then
        updates[#updates + 1] = {
          pkg = pkg,
          installed = installed,
          latest = latest,
        }
      end
    end

    if #updates == 0 then
      vim.notify("Mason tools are already up to date.", vim.log.levels.INFO)
      return
    end

    vim.notify(("Updating %d Mason tool(s) in the background..."):format(#updates), vim.log.levels.INFO)

    for _, item in ipairs(updates) do
      item.pkg:install({ version = item.latest }, function(success)
        if not success then
          vim.notify(
            ("Failed to update Mason package `%s` from %s to %s."):format(item.pkg.name, item.installed, item.latest),
            vim.log.levels.ERROR
          )
        end
      end)
    end
  end)

  if not ok_refresh then
    vim.notify("Failed to refresh the Mason registry.", vim.log.levels.ERROR)
  end
end, { desc = "Update Mason tools in background" })

local function get_inactive_plugins()
  local plugins = vim.pack.get(nil, { info = false }) or {}
  local names = {}
  for _, plugin in ipairs(plugins) do
    if plugin and plugin.active == false and plugin.spec and plugin.spec.name then
      names[#names + 1] = plugin.spec.name
    end
  end
  table.sort(names)
  return names
end

local function remove_inactive_plugins(names)
  if #names == 0 then
    vim.notify("No inactive plugins to remove.", vim.log.levels.INFO)
    return
  end

  local ok, err = pcall(vim.pack.del, names)
  if not ok then
    vim.notify(("Failed to remove inactive plugins: %s"):format(err), vim.log.levels.ERROR)
    return
  end

  vim.notify(("Removed %d inactive plugin(s): %s"):format(#names, table.concat(names, ", ")), vim.log.levels.INFO)
end

map("n", "<leader>Pc", function()
  local names = get_inactive_plugins()
  if #names == 0 then
    vim.notify("No inactive plugins to remove.", vim.log.levels.INFO)
    return
  end

  vim.ui.select({ "Yes", "No" }, {
    prompt = "Remove inactive plugins?\n" .. table.concat(names, "\n"),
  }, function(choice)
    if choice ~= "Yes" then
      return
    end

    remove_inactive_plugins(names)
  end)
end, { desc = "Clean up inactive plugins" })

map("n", "<leader>PC", function()
  remove_inactive_plugins(get_inactive_plugins())
end, { desc = "Remove inactive plugins" })

-- new file
map("n", "<leader>fn", "<cmd>enew<cr>", { desc = "New File" })

-- location list
map("n", "<leader>xl", function()
  local success, err = pcall(vim.fn.getloclist(0, { winid = 0 }).winid ~= 0 and vim.cmd.lclose or vim.cmd.lopen)
  if not success and err then
    vim.notify(err, vim.log.levels.ERROR)
  end
end, { desc = "Location List" })

-- quickfix list
map("n", "<leader>xq", function()
  local success, err = pcall(vim.fn.getqflist({ winid = 0 }).winid ~= 0 and vim.cmd.cclose or vim.cmd.copen)
  if not success and err then
    vim.notify(err, vim.log.levels.ERROR)
  end
end, { desc = "Quickfix List" })

map("n", "[q", vim.cmd.cprev, { desc = "Previous Quickfix" })
map("n", "]q", vim.cmd.cnext, { desc = "Next Quickfix" })

-- formatting
map({ "n", "x" }, "<leader>cf", function()
  require("util.format")({ force = true })
end, { desc = "Format" })

-- diagnostic
local diagnostic_goto = function(next, severity)
  return function()
    vim.diagnostic.jump({
      count = (next and 1 or -1) * vim.v.count1,
      severity = severity and vim.diagnostic.severity[severity] or nil,
      float = true,
    })
  end
end
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line Diagnostics" })
map("n", "]d", diagnostic_goto(true), { desc = "Next Diagnostic" })
map("n", "[d", diagnostic_goto(false), { desc = "Prev Diagnostic" })
map("n", "]e", diagnostic_goto(true, "ERROR"), { desc = "Next Error" })
map("n", "[e", diagnostic_goto(false, "ERROR"), { desc = "Prev Error" })
map("n", "]w", diagnostic_goto(true, "WARN"), { desc = "Next Warning" })
map("n", "[w", diagnostic_goto(false, "WARN"), { desc = "Prev Warning" })

-- stylua: ignore start

-- toggle options
require("util.format").snacks_toggle():map("<leader>uf")
require("util.format").snacks_toggle(true):map("<leader>uF")
Snacks.toggle.option("spell", { name = "Spelling" }):map("<leader>us")
Snacks.toggle.option("wrap", { name = "Wrap" }):map("<leader>uw")
Snacks.toggle.option("relativenumber", { name = "Relative Number" }):map("<leader>uL")
Snacks.toggle.diagnostics():map("<leader>ud")
Snacks.toggle.line_number():map("<leader>ul")
Snacks.toggle.option("conceallevel", { off = 0, on = vim.o.conceallevel > 0 and vim.o.conceallevel or 2, name = "Conceal Level" }):map("<leader>uc")
Snacks.toggle.option("showtabline", { off = 0, on = vim.o.showtabline > 0 and vim.o.showtabline or 2, name = "Tabline" }):map("<leader>uA")
Snacks.toggle.treesitter():map("<leader>uT")
Snacks.toggle.option("background", { off = "light", on = "dark", name = "Dark Background" }):map("<leader>ub")
Snacks.toggle.dim():map("<leader>uD")
Snacks.toggle.animate():map("<leader>ua")
Snacks.toggle.indent():map("<leader>ug")
Snacks.toggle.scroll():map("<leader>uS")
Snacks.toggle.profiler():map("<leader>dpp")
Snacks.toggle.profiler_highlights():map("<leader>dph")

if vim.lsp.inlay_hint then
  Snacks.toggle.inlay_hints():map("<leader>uh")
end

-- stylua: ignore end

-- lazygit
if vim.fn.executable("lazygit") == 1 then
  map("n", "<leader>gg", function() Snacks.lazygit({ cwd = require("util.root").git() }) end, { desc = "Lazygit (Root Dir)" })
  map("n", "<leader>gG", function() Snacks.lazygit() end, { desc = "Lazygit (cwd)" })
end

map("n", "<leader>gL", function() Snacks.picker.git_log() end, { desc = "Git Log (cwd)" })
map("n", "<leader>gb", function() Snacks.picker.git_log_line() end, { desc = "Git Blame Line" })
map("n", "<leader>gf", function() Snacks.picker.git_log_file() end, { desc = "Git Current File History" })
map("n", "<leader>gl", function() Snacks.picker.git_log({ cwd = require("util.root").git() }) end, { desc = "Git Log" })
map({ "n", "x" }, "<leader>gB", function() Snacks.gitbrowse() end, { desc = "Git Browse (open)" })
map({ "n", "x" }, "<leader>gY", function()
  Snacks.gitbrowse({ open = function(url) vim.fn.setreg("+", url) end, notify = false })
end, { desc = "Git Browse (copy)" })

-- neogit (setup lives in plugins/git.lua)
map("n", "<leader>gg", function()
  require("plugins.git").open_neogit({ cwd = require("util.root")() })
end, { desc = "Neogit (Root Dir)" })
map("n", "<leader>gG", function()
  require("plugins.git").open_neogit()
end, { desc = "Neogit (cwd)" })

-- diffview toggle (open, or close all open views; logic in plugins/git.lua)
map("n", "<leader>gv", function()
  require("plugins.git").toggle_diffview()
end, { desc = "Diffview (toggle)" })

-- git worktree (snacks wrapper in plugins/git.lua)
map("n", "<leader>gw", function()
  require("plugins.git").worktree_select()
end, { desc = "Git Worktree (select)" })
map("n", "<leader>gW", function()
  require("plugins.git").worktree_create()
end, { desc = "Git Worktree (create)" })

-- quit
map("n", "<leader>qq", "<cmd>qa<cr>", { desc = "Quit All" })
map("n", "<leader>qr", function()
  local unsafe = {}

  local org_buffers = require("util.org_buffers")
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) then
      local name = vim.api.nvim_buf_get_name(buf)
      local display = name ~= "" and name or "unnamed"

      -- open org capture / source-edit buffers are refused even when unmodified
      if org_buffers.is_capture(buf) then
        unsafe[#unsafe + 1] = string.format("buf %d (%s): capture", buf, display)
      elseif org_buffers.is_special_edit(buf) then
        unsafe[#unsafe + 1] = string.format("buf %d (%s): source block edit", buf, display)
      elseif vim.api.nvim_buf_get_option(buf, "modified") then
        local buftype = vim.api.nvim_buf_get_option(buf, "buftype")
        -- *Org Note* is only refused when modified (this branch)
        if org_buffers.is_note_ui(buf) then
          unsafe[#unsafe + 1] = string.format("buf %d (%s): org note", buf, display)
        elseif name == "" or buftype ~= "" then
          local reason = name == "" and "unnamed" or ("nonempty buftype: " .. buftype)
          unsafe[#unsafe + 1] = string.format("buf %d (%s): %s", buf, display, reason)
        end
      end
    end
  end

  if #unsafe > 0 then
    vim.notify("Refusing restart: modified temporary/non-regular buffer(s): " .. table.concat(unsafe, "; "), vim.log.levels.WARN)
    return
  end

  local ok, err = pcall(vim.cmd.wall)
  if not ok then
    vim.notify(("Failed to save modified buffers before restart: %s"):format(err or "unknown error"), vim.log.levels.ERROR)
    return
  end

  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_get_option(buf, "modified") then
      local name = vim.api.nvim_buf_get_name(buf)
      vim.notify(
        ("Failed to save modified buffer before restart: %s"):format(name ~= "" and name or ("unnamed buffer " .. buf)),
        vim.log.levels.ERROR
      )
      return
    end
  end

  vim.cmd("restart")
end, { desc = "Save and Restart Neovim" })

-- highlights under cursor
map("n", "<leader>ui", vim.show_pos, { desc = "Inspect Pos" })
map("n", "<leader>uI", function() vim.treesitter.inspect_tree() vim.api.nvim_input("I") end, { desc = "Inspect Tree" })

-- floating terminal
map("n", "<leader>fT", function() Snacks.terminal() end, { desc = "Terminal (cwd)" })
map("n", "<leader>ft", function() Snacks.terminal(nil, { cwd = require("util.root")() }) end, { desc = "Terminal (Root Dir)" })
map({ "n", "t" }, "<c-/>", function() Snacks.terminal.focus(nil, { cwd = require("util.root")() }) end, { desc = "Terminal (Root Dir)" })
map({ "n", "t" }, "<c-_>", function() Snacks.terminal.focus(nil, { cwd = require("util.root")() }) end, { desc = "which_key_ignore" })

-- windows
map("n", "<leader>-", "<C-W>s", { desc = "Split Window Below", remap = true })
map("n", "<leader>|", "<C-W>v", { desc = "Split Window Right", remap = true })
map("n", "<leader>wd", "<C-W>c", { desc = "Delete Window", remap = true })
Snacks.toggle.zoom():map("<leader>wm"):map("<leader>uZ")
Snacks.toggle.zen():map("<leader>uz")

-- tabs
map("n", "<leader><tab>l", "<cmd>tablast<cr>", { desc = "Last Tab" })
map("n", "<leader><tab>o", "<cmd>tabonly<cr>", { desc = "Close Other Tabs" })
map("n", "<leader><tab>f", "<cmd>tabfirst<cr>", { desc = "First Tab" })
map("n", "<leader><tab><tab>", "<cmd>tabnew<cr>", { desc = "New Tab" })
map("n", "<leader><tab>]", "<cmd>tabnext<cr>", { desc = "Next Tab" })
map("n", "<leader><tab>d", "<cmd>tabclose<cr>", { desc = "Close Tab" })
map("n", "<leader><tab>[", "<cmd>tabprevious<cr>", { desc = "Previous Tab" })

-- lua
map({ "n", "x" }, "<localleader>r", function() Snacks.debug.run() end, { desc = "Run Lua", ft = "lua" })

-- ---------------------------------------------------------------------------
-- picker (snacks)
-- ---------------------------------------------------------------------------

map("n", "<leader>,", function() Snacks.picker.buffers() end, { desc = "Buffers" })
map("n", "<leader>/", pick.wrap("grep"), { desc = "Grep (Root Dir)" })
map("n", "<leader>:", function() Snacks.picker.command_history() end, { desc = "Command History" })
map("n", "<leader><space>", pick.wrap("files"), { desc = "Find Files (Root Dir)" })
map("n", "<leader>n", function()
  if Snacks.config.picker and Snacks.config.picker.enabled then
    Snacks.picker.notifications()
  else
    Snacks.notifier.show_history()
  end
end, { desc = "Notification History" })
map("n", "<leader>un", function() Snacks.notifier.hide() end, { desc = "Dismiss All Notifications" })

-- find
map("n", "<leader>fb", function() Snacks.picker.buffers() end, { desc = "Buffers" })
map("n", "<leader>fB", function() Snacks.picker.buffers({ hidden = true, nofile = true }) end, { desc = "Buffers (all)" })
map("n", "<leader>fc", pick.config_files(), { desc = "Find Config File" })
map("n", "<leader>ff", pick.wrap("files"), { desc = "Find Files (Root Dir)" })
map("n", "<leader>fF", pick.wrap("files", { root = false }), { desc = "Find Files (cwd)" })
map("n", "<leader>fg", function() Snacks.picker.git_files() end, { desc = "Find Files (git-files)" })
map("n", "<leader>fr", pick.wrap("oldfiles"), { desc = "Recent" })
map("n", "<leader>fR", function() Snacks.picker.recent({ filter = { cwd = true } }) end, { desc = "Recent (cwd)" })
map("n", "<leader>fp", function() Snacks.picker.projects() end, { desc = "Projects" })

-- git
map("n", "<leader>gd", function() Snacks.picker.git_diff() end, { desc = "Git Diff (hunks)" })
map("n", "<leader>gD", function() Snacks.picker.git_diff({ base = "origin", group = true }) end, { desc = "Git Diff (origin)" })
map("n", "<leader>gs", function() Snacks.picker.git_status() end, { desc = "Git Status" })
map("n", "<leader>gS", function() Snacks.picker.git_stash() end, { desc = "Git Stash" })
map("n", "<leader>gi", function() Snacks.picker.gh_issue() end, { desc = "GitHub Issues (open)" })
map("n", "<leader>gI", function() Snacks.picker.gh_issue({ state = "all" }) end, { desc = "GitHub Issues (all)" })
map("n", "<leader>gp", function() Snacks.picker.gh_pr() end, { desc = "GitHub Pull Requests (open)" })
map("n", "<leader>gP", function() Snacks.picker.gh_pr({ state = "all" }) end, { desc = "GitHub Pull Requests (all)" })

-- grep
map("n", "<leader>sb", function() Snacks.picker.lines() end, { desc = "Buffer Lines" })
map("n", "<leader>sB", function() Snacks.picker.grep_buffers() end, { desc = "Grep Open Buffers" })
map("n", "<leader>sg", pick.wrap("live_grep"), { desc = "Grep (Root Dir)" })
map("n", "<leader>sG", pick.wrap("live_grep", { root = false }), { desc = "Grep (cwd)" })
map({ "n", "x" }, "<leader>sw", pick.wrap("grep_word"), { desc = "Visual selection or word (Root Dir)" })
map({ "n", "x" }, "<leader>sW", pick.wrap("grep_word", { root = false }), { desc = "Visual selection or word (cwd)" })

-- search
map("n", '<leader>s"', function() Snacks.picker.registers() end, { desc = "Registers" })
map("n", "<leader>s/", function() Snacks.picker.search_history() end, { desc = "Search History" })
map("n", "<leader>sa", function() Snacks.picker.autocmds() end, { desc = "Autocmds" })
map("n", "<leader>sc", function() Snacks.picker.command_history() end, { desc = "Command History" })
map("n", "<leader>sC", function() Snacks.picker.commands() end, { desc = "Commands" })
map("n", "<leader>sd", function() Snacks.picker.diagnostics() end, { desc = "Diagnostics" })
map("n", "<leader>sD", function() Snacks.picker.diagnostics_buffer() end, { desc = "Buffer Diagnostics" })
map("n", "<leader>sh", function() Snacks.picker.help() end, { desc = "Help Pages" })
map("n", "<leader>sH", function() Snacks.picker.highlights() end, { desc = "Highlights" })
map("n", "<leader>si", function() Snacks.picker.icons() end, { desc = "Icons" })
map("n", "<leader>sj", function() Snacks.picker.jumps() end, { desc = "Jumps" })
map("n", "<leader>sk", function() Snacks.picker.keymaps() end, { desc = "Keymaps" })
map("n", "<leader>sl", function() Snacks.picker.loclist() end, { desc = "Location List" })
map("n", "<leader>sM", function() Snacks.picker.man() end, { desc = "Man Pages" })
map("n", "<leader>sm", function() Snacks.picker.marks() end, { desc = "Marks" })
map("n", "<leader>sR", function() Snacks.picker.resume() end, { desc = "Resume" })
map("n", "<leader>sq", function() Snacks.picker.qflist() end, { desc = "Quickfix List" })
map("n", "<leader>su", function() Snacks.picker.undo() end, { desc = "Undotree" })

-- todo
map("n", "<leader>st", function() Snacks.picker.todo_comments() end, { desc = "Todo" })
map("n", "<leader>sT", function() Snacks.picker.todo_comments({ keywords = { "TODO", "FIX", "FIXME" } }) end, { desc = "Todo/Fix/Fixme" })

-- ui
map("n", "<leader>uC", function() Snacks.picker.colorschemes() end, { desc = "Colorschemes" })
