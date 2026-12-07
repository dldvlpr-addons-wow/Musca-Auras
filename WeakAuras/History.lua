if not WeakAuras.IsLibsOK() then return end
---@type string
local AddonName = ...
---@class Private
local Private = select(2, ...)

---@class WeakAuras
local WeakAuras = WeakAuras

local histRepo, migrationRepo
local function loadHistory()
  if not histRepo then
    histRepo = WeakAuras.LoadFromArchive("Repository", "history")
  end
  return histRepo
end

local function loadMigrations()
  if not migrationRepo then
    migrationRepo = WeakAuras.LoadFromArchive("Repository", "migration")
  end
  return migrationRepo
end

function Private.CleanArchive(historyCutoff, migrationCutoff)
  if type(historyCutoff) == "number" then
    local repo = loadHistory()
    local cutoffTime = time() - (historyCutoff * 86400)
    for uid, subStore in pairs(repo.stores) do
      -- Ideally we would just use Clean and not access the stores list directly,
      -- but that'd mean having Clean take a predicate which seems like overkill for the moment
      if not Private.GetDataByUID(uid) and subStore.timestamp < cutoffTime then
        repo:Drop(uid)
      end
    end
  end

  if type(migrationCutoff) == "number" then
    local repo = loadMigrations()
    repo:Clean(time() - (migrationCutoff * 86400))
  end
end

function Private.SetHistory(uid, data, source)
  if uid and data then
    local repo = loadHistory()
    data.source = source
    local hist = repo:Set(uid, data, true)
    return hist
  end
end

function Private.RemoveHistory(uid)
  return loadHistory():Drop(uid)
end

-- The copy kept by the last import or update of the aura, without decompressing it.
-- nil without a copy, or when the archive addon can't load.
local function importedCopy(uid)
  local ok, repo = pcall(loadHistory)
  return ok and uid and repo.stores[uid] or nil
end

-- Whether the aura, or an aura of the group, has a copy of its last import or update.
function Private.HasImportedVersion(data)
  for child in Private.TraverseAll(data) do
    if importedCopy(child.uid) then
      return true
    end
  end
  return false
end

-- Kept as they are now: the name, the group links, the tags (never exported), and the history's own field.
local keptKeys = { id = true, uid = true, parent = true, controlledChildren = true, tags = true, source = true }
local localKeys = { "skipWagoUpdate", "ignoreWagoUpdate", "preferToUpdate" }

-- Puts the aura, and every aura of a group, back to the copy of their last import or update, in one undo step.
-- Returns the records applied, nil when no aura has a copy, then the ids of the auras left as they are.
function Private.RestoreImportedVersion(data)
  -- Watched first: the adds that follow the step must not be taken for an edit that clears the history.
  Private.TimeMachine:Watch(data)
  local records, skipped = {}, {}
  for child in Private.TraverseAll(data) do
    local copy = importedCopy(child.uid)
    -- A copy that can't be decompressed leaves its aura as it is.
    local ok, imported = false, nil
    if copy then
      ok, imported = pcall(copy.Load, copy)
      if not ok then
        Private.DebugPrint("Imported version of", child.id, "can't be read:", imported)
      end
      -- The open copy would stay in memory for the session.
      pcall(copy.Close, copy)
    end
    if not ok or type(imported) ~= "table" then
      tinsert(skipped, child.id)
    else
      local content = {}
      for key, value in pairs(imported) do
        if not keptKeys[key] then
          content[key] = value
        end
      end
      content.tags = child.tags
      -- Local fields, never exported: the saved custom data and the update choices stay as they are now.
      for _, key in ipairs(localKeys) do
        content[key] = child[key]
      end
      content.information = CopyTable(content.information or {})
      content.information.saved = child.information and child.information.saved
      tinsert(records, { uid = child.uid, actionType = "restore", payload = content })
    end
  end
  if #records == 0 then
    return nil, skipped
  end
  Private.TimeMachine:AppendMany(records)
  return records, skipped
end

function Private.SetMigrationSnapshot(uid, oldData)
  if type(oldData) == "table" then
    local repo = loadMigrations()
    repo:Set(uid, oldData)
  end
end

function Private.GetMigrationSnapshot(uid)
  return loadMigrations():GetData(uid)
end
