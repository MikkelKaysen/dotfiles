-- ---------------------------------------------------------------------------
-- Plugin update checks for vim.pack.
-- - check(): fetches origin for each default-branch plugin (async, max 8 at a
--   time), then compares the checked-out HEAD with the remote default-branch
--   revision (origin/HEAD, falling back to origin/main, origin/master).
--   Concurrent callers join the in-flight check instead of starting another.
-- - schedule_daily(): silent background check, at most once per 24h.
-- - update(force): check, report progress/results, then run vim.pack.update().
-- All user-facing messages share one notification id so they replace each
-- other instead of stacking.
-- ---------------------------------------------------------------------------

local M = {}

local MAX_CONCURRENCY = 8
local INTERVAL = 24 * 60 * 60
local DAILY_DELAY = 5000
local FETCH_TIMEOUT_MS = 60 * 1000
local NOTIFY_ID = "rewrite_vim_pack_update"
local REMOTE_REFS = {
  "refs/remotes/origin/HEAD^{commit}",
  "refs/remotes/origin/main^{commit}",
  "refs/remotes/origin/master^{commit}",
}

local inflight = nil

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "vim.pack", replace = NOTIFY_ID })
end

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
      }
    end
  end
  return targets
end

-- Runs one git command asynchronously. cb(res) is always called once on the
-- main loop, including when the process cannot be started (res.code = -1).
local function git(target, args, cb)
  local ok, err = pcall(vim.system, args, { cwd = target.path, text = true, timeout = FETCH_TIMEOUT_MS }, function(res)
    vim.schedule(function()
      cb(res)
    end)
  end)
  if not ok then
    vim.schedule(function()
      cb({ code = -1, stderr = "start failed: " .. tostring(err) })
    end)
  end
end

-- Tries the remote default-branch refs in order; cb(rev or nil).
local function resolve_remote(target, idx, cb)
  if idx > #REMOTE_REFS then
    return cb(nil)
  end
  git(target, { "git", "rev-parse", "--verify", REMOTE_REFS[idx] }, function(res)
    local rev = vim.trim(res.stdout or "")
    if res.code == 0 and rev ~= "" then
      return cb(rev)
    end
    resolve_remote(target, idx + 1, cb)
  end)
end

-- Calls settle(target, err, remote_rev) exactly once, on the main loop.
-- remote_rev is set only when it differs from the checked-out HEAD.
local function check_one(target, settle)
  local settled = false
  local function done(err, remote)
    if settled then
      return
    end
    settled = true
    settle(target, err, remote)
  end

  -- Any error inside a callback settles this plugin as failed instead of hanging.
  local function guard(fn)
    return function(...)
      local ok, err = pcall(fn, ...)
      if not ok then
        done("internal error: " .. tostring(err))
      end
    end
  end

  local function on_head(res)
    if res.code ~= 0 then
      return done("rev-parse HEAD failed")
    end
    local head = vim.trim(res.stdout or "")
    if head == "" then
      return done("empty HEAD")
    end
    resolve_remote(target, 1, guard(function(remote)
      if not remote then
        return done("no usable remote default branch ref")
      end
      done(nil, remote ~= head and remote or nil)
    end))
  end

  local function on_fetch(res)
    if res.code == 124 then
      return done("fetch timed out")
    end
    if res.code ~= 0 then
      return done("fetch failed")
    end
    git(target, { "git", "rev-parse", "--verify", "HEAD" }, guard(on_head))
  end

  local ok, err = pcall(vim.system, { "git", "fetch", "--quiet", "origin" }, {
    cwd = target.path,
    text = true,
    timeout = FETCH_TIMEOUT_MS,
  }, function(res)
    vim.schedule(guard(on_fetch(res)))
  end)
  if not ok then
    done("fetch start failed: " .. tostring(err))
  end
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
        settle(target, "check failed: " .. tostring(err))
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
        notify(("pack_check callback failed: %s"):format(cb_err), vim.log.levels.ERROR)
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

local function up_to_date_message(results)
  if results.checkable > 0 then
    return "All plugins are up to date"
  end
  return "No plugins could be checked for updates"
end

local function names_of(results)
  return table.concat(results.updates, ", ")
end

-- Silent when nothing is available; only a warning for failed checks.
function M.schedule_daily()
  vim.defer_fn(function()
    if os.time() - read_last_check() < INTERVAL then
      return
    end

    M.check(function(results)
      if #results.updates > 0 then
        notify(
          ("%d plugin update(s) available: %s. Press <leader>Pu to review."):format(
            #results.updates,
            names_of(results)
          ),
          vim.log.levels.INFO
        )
      end
      if #results.failed > 0 then
        notify(failure_message(results.failed), vim.log.levels.WARN)
      end
    end)
  end, DAILY_DELAY)
end

-- Manual check (<leader>Ps): shows progress, then always reports a result.
function M.report()
  notify("Checking for plugin updates…", vim.log.levels.INFO)
  M.check(function(results)
    if #results.failed > 0 then
      notify(failure_message(results.failed), vim.log.levels.WARN)
    elseif #results.updates > 0 then
      notify(
        ("%d plugin update(s) available: %s. Press <leader>Pu to review."):format(
          #results.updates,
          names_of(results)
        ),
        vim.log.levels.INFO
      )
    else
      notify(up_to_date_message(results), vim.log.levels.INFO)
    end
  end)
end

-- <leader>Pu (force=false) / <leader>PU (force=true).
function M.update(force)
  notify("Checking for plugin updates…", vim.log.levels.INFO)
  M.check(function(results)
    if #results.updates == 0 then
      if #results.failed > 0 then
        notify(failure_message(results.failed), vim.log.levels.WARN)
      else
        notify(up_to_date_message(results), vim.log.levels.INFO)
      end
      return
    end

    if force then
      notify(
        ("Updating %d plugin(s): %s…"):format(#results.updates, names_of(results)),
        vim.log.levels.INFO
      )
    else
      notify(
        ("%d update(s) found — opening review…"):format(#results.updates),
        vim.log.levels.INFO
      )
    end

    -- Canceling the interactive review is not an error and stays silent.
    local ok, err = pcall(vim.pack.update, nil, { force = force })
    if not ok then
      notify(("Failed to update plugins: %s"):format(err), vim.log.levels.ERROR)
    elseif #results.failed > 0 then
      notify(failure_message(results.failed), vim.log.levels.WARN)
    end
  end)
end

M.NOTIFY_ID = NOTIFY_ID

return M
