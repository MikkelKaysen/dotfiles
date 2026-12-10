-- ---------------------------------------------------------------------------
-- Autocmds (ported from LazyVim's config/autocmds.lua).
-- ---------------------------------------------------------------------------

local function augroup(name)
  return vim.api.nvim_create_augroup("rewrite_" .. name, { clear = true })
end

-- Check if we need to reload the file when it changed
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
  group = augroup("checktime"),
  callback = function()
    if vim.o.buftype ~= "nofile" then
      vim.cmd("checktime")
    end
  end,
})

-- Highlight on yank
vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup("highlight_yank"),
  callback = function()
    if vim.fn.has("nvim-0.13") == 1 then
      vim.hl.hl_op()
    else
      (vim.hl or vim.highlight).on_yank()
    end
  end,
})

-- resize splits if window got resized
vim.api.nvim_create_autocmd({ "VimResized" }, {
  group = augroup("resize_splits"),
  callback = function()
    local current_tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. current_tab)
  end,
})

-- go to last loc when opening a buffer
vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup("last_loc"),
  callback = function(event)
    local exclude = { "gitcommit" }
    local buf = event.buf
    if vim.tbl_contains(exclude, vim.bo[buf].filetype) or vim.b[buf].rewrite_last_loc then
      return
    end
    vim.b[buf].rewrite_last_loc = true
    local mark = vim.api.nvim_buf_get_mark(buf, '"')
    local lcount = vim.api.nvim_buf_line_count(buf)
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- close some filetypes with <q>
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = {
    "PlenaryTestPopup",
    "checkhealth",
    "dap-float",
    "dbout",
    "gitsigns-blame",
    "grug-far",
    "help",
    "lspinfo",
    "neotest-output",
    "neotest-output-panel",
    "neotest-summary",
    "notify",
    "qf",
    "spectre_panel",
    "startuptime",
    "tsplayground",
  },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    vim.schedule(function()
      vim.keymap.set("n", "q", function()
        vim.cmd("close")
        pcall(vim.api.nvim_buf_delete, event.buf, { force = true })
      end, {
        buffer = event.buf,
        silent = true,
        desc = "Quit buffer",
      })
    end)
  end,
})

-- make it easier to close man-files when opened inline
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("man_unlisted"),
  pattern = { "man" },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
  end,
})

-- wrap and check for spell in text filetypes
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("wrap_spell"),
  pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.spell = true
  end,
})

-- Fix conceallevel for json files
vim.api.nvim_create_autocmd({ "FileType" }, {
  group = augroup("json_conceal"),
  pattern = { "json", "jsonc", "json5" },
  callback = function()
    vim.opt_local.conceallevel = 0
  end,
})

-- Auto create dir when saving a file, in case some intermediate directory does not exist
vim.api.nvim_create_autocmd({ "BufWritePre" }, {
  group = augroup("auto_create_dir"),
  callback = function(event)
    if event.match:match("^%w%w+:[\\/][\\/]") then
      return
    end
    local file = vim.uv.fs_realpath(event.match) or event.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})

-- Shared notification identity for all vim.pack messages (see util/pack_check.lua).
local PACK_NOTIFY_ID = "rewrite_vim_pack_update"

-- "Updating N plugin(s)" once the user confirms the review (PackChangedPre is bulk,
-- so names are collected and deduplicated, then reported after a short quiet period).
local pack_pending = {}
local pack_pending_order = {}
local pack_pre_timer = vim.uv.new_timer()
vim.api.nvim_create_autocmd("PackChangedPre", {
  group = augroup("pack_changed_pre"),
  callback = function(event)
    local data = event.data or {}
    if data.kind ~= "update" then
      return
    end

    local name = (data.spec and data.spec.name) or data.path or "unknown"
    if not pack_pending[name] then
      pack_pending[name] = true
      pack_pending_order[#pack_pending_order + 1] = name
    end
    pack_pre_timer:stop()
    pack_pre_timer:start(
      200,
      0,
      vim.schedule_wrap(function()
        local names = pack_pending_order
        pack_pending = {}
        pack_pending_order = {}
        if #names == 0 then
          return
        end
        table.sort(names)
        vim.notify(
          ("Updating %d plugin(s): %s…"):format(#names, table.concat(names, ", ")),
          vim.log.levels.INFO,
          { title = "vim.pack", id = PACK_NOTIFY_ID }
        )
      end)
    )
  end,
})

-- one summary notification after a burst of PackChanged(update) events
local pack_updated = {}
local pack_timer = vim.uv.new_timer()
vim.api.nvim_create_autocmd("PackChanged", {
  group = augroup("pack_changed"),
  callback = function(event)
    local data = event.data or {}
    if data.kind ~= "update" then
      return
    end

    pack_updated[#pack_updated + 1] = (data.spec and data.spec.name) or data.path or "unknown"
    pack_timer:stop()
    pack_timer:start(
      500,
      0,
      vim.schedule_wrap(function()
        local names = pack_updated
        pack_updated = {}
        if #names == 0 then
          return
        end
        table.sort(names)
        vim.notify(
          ("Updated %d plugin(s): %s"):format(#names, table.concat(names, ", ")),
          vim.log.levels.INFO,
          { title = "vim.pack", id = PACK_NOTIFY_ID }
        )
      end)
    )
  end,
})