local function Icon(id, parent)
  return {
    id = id, uid = id, parent = parent, regionType = "icon", internalVersion = 91,
    triggers = { { trigger = { type = "aura2", unit = "player", debuffType = "HELPFUL",
      useExactSpellId = true, auraspellids = { "6673" }, matchesShowOn = "showOnActive" }, untrigger = {} },
      activeTriggerMode = -10 },
    load = {}, information = {}, conditions = {}, actions = { start = {}, finish = {}, init = {} },
    animation = { start = { type = "none" }, main = { type = "none" }, finish = { type = "none" } },
    subRegions = {}, width = 64, height = 64, anchorPoint = "CENTER", selfPoint = "CENTER", anchorFrameType = "SCREEN",
  }
end

local function Group(id, children)
  return {
    id = id, uid = id, regionType = "group", internalVersion = 91, controlledChildren = children,
    load = {}, triggers = {}, conditions = {}, actions = { start = {}, finish = {}, init = {} }, subRegions = {},
    anchorPoint = "CENTER", selfPoint = "CENTER", anchorFrameType = "SCREEN", xOffset = 0, yOffset = 0,
  }
end

-- "Revert to imported version": a group and its children go back to the copy of their last import in one undo
-- step, keeping their name, group and tags; an aura without a copy has nothing to revert. Also the combat guard
-- of the daily copy restore.
return function(test)
  local saved = {
    displays = {
      Pack = Group("Pack", { "Shout", "Shield" }),
      Shout = Icon("Shout", "Pack"),
      Shield = Icon("Shield", "Pack"),
      Alone = Icon("Alone"),
    },
  }
  local private = test.Loader.LoadAddon(test.tocPath, "WeakAuras", saved)
  local TimeMachine = private.TimeMachine
  test.Environment.Advance(2)

  local pack, shout, shield = WeakAuras.GetData("Pack"), WeakAuras.GetData("Shout"), WeakAuras.GetData("Shield")
  local alone = WeakAuras.GetData("Alone")
  assert(not private.HasImportedVersion(pack), "no copy before any import")
  assert(private.RestoreImportedVersion(alone) == nil, "nothing to revert without a copy")

  -- The import writes a copy of each aura of the group, as Update.lua does.
  for _, data in ipairs({ pack, shout, shield }) do
    private.SetHistory(data.uid, CopyTable(data), "import")
  end
  assert(private.HasImportedVersion(pack) and private.HasImportedVersion(shout), "copy not found")
  assert(not private.HasImportedVersion(alone), "an aura out of the import has no copy")

  -- The player edits two auras, renames one and tags it.
  TimeMachine:Watch(pack)
  shout.width = 40
  shout.triggers[1].trigger.auraspellids[1] = "2048"
  WeakAuras.Add(shout)
  shield.height = 20
  WeakAuras.Add(shield)
  test.Environment.Advance(2)
  shout.tags = { "raid" }
  local before = TimeMachine.index

  local records = private.RestoreImportedVersion(pack)
  assert(records and #records == 3, "one record per aura of the group")
  assert(TimeMachine.index == before + 1, "the revert is one undo step")
  shout, shield = WeakAuras.GetData("Shout"), WeakAuras.GetData("Shield")
  assert(shout.width == 64 and shout.triggers[1].trigger.auraspellids[1] == "6673", "edit kept after the revert")
  assert(shield.height == 64, "child not reverted")
  assert(shout.id == "Shout" and shout.parent == "Pack", "name or group lost")
  assert(shout.tags and shout.tags[1] == "raid", "tags lost")
  assert(shout.source == nil, "history field copied into the aura")

  TimeMachine:StepBackward()
  shout, shield = WeakAuras.GetData("Shout"), WeakAuras.GetData("Shield")
  assert(shout.width == 40 and shield.height == 20, "undo of the revert")
  assert(shout.parent == "Pack", "undo lost the group")

  -- An aura of the group without a copy is left as it is, and named.
  private.RemoveHistory("Shield")
  test.Environment.Advance(2)
  local skipped
  records, skipped = private.RestoreImportedVersion(pack)
  assert(records and #records == 2, "the auras with a copy are reverted")
  assert(#skipped == 1 and skipped[1] == "Shield", "aura without a copy not named")
  assert(WeakAuras.GetData("Shield").height == 20, "aura without a copy changed")

  -- An aura not picked in the options: the revert watches it, so its undo step stays.
  private.SetHistory("Alone", CopyTable(alone), "import")
  TimeMachine:ForgetWatched()
  test.Environment.Advance(2)
  alone.width = 10
  alone.information = { saved = "encoded data" }
  alone.ignoreWagoUpdate = true
  before = TimeMachine.index
  records = private.RestoreImportedVersion(alone)
  assert(records, "unwatched aura not reverted")
  assert(TimeMachine.index == before + 1 and WeakAuras.GetData("Alone").width == 64, "revert of an unwatched aura")
  -- The add then saves the custom data from the aura environment, as any add does.
  local payload = records[1].payload
  assert(payload.information.saved == "encoded data", "saved custom data replaced by the import")
  assert(payload.ignoreWagoUpdate == true, "update choice replaced by the import")
  private.AddParents(WeakAuras.GetData("Alone"))
  WeakAuras.Add(WeakAuras.GetData("Alone"))
  assert(TimeMachine.index == before + 1, "the add after the revert cleared its step")
  TimeMachine:StepBackward()
  assert(WeakAuras.GetData("Alone").width == 10, "undo of the unwatched revert")

  -- A record that fails leaves no transaction open, so the next edits still reach the undo history.
  before = TimeMachine.index
  assert(not pcall(TimeMachine.AppendMany, TimeMachine, { { uid = "Alone", actionType = "none of them" } }),
    "a bad record must raise")
  assert(not TimeMachine.transaction and TimeMachine.index == before, "the failed records left a transaction open")

  -- A confirmation left open and accepted in combat restores nothing.
  local restored = false
  local realRestore = private.RestoreBackup
  private.RestoreBackup = function() restored = true return true end
  test.WowApi.inCombat = true
  StaticPopupDialogs["WEAKAURAS_CONFIRM_RESTORE"].OnAccept({ data = "any" })
  test.WowApi.inCombat = false
  private.RestoreBackup = realRestore
  assert(not restored, "copy restored in combat")
end
