-- ForeverAurasImport: detection and conversion of imported aura tables.
return function(test)
  local private = test.Loader.LoadAddon(test.tocPath, "WeakAuras", {})
  test.Environment.Advance(1)
  local convert = private.ConvertForeverAurasImport
  assert(convert, "ConvertForeverAurasImport missing")

  local printed = {}
  local realPrint = WeakAuras.prettyPrint
  WeakAuras.prettyPrint = function(message) printed[#printed + 1] = tostring(message) end
  local function Printed(text)
    for _, line in ipairs(printed) do
      if line:find(text, 1, true) then return true end
    end
    return false
  end
  local function Aura(id, trigger, extra)
    local data = { id = id, internalVersion = 91, triggers = { { trigger = trigger, untrigger = {} } } }
    for key, value in pairs(extra or {}) do data[key] = value end
    return data
  end

  -- plain aura: untouched
  local plain = Aura("Plain", { type = "aura2", unit = "player" })
  assert(convert(plain) == false and plain.information == nil and #printed == 0, "plain aura converted")
  assert(convert(nil) == false and convert("text") == false and convert({}) == false, "invalid input")

  -- unsupported event
  local timeline = Aura("Timeline", { type = "event", event = "TimelineParser Timer" })
  assert(convert(timeline) == true, "unsupported event not detected")
  assert(timeline.information.showNilIsFalse == true, "showNilIsFalse not set")
  assert(Printed("TimelineParser Timer trigger has no equivalent"), "no warning for the unsupported event")
  assert(Printed("Converted from ForeverAuras"), "no conversion notice")
  assert(timeline.internalVersion == 91, "internal version of a recent aura: " .. tostring(timeline.internalVersion))
  local old = Aura("Old", { type = "event", event = "TimelineParser Stage" }, { internalVersion = 80 })
  assert(convert(old) and old.internalVersion == 89, "old internal version: " .. tostring(old.internalVersion))

  -- swing timer hand, tracking, role, durability, ammo
  printed = {}
  local swing = Aura("Swing", { type = "event", event = "Swing Timer", swingType = 2 })
  assert(convert(swing) and swing.triggers[1].trigger.hand == "ranged" and swing.triggers[1].trigger.use_hand, "swing hand")
  local tracking = Aura("Tracking", { type = "event", event = "Tracking", trackingType = "2580", trackingShow = "inactive" })
  assert(convert(tracking), "tracking not converted")
  local trigger = tracking.triggers[1].trigger
  assert(trigger.use_trackingSpell and trigger.trackingSpell[1] == 2580 and trigger.use_inverse, "tracking fields")
  local ammo = Aura("Ammo", { type = "event", event = "Ammo", ammoItemIDs = "2512, 2516" })
  assert(convert(ammo) and ammo.triggers[1].trigger.ammoItem[1] == 2512, "ammo item")
  assert(Printed("Ammo item list now filters"), "ammo warning")
  local role = Aura("Role", { type = "event", event = "Role", role = "TANK", swingType = 0 })
  assert(convert(role) and role.triggers[1].trigger.use_role == true, "role")
  local durability = Aura("Durability", { type = "event", event = "Equipment Durability", durabilitySlot = "3", trackingType = "" })
  assert(convert(durability) and durability.triggers[1].trigger.durabilitySlot == 3, "durability slot")

  -- form filter by form ID
  printed = {}
  local form = Aura("Form", { type = "unit", event = "Stance/Form/Aura", use_formID = false,
    formID = { single = 1, multi = { [8] = true, [18] = true, [99] = true } } })
  form.conditions = { { check = { trigger = 1, variable = "formID", op = "==", value = 3 } },
    { check = { checks = { { trigger = 1, variable = "form", value = 2 } } } } }
  assert(convert(form), "form ID not converted")
  trigger = form.triggers[1].trigger
  assert(trigger.use_form == false and trigger.form.single == nil, "form single")
  assert(trigger.form.multi[5487] and trigger.form.multi[71] and trigger.use_formByPosition == false, "form multi")
  assert(trigger.use_formID == nil and trigger.formID == nil, "form ID fields kept")
  assert(Printed("Form ID 99 has no equivalent"), "unknown form ID warning")
  assert(form.conditions[1].check.variable == "form" and form.conditions[1].check.value == 783, "form ID condition")
  assert(Printed("Condition on form by position"), "form position condition warning")
  printed = {}
  local single = Aura("Form single", { type = "unit", event = "Stance/Form/Aura", use_formID = true, formID = { single = 2 },
    use_form = true, form = { single = 1 } })
  assert(convert(single), "single form ID not converted")
  assert(single.triggers[1].trigger.use_form == nil, "unknown single form kept")
  assert(Printed("Form ID 2 has no equivalent") and Printed("Form filter by position replaced"), "single form warnings")

  -- references to the ForeverAuras addon and API
  local references = Aura("References", { type = "custom", custom_type = "stateupdate",
    custom = "function() return ForeverAuras.GetSomething() end" }, {
    actions = { init = { do_custom = true, custom = "local x = ForeverAuras:Get()" } },
    icon = [[Interface\AddOns\ForeverAuras\Media\icon.tga]],
  })
  assert(convert(references), "references not converted")
  assert(references.triggers[1].trigger.custom:find("WeakAuras.GetSomething", 1, true), "custom code reference")
  assert(references.actions.init.custom:find("WeakAuras:Get", 1, true), "init code reference")
  assert(references.icon == [[Interface\AddOns\WeakAuras\Media\icon.tga]], "texture path " .. references.icon)
  local text = Aura("Text", { type = "aura2" }, { displayText = "ForeverAuras.Name" })
  assert(convert(text) == false, "non code text with the API name converted")

  -- anchors and glow frames on another ForeverAuras aura
  local anchored = Aura("Anchored", { type = "aura2" }, {
    anchorFrameType = "SELECTFRAME", anchorFrameFrame = "ForeverAuras:Parent",
    actions = { start = { do_glow = true, glow_frame = "ForeverAuras:Other" } },
  })
  assert(convert(anchored), "frame reference not detected")
  assert(anchored.anchorFrameFrame == "WeakAuras:Parent", "anchor " .. anchored.anchorFrameFrame)
  assert(anchored.actions.start.glow_frame == "WeakAuras:Other", "glow frame " .. anchored.actions.start.glow_frame)
  local named = Aura("Named", { type = "aura2" }, { anchorFrameFrame = "MyForeverAuras:Frame" })
  assert(convert(named) == false and named.anchorFrameFrame == "MyForeverAuras:Frame", "frame name without the prefix converted")

  -- their field names for our features take Musca's names
  local renamed = Aura("Renamed", { type = "aura2", secretSpellList = "Set", secretGained = true,
    secretGainedSeconds = 4, useUnitClass = true, unitClass = { MAGE = true } },
    { load = { use_loadFlag = true, loadFlag = "Switch" }, actions = { stack = { do_sound = true } } })
  assert(convert(renamed) == true, "renamed fields not detected")
  local renamedTrigger = renamed.triggers[1].trigger
  assert(renamedTrigger.secretSpellSet == "Set" and renamedTrigger.secretSpellList == nil, "spell set")
  assert(renamedTrigger.secretNewAura == true and renamedTrigger.secretNewAuraSeconds == 4, "new aura")
  assert(renamedTrigger.useMemberClasses == true and renamedTrigger.memberClasses.MAGE, "member classes")
  assert(renamed.load.use_loadSwitch == true and renamed.load.loadSwitch == "Switch" and renamed.load.loadFlag == nil,
    "load switch")
  assert(renamed.actions.increase.do_sound == true and renamed.actions.stack == nil, "stack increase sound")
  local calls = Aura("Calls", { type = "custom", custom = "function() ForeverAuras.SetLoadFlags({ a = true })"
    .. " ForeverAuras.SetLoadFlag('b', true) ForeverAuras.SetAuraSpellList('c', {}) return ForeverAuras.LoadFlag('a') end" })
  assert(convert(calls) == true, "renamed functions not detected")
  assert(calls.triggers[1].trigger.custom == "function() WeakAuras.SetLoadSwitches({ a = true })"
    .. " WeakAuras.SetLoadSwitch('b', true) WeakAuras.SetAuraSpellSet('c', {}) return WeakAuras.IsLoadSwitchOn('a') end",
    "renamed functions: " .. calls.triggers[1].trigger.custom)
  local otherCalls = Aura("OtherCalls", { type = "custom", custom = "ForeverAuras:SetLoadFlag('a', true)"
    .. " ForeverAuras[\"SetAuraSpellLists\"]({})" })
  assert(convert(otherCalls) == true, "other call forms not detected")
  assert(otherCalls.triggers[1].trigger.custom == "WeakAuras:SetLoadSwitch('a', true) WeakAuras[\"SetAuraSpellSets\"]({})",
    "other call forms: " .. otherCalls.triggers[1].trigger.custom)
  printed = {}
  local both = Aura("Both", { type = "aura2", secretSpellList = "Old", secretSpellSet = "New" })
  assert(convert(both) == true and both.triggers[1].trigger.secretSpellSet == "New", "both names")
  assert(Printed("Both: secretSpellList and secretSpellSet both set"), "both names warning")
  printed = {}
  local overlay = Aura("Overlay", { type = "custom", custom = "function() ForeverAuras.AuraOverlay(UIParent, {}) end" })
  convert(overlay)
  assert(Printed("Overlay: ForeverAuras.AuraOverlay is not converted"), "AuraOverlay warning")

  -- global alias, only when ForeverAuras is not loaded
  assert(ForeverAuras == WeakAuras, "ForeverAuras alias missing")
  local sandboxed = WeakAuras.LoadFunction("return function() return ForeverAuras, WeakAuras end")
  local aliasInCode, fakeInCode = sandboxed()
  assert(aliasInCode == fakeInCode and aliasInCode ~= WeakAuras, "custom code reaches the real WeakAuras table")

  -- group: children converted, warnings carry the child id
  printed = {}
  local group = { id = "Group", internalVersion = 91 }
  local child = Aura("ChildBag", { type = "event", event = "Bag Space", use_totalSlots = true },
    { conditions = { { check = { trigger = 1, variable = "freePercent", op = ">", value = "5" }, changes = {} } } })
  assert(convert(group, { plain, child }) == true, "group not converted")
  assert(Printed("ChildBag: Bag Space total slots"), "bag space warning")
  assert(Printed("ChildBag: Condition on Bag Space freePercent"), "bag space condition warning")
  assert(plain.information == nil, "plain child converted")
  assert(group.information == nil, "plain group converted")

  -- internal version above Musca's: lowered on an export from this client, kept on one from another client
  local newer = 94 -- a ForeverAuras export version, above Musca's
  local foreignGroup = { id = "ForeignGroup", internalVersion = newer, tocversion = 16001 }
  local foreignIcon = { id = "ForeignIcon", internalVersion = newer }
  local ownIcon = { id = "OwnIcon", internalVersion = WeakAuras.InternalVersion(), tocversion = 16001 }
  convert(foreignGroup, { foreignIcon, ownIcon })
  assert(foreignGroup.internalVersion == 91, "foreign group version: " .. tostring(foreignGroup.internalVersion))
  assert(foreignIcon.internalVersion == 91, "foreign child version: " .. tostring(foreignIcon.internalVersion))
  assert(ownIcon.internalVersion == WeakAuras.InternalVersion(), "current version lowered")
  local retailIcon = { id = "RetailIcon", internalVersion = newer, tocversion = 120001 }
  convert(retailIcon)
  assert(retailIcon.internalVersion == newer, "other client version lowered")
  local classicEraIcon = { id = "ClassicEraIcon", internalVersion = newer, tocversion = 11507 }
  convert(classicEraIcon)
  assert(classicEraIcon.internalVersion == newer, "Classic Era export lowered")
  local laterPatchIcon = { id = "LaterPatchIcon", internalVersion = newer, tocversion = 16100 }
  convert(laterPatchIcon)
  assert(laterPatchIcon.internalVersion == 91, "export from another patch of this client not lowered")

  -- Inverse of a Modern icon exported from their version 93 on: turned back, conditions too; kept before 93
  local function ModernIcon(id, version)
    return { id = id, regionType = "icon", internalVersion = version, inverse = false,
      blizzardAuraDisplay = { sharedDisplay = true },
      triggers = { { trigger = { type = "secretAura" }, untrigger = {} } },
      conditions = { { check = {}, changes = { { property = "inverse", value = true } } } } }
  end
  local recentModern, olderModern = ModernIcon("RecentModern", 94), ModernIcon("OlderModern", 91)
  convert(recentModern)
  convert(olderModern)
  assert(recentModern.inverse == true and recentModern.conditions[1].changes[1].value == false,
    "inverse of a version 94 Modern icon not turned back")
  assert(recentModern.internalVersion == 91, "version 94 Modern icon version: " .. tostring(recentModern.internalVersion))
  assert(olderModern.inverse == false and olderModern.conditions[1].changes[1].value == true,
    "inverse of a version 91 Modern icon turned over")
  local manual = ModernIcon("Manual", 94)
  manual.progressSource = { 0, "" }
  local namedOther = ModernIcon("NamedOther", 94)
  namedOther.triggers[2] = { trigger = { type = "aura2" }, untrigger = {} }
  namedOther.triggers.activeTriggerMode = 2
  local namedModern = ModernIcon("NamedModern", 94)
  namedModern.triggers[2] = { trigger = { type = "aura2" }, untrigger = {} }
  namedModern.progressSource = { 1, "" }
  convert(manual)
  convert(namedOther)
  convert(namedModern)
  assert(manual.inverse == false, "inverse of an icon with manual progress turned back")
  assert(namedOther.inverse == false, "inverse of an icon following a non Modern trigger turned back")
  assert(namedModern.inverse == true, "inverse of an icon following its Modern trigger not turned back")

  -- a trigger entry that is not a table: no Lua error
  local broken = ModernIcon("Broken", 94)
  broken.triggers[2] = 1
  assert(pcall(convert, broken), "trigger entry that is not a table")

  -- above the newest internal version known, without ForeverAuras fields: kept, so the import window refuses it
  -- (a newer Musca as well as a newer ForeverAuras)
  printed = {}
  local unknownGroup = { id = "UnknownGroup", internalVersion = 95, tocversion = 16001 }
  convert(unknownGroup)
  assert(unknownGroup.internalVersion == 95, "unknown version lowered")
  assert(not Printed("Converted from ForeverAuras"), "nothing converted but the title printed")
  printed = {}
  -- a Modern icon above 94 (a newer Musca exports these fields too): not converted, version and Inverse kept
  local unknownModern = ModernIcon("UnknownModern", 95)
  convert(unknownModern)
  assert(unknownModern.internalVersion == 95 and unknownModern.inverse == false
    and unknownModern.conditions[1].changes[1].value == true and not Printed("UnknownModern"),
    "Modern icon above the newest known version converted")
  printed = {}
  convert(ModernIcon("KnownModern", 94))
  assert(not Printed("newer version"), "known version warned")


  -- Modern group rules that Musca does not read: reported, defaults left quiet
  local function GroupIcon(id, trigger)
    trigger.type, trigger.unit = "secretAura", trigger.unit or "group"
    return { id = id, regionType = "icon", internalVersion = 94, triggers = { { trigger = trigger, untrigger = {} } } }
  end
  printed = {}
  convert(GroupIcon("ZeroRule", { useGroup_count = true, group_countOperator = "==", group_count = "0" }))
  convert(GroupIcon("PerUnit", { showClones = true, combinePerUnit = true, perUnitMode = "affected" }))
  convert(GroupIcon("MatchCount", { useMatch_count = true, match_countOperator = ">=", match_count = "2" }))
  assert(Printed("ZeroRule: Trigger 1: Unit Count"), "Unit Count rule not reported")
  assert(Printed("PerUnit: Trigger 1: Unit Count"), "one icon per unit not reported")
  assert(Printed("MatchCount: Trigger 1: Unit Count"), "Match Count rule not reported")
  printed = {}
  convert(GroupIcon("DefaultCount", { useGroup_count = true, group_countOperator = ">=", group_count = "1", showClones = false }))
  convert(GroupIcon("MissingCount", { useGroup_count = true, group_countOperator = "==", group_count = "0",
    secretShowOn = "showOnMissing" }))
  convert(GroupIcon("PlayerCount", { unit = "player", useGroup_count = true, group_countOperator = "==", group_count = "0" }))
  convert(GroupIcon("MissingPerUnit", { secretShowOn = "showOnMissing", showClones = true, combinePerUnit = true,
    perUnitMode = "unaffected" }))
  convert(GroupIcon("PerUnitWithoutClones", { showClones = false, combinePerUnit = true }))
  convert(GroupIcon("MatchWithoutCount", { useMatch_count = true }))
  -- New Aura(s) does not read these rules: their name secretGained, renamed before the check, and Musca's name
  convert(GroupIcon("GainedCount", { secretGained = true, useGroup_count = true, group_countOperator = ">=", group_count = "3" }))
  convert(GroupIcon("NewAuraCount", { secretNewAura = true, useGroup_count = true, group_countOperator = ">=", group_count = "3" }))
  local otherTrigger = GroupIcon("OtherTrigger", { unit = "player" })
  otherTrigger.triggers[2] = { trigger = { type = "secretAura", unit = "group", useGroup_count = true,
    group_countOperator = "==", group_count = "0" }, untrigger = {} }
  convert(otherTrigger)
  assert(not Printed("Unit Count"), "default group rule reported")
  printed = {}
  local zeroBar = GroupIcon("ZeroBar", { useGroup_count = true, group_countOperator = "==", group_count = "0" })
  zeroBar.regionType = "aurabar"
  local displayTrigger = GroupIcon("DisplayTrigger", { unit = "player" })
  displayTrigger.triggers[2] = { trigger = { type = "secretAura", unit = "raid", useGroup_count = true,
    group_countOperator = ">=", group_count = "3" }, untrigger = {} }
  displayTrigger.triggers.activeTriggerMode = 2
  convert(zeroBar)
  convert(displayTrigger)
  convert(GroupIcon("ActivePerUnit", { showClones = true, combinePerUnit = true, perUnitMode = "unaffected" }))
  assert(Printed("ActivePerUnit: Trigger 1: Unit Count"), "one icon per unit on Aura(s) Found not reported")
  assert(Printed("ZeroBar: Trigger 1: Unit Count"), "zero rule of a bar not reported")
  assert(Printed("DisplayTrigger: Trigger 2: Unit Count"), "rule of the display trigger not reported")


  -- warnings kept for the import window, by the first aura of the import; none left from a clean import
  local warned = GroupIcon("Warned", { useMatch_count = true, match_countOperator = ">=", match_count = "2" })
  convert(warned)
  local kept = private.ImportWarnings(warned)
  assert(kept and kept[1]:find("Warned: Trigger 1", 1, true), "warnings not kept for the import window")
  warned.triggers[1].trigger.useMatch_count = false
  convert(warned)
  assert(private.ImportWarnings(warned) == nil, "warnings left after a clean conversion of the same aura")
  assert(private.IsThisGameClient(16100) and private.IsThisGameClient(17000) and not private.IsThisGameClient(11507)
    and not private.IsThisGameClient(120001) and not private.IsThisGameClient(nil), "game client check")

  WeakAuras.prettyPrint = realPrint
end
