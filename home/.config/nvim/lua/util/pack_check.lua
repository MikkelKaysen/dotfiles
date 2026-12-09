-- ---------------------------------------------------------------------------
-- Plugin update checks for vim.pack.
-- - check(): fetches origin for each default-branch plugin (async, max 8 at a
--   time) and compares FETCH_HEAD with the installed revision. Concurrent
--   callers join the in-flight check instead of starting another one.
-- - schedule_daily(): silent background check, at most once per 24h.
-- - update(force): check, report problems, then run vim.pack.update().
-- ---------------------------------------------------------------------------

local M = {}

local MAX_CONCURRENCY = 8
local INTERVAL = 24 * 60 * 60
local DAILY_DELAY = 5000
local FETCH_TIMEOUT_MS = 60 * 1000

local inflight = nil

local function state_file()
  local dir = vim.fn.stdpath("state")
  vim.fn.mkdir(dir, "p")
  return dir .. "/pack_check.json"
end

local function read_last_check()
  local f = io.open(state_file(), "r")
  if not f then
    return 0
  end
  local content = f:read("*a")
  f:close()

  local ok, data = pcall(vim.json.decode, content)
  if ok and type(data) == "table" and type(data.last_check) == "number" then
    return data.last_check
  end
  return 0
end

local function write_last_check(epoch)
  local ok, json = pcall(vim.json.encode, { last_check = epoch })
  if not ok then
    return
  end
  local f = io.open(state_file(), "w")
  if f then
    f:write(json)
    f:close()
  end
end

-- Only plugins tracking the default branch (no pinned version/branch/tag/commit).
local function collect_targets()
  local targets = {}
  for _, plugin in ipairs(vim.pack.get(nil, { info = false }) or {}) do
    local spec = plugin.spec or {}
    if spec.version == nil and plugin.path then
      targets[#targets + 1] = {
        name = spec.name or plugin.path,
        path = plugin.path,
        rev = plugin.rev,
      }
    end
  end
  return targets
end

-- Calls settle(target, err, remote_rev) exactly once, on the main loop.
-- remote_rev is set only when it differs from the installed revision.
local function check_one(target, settle)
  if not target.rev then
    return vim.schedule(function()
      settle(target, "unknown installed revision")
    end)
  end

  local function on_rev_parse(rp)
    if rp.code ~= 0 then
      return settle(target, rp.code == 124 and "rev-parse timed out" or "rev-parse failed")
    end

    local remote = vim.trim(rp.stdout or "")
    if remote == "" then
      return settle(target, "empty FETCH_HEAD")
    end
    settle(target, nil, remote ~= target.rev and remote or nil)
  end

  local function on_fetch(fetch)
    if fetch.code == 124 then
      return settle(target, "fetch timed out")
    end
    if fetch.code ~= 0 then
      return settle(target, "fetch failed")
    end

    -- Starting the second process can throw; settle that as this plugin's failure.
    local ok, err = pcall(
      vim.system,
      { "git", "rev-parse", "--verify", "FETCH_HEAD" },
      { cwd = target.path, text = true },
      function(rp)
        vim.schedule(function()
          on_rev_parse(rp)
        end)
      end
    )
    if not ok then
      settle(target, "rev-parse start failed: " .. tostring(err))
    end
  end

  vim.system(
    { "git", "fetch", "--quiet", "origin" },
    { cwd = target.path, text = true, timeout = FETCH_TIMEOUT_MS },
    function(fetch)
      vim.schedule(function()
        on_fetch(fetch)
      end)
    end
  )
end

-- Runs checks with at most MAX_CONCURRENCY in flight. finish(results) is
-- called once on the main loop.
local function run_checks(targets, finish)
  local results = { updates = {}, failed = {} }
  local pending = #targets
  local active = 0
  local next_idx = 1

  if pending == 0 then
    return vim.schedule(function()
      finish(results)
    end)
  end

  local launch

  local function settle(target, err, remote)
    active = active - 1
    pending = pending - 1
    if err then
      results.failed[#results.failed + 1] = { name = target.name, reason = err }
    elseif remote then
      results.updates[#results.updates + 1] = target.name
    end

    if pending == 0 then
      vim.schedule(function()
        finish(results)
      end)
    else
      launch()
    end
  end

  launch = function()
    while active < MAX_CONCURRENCY and next_idx <= #targets do
      local target = targets[next_idx]
      next_idx = next_idx + 1
      active = active + 1

      local ok, err = pcall(check_one, target, settle)
      if not ok then
        settle(target, tostring(err))
      end
    end
  end

  launch()
end

-- Runs (or joins) the check. callback(results) receives:
--   updates   = sorted plugin names with newer remote revisions
--   failed    = { { name, reason }, ... }
--   checkable = number of plugins that were checked
function M.check(callback)
  if inflight then
    table.insert(inflight.callbacks, callback)
    return
  end

  local job = { callbacks = { callback } }
  inflight = job

  local ok, targets = pcall(collect_targets)
  local collect_err = nil
  if not ok then
    collect_err = targets
    targets = {}
  end

  run_checks(targets, function(results)
    if collect_err then
      results.failed[#results.failed + 1] = { name = "vim.pack", reason = tostring(collect_err) }
    end
    table.sort(results.updates)
    table.sort(results.failed, function(a, b)
      return a.name < b.name
    end)
    results.checkable = #targets

    write_last_check(os.time())
    inflight = nil

    for _, cb in ipairs(job.callbacks) do
      local cb_ok, cb_err = pcall(cb, results)
      if not cb_ok then
        vim.notify(("pack_check callback failed: %s"):format(cb_err), vim.log.levels.ERROR)
      end
    end
  end)
end

local function failure_message(failed)
  local parts = {}
  for _, f in ipairs(failed) do
    parts[#parts + 1] = ("%s (%s)"):format(f.name, f.reason)
  end
  return ("Failed to check %d plugin(s): %s"):format(#failed, table.concat(parts, ", "))
end

local function notify_failures(results)
  if #results.failed > 0 then
    vim.notify(failure_message(results.failed), vim.log.levels.WARN)
  end
end

-- Silent when nothing is available; only a warning for failed checks.
function M.schedule_daily()
  vim.defer_fn(function()
    if os.time() - read_last_check() < INTERVAL then
      return
    end

    M.check(function(results)
      if #results.updates > 0 then
        vim.notify(
          ("%d plugin update(s) available: %s. Press <leader>Pu to review."):format(
            #results.updates,
            table.concat(results.updates, ", ")
          ),
          vim.log.levels.INFO
        )
      end
      notify_failures(results)
    end)
  end, DAILY_DELAY)
end

-- Manual check (<leader>Ps): always reports something.
function M.report()
  M.check(function(results)
    if #results.updates > 0 then
      vim.notify(
        ("%d plugin update(s) available: %s. Press <leader>Pu to review."):format(
          #results.updates,
          table.concat(results.updates, ", ")
        ),
        vim.log.levels.INFO
      )
    end

    if #results.failed > 0 then
      notify_failures(results)
    end

    if #results.updates == 0 and #results.failed == 0 then
      if results.checkable > 0 then
        vim.notify("All plugins are up to date", vim.log.levels.INFO)
      else
        vim.notify("No plugins could be checked for updates", vim.log.levels.INFO)
      end
    end
  end)
end

-- <leader>Pu (force=false) / <leader>PU (force=true).
function M.update(force)
  M.check(function(results)
    notify_failures(results)

    if #results.updates == 0 then
      if #results.failed == 0 then
        if results.checkable > 0 then
          vim.notify("All plugins are up to date", vim.log.levels.INFO)
        else
          vim.notify("No plugins could be checked for updates", vim.log.levels.INFO)
        end
      end
      return
    end

    -- Canceling the interactive review is not an error and stays silent.
    local ok, err = pcall(vim.pack.update, nil, { force = force })
    if not ok then
      vim.notify(("Failed to update plugins: %s"):format(err), vim.log.levels.ERROR)
    end
  end)
end

return M
