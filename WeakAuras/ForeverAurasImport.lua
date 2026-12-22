if not WeakAuras.IsLibsOK() then return end
---@type string
local AddonName = ...
---@class Private
local Private = select(2, ...)

local addonsPathPrefix = "[Aa][Dd][Dd][Oo][Nn][Ss][\\/]+"
local apiReferencePattern = "ForeverAuras([%.:%[])"
local frameReferenceKeys = { anchorFrameFrame = true, glow_frame = true }
-- Their custom code functions that Musca has under its own names.
local renamedFunctions = {
  SetLoadFlag = "SetLoadSwitch", SetLoadFlags = "SetLoadSwitches", LoadFlag = "IsLoadSwitchOn",
  SetAuraSpellList = "SetAuraSpellSet", SetAuraSpellLists = "SetAuraSpellSets",
}

if ForeverAuras == nil then
  ForeverAuras = WeakAuras
end

local handBySwingType = { [0] = "main", [1] = "off", [2] = "ranged" }

local formSpellByFormID = {
  [0] = 0, [1] = 768, [3] = 783, [4] = 1066, [5] = 5487, [8] = 5487, [16] = 2645, [17] = 2457, [18] = 71,
  [19] = 2458, [28] = 15473, [30] = 1784, [31] = 24858, [35] = 24858,
}

local unsupportedEvents = {
  ["TimelineParser Timer"] = true,
  ["TimelineParser Stage"] = true,
}

local function IsCodeField(tbl, key)
  return type(key) == "string" and (key:find("custom", 1, true) or (key == "value" and tbl.variable == "customcheck"))
end

local function HasForeverAurasReferences(tbl)
  for key, value in pairs(tbl) do
    if type(value) == "string" then
      if value:find(addonsPathPrefix .. "ForeverAuras") or (IsCodeField(tbl, key) and value:find(apiReferencePattern))
         or (frameReferenceKeys[key] and value:find("^ForeverAuras:")) then
        return true
      end
    elseif type(value) == "table" and HasForeverAurasReferences(value) then
      return true
    end
  end
  return false
end

local function IsForeverAurasDispelSubRegion(subRegion)
  return subRegion.type == "subcdmdispelborder"
    or (subRegion.type == "subcdmdispel" and subRegion.dispelStyle ~= nil and subRegion.dispelStyle ~= "Icon")
end

-- Their field names for features Musca has under its own names.
local renamedTriggerFields = {
  secretSpellList = "secretSpellSet", secretGained = "secretNewAura", secretGainedSeconds = "secretNewAuraSeconds",
  unitClass = "memberClasses", useUnitClass = "useMemberClasses",
}
local renamedLoadFields = { loadFlag = "loadSwitch", use_loadFlag = "use_loadSwitch" }
local renamedActionFields = { stack = "increase" }

local function HasAnyField(tbl, names)
  if type(tbl) ~= "table" then return false end
  for theirs in pairs(names) do
    if tbl[theirs] ~= nil then return true end
  end
  return false
end

local function HasForeverAurasContent(data)
  if data.cdmDispelIndicator or data.blizzardAuraDisplay or HasAnyField(data.load, renamedLoadFields)
     or HasAnyField(data.actions, renamedActionFields) then
    return true
  end
  for _, triggerData in ipairs(type(data.triggers) == "table" and data.triggers or {}) do
    local trigger = type(triggerData) == "table" and triggerData.trigger
    if type(trigger) == "table" and (trigger.type == "cdm" or trigger.type == "secretAura"
       or trigger.swingType ~= nil or trigger.trackingType ~= nil or trigger.trackingShow ~= nil
       or trigger.ammoItemIDs ~= nil or trigger.use_totalSlots ~= nil or trigger.use_freePercent ~= nil
       or trigger.use_formID ~= nil or HasAnyField(trigger, renamedTriggerFields)
       or unsupportedEvents[trigger.event]) then
      return true
    end
  end
  for _, subRegion in ipairs(type(data.subRegions) == "table" and data.subRegions or {}) do
    if type(subRegion) == "table" and IsForeverAurasDispelSubRegion(subRegion) then
      return true
    end
  end
  return HasForeverAurasReferences(data)
end

local function IsForeverAurasData(data)
  return type(data) == "table" and HasForeverAurasContent(data)
end

local function HasAuraOverlayCall(tbl)
  for key, value in pairs(tbl) do
    if type(value) == "string" then
      if IsCodeField(tbl, key) and value:find("ForeverAuras[%.:]AuraOverlay") then return true end
    elseif type(value) == "table" and HasAuraOverlayCall(value) then
      return true
    end
  end
  return false
end

local function RenameReferences(tbl)
  local renamed = false
  for key, value in pairs(tbl) do
    if type(value) == "string" then
      local count, codeCount
      value, count = value:gsub("(" .. addonsPathPrefix .. ")ForeverAuras", "%1WeakAuras")
      if IsCodeField(tbl, key) then
        for theirs, ours in pairs(renamedFunctions) do
          value, codeCount = value:gsub("ForeverAuras([%.:])" .. theirs .. "%f[^%w_]", "WeakAuras%1" .. ours)
          count = count + codeCount
          value, codeCount = value:gsub("ForeverAuras%[([\"'])" .. theirs .. "%1%]", "WeakAuras[%1" .. ours .. "%1]")
          count = count + codeCount
        end
        value, codeCount = value:gsub(apiReferencePattern, "WeakAuras%1")
        count = count + codeCount
      end
      if frameReferenceKeys[key] then
        local frameCount
        value, frameCount = value:gsub("^ForeverAuras:", "WeakAuras:")
        count = count + frameCount
      end
      if count > 0 then
        tbl[key] = value
        renamed = true
      end
    elseif type(value) == "table" then
      renamed = RenameReferences(value) or renamed
    end
  end
  return renamed
end

local function ConvertTrigger(trigger, warn)
  if trigger.event == "Swing Timer" then
    local hand = handBySwingType[tonumber(trigger.swingType)]
    if hand and (trigger.hand ~= hand or not trigger.use_hand) then
      trigger.hand = hand
      trigger.use_hand = true
      return true
    end
  elseif trigger.event == "Ammo" then
    if type(trigger.ammoItemIDs) == "string" and trigger.ammoItemIDs ~= "" then
      local items = {}
      for id in trigger.ammoItemIDs:gmatch("%d+") do
        tinsert(items, tonumber(id))
      end
      trigger.use_ammoItem = items[1] and true or nil
      trigger.ammoItem = items[1] and items or nil
      warn("Ammo item list now filters the equipped ammo, instead of counting these items in the bags")
      return true
    end
  elseif trigger.event == "Role" then
    if trigger.use_role == nil and trigger.role ~= nil then
      trigger.use_role = true
      return true
    end
  elseif trigger.event == "Tracking" and (trigger.trackingType ~= nil or trigger.trackingShow ~= nil) then
    local spellID = tonumber(trigger.trackingType)
    trigger.use_trackingSpell = spellID and true or nil
    trigger.trackingSpell = spellID and { spellID } or nil
    trigger.use_inverse = trigger.trackingShow == "inactive" or nil
    if not spellID and trigger.trackingType and trigger.trackingType ~= "" then
      warn("Tracking without a spell ID, now shows on any active tracking")
    end
    if trigger.trackingShow == "always" then
      warn("Tracking shown always, now shown when active")
    end
    return true
  elseif trigger.event == "Equipment Durability" then
    local slot = tonumber(trigger.durabilitySlot)
    if trigger.use_durabilitySlot == nil and slot and slot > 0 then
      trigger.use_durabilitySlot = true
      trigger.durabilitySlot = slot
      return true
    end
  elseif trigger.event == "Stance/Form/Aura" and trigger.use_formID ~= nil then
    local formID = type(trigger.formID) == "table" and trigger.formID or {}
    local function FormSpell(id)
      local spell = formSpellByFormID[tonumber(id)]
      if not spell then
        warn(("Form ID %s has no equivalent, removed from the form filter"):format(tostring(id)))
      end
      return spell
    end
    if trigger.use_form ~= nil then
      warn("Form filter by position replaced by the form ID filter")
    end
    local form = { multi = {} }
    trigger.use_form = trigger.use_formID
    if trigger.use_formID == true then
      form.single = formID.single ~= nil and FormSpell(formID.single) or nil
      if form.single == nil then trigger.use_form = nil end
    elseif trigger.use_formID == false then
      for id, selected in pairs(type(formID.multi) == "table" and formID.multi or {}) do
        local spell = FormSpell(id)
        if spell then form.multi[spell] = selected end
      end
    end
    trigger.form = form
    trigger.use_formByPosition = false
    trigger.use_formID, trigger.formID = nil, nil
    return true
  elseif trigger.event == "Bag Space" then
    if trigger.use_totalSlots or trigger.use_freePercent then
      warn("Bag Space total slots or free percent filter, removed")
    end
  elseif unsupportedEvents[trigger.event] then
    warn(("%s trigger has no equivalent, the aura will not show"):format(trigger.event))
  end
  return false
end

local function RenameFields(tbl, names, warn)
  local changed = false
  if type(tbl) ~= "table" then return false end
  for theirs, ours in pairs(names) do
    if tbl[theirs] ~= nil then
      if tbl[ours] == nil then
        tbl[ours] = tbl[theirs]
      elseif tbl[ours] ~= tbl[theirs] and not (type(tbl[ours]) == "table" and type(tbl[theirs]) == "table") then
        warn(("%s and %s both set, %s kept"):format(theirs, ours, ours))
      end
      tbl[theirs] = nil
      changed = true
    end
  end
  return changed
end

-- Their internal versions that this conversion knows (93: Modern icon Inverse turned over, 94: Modern group options).
local newestKnownVersion = 94
local groupUnits = {group = true, party = true, raid = true}

-- Their Modern group rules (Unit Count, Match Count, one icon per unit), which Musca's Modern trigger does not read.
-- Only the rules they apply are reported: on the trigger that gives the display (progress source, active trigger
-- setting, else trigger 1), of an icon, or of a bar for the zero rule. Unit Count left at its default (at least 1, or
-- 0 with Show On "Aura(s) Missing", which Musca reads) and one icon per unit for "Aura(s) Missing" in their
-- "unaffected" mode, which Musca draws the same way, are not reported. With "first active", the trigger active in
-- game is not known at import: trigger 1 is checked.
local function HasUnreadGroupRule(data, trigger, index)
  -- Called after RenameFields: their secretGained is already Musca's secretNewAura here.
  if trigger.type ~= "secretAura" or not groupUnits[trigger.unit] or trigger.secretShowOn == "showAlways"
     or trigger.secretNewAura or trigger.secretGained then
    return false
  end
  local source = type(data.progressSource) == "table" and tonumber(data.progressSource[1]) or -1
  if source < 0 then source = tonumber(data.triggers.activeTriggerMode) or -1 end
  if source < 0 then source = 1 end
  if source ~= index then return false end
  local count = tonumber(trigger.group_count)
  local operator = trigger.group_countOperator
  local zeroRule = trigger.useGroup_count == true and operator == "==" and count == 0
    and (trigger.secretShowOn == nil or trigger.secretShowOn == "showOnActive")
  if data.regionType ~= "icon" then
    return data.regionType == "aurabar" and zeroRule
  end
  local defaultUnitCount = (operator == ">=" and count == 1)
    or (operator == "==" and count == 0 and trigger.secretShowOn == "showOnMissing")
  local perUnit = trigger.showClones == true and trigger.combinePerUnit == true
    and not (trigger.perUnitMode == "unaffected" and trigger.secretShowOn == "showOnMissing")
  return (trigger.useGroup_count == true and not defaultUnitCount)
    or (trigger.useMatch_count == true and trigger.match_countOperator ~= nil and tonumber(trigger.match_count) ~= nil)
    or perUnit
end

local function IsSecretAuraEntry(entry)
  return type(entry) == "table" and type(entry.trigger) == "table" and entry.trigger.type == "secretAura"
end

-- An icon set up for the Modern display, whose progress comes from a Modern trigger: the one named by the progress
-- source or the active trigger setting, or any trigger when the icon follows whichever trigger is active.
local function IsModernDisplayIcon(data)
  if data.regionType ~= "icon" or type(data.blizzardAuraDisplay) ~= "table" or not data.blizzardAuraDisplay.sharedDisplay
     or type(data.triggers) ~= "table" then
    return false
  end
  local position = type(data.progressSource) == "table" and tonumber(data.progressSource[1]) or -1
  if position == 0 then return false end
  if position < 0 then position = tonumber(data.triggers.activeTriggerMode) or -1 end
  if position > 0 then return IsSecretAuraEntry(data.triggers[position]) end
  for _, entry in ipairs(data.triggers) do
    if IsSecretAuraEntry(entry) then return true end
  end
  return false
end

local function ConvertAura(data, warnings)
  -- Above the newest version known, Musca Modern auras are detected too (blizzardAuraDisplay, secretAura): nothing
  -- is converted and the version is kept, so the import window refuses the aura.
  if (tonumber(data.internalVersion) or 0) > newestKnownVersion then return false end
  local warningCount = #warnings
  local function warn(message)
    tinsert(warnings, ("%s: %s"):format(data.id or "?", message))
  end

  if HasAuraOverlayCall(data) then
    warn("ForeverAuras.AuraOverlay is not converted, rewrite it with WeakAuras.CreateAuraSlot")
  end
  local changed = RenameReferences(data)
  changed = RenameFields(data.load, renamedLoadFields, warn) or changed
  changed = RenameFields(data.actions, renamedActionFields, warn) or changed
  data.information = data.information or {}
  if data.information.showNilIsFalse ~= true then
    data.information.showNilIsFalse = true
    changed = true
  end

  local formTriggers = {}
  if type(data.triggers) == "table" then
    for index, triggerData in ipairs(data.triggers) do
      if type(triggerData) == "table" and type(triggerData.trigger) == "table" then
        formTriggers[index] = triggerData.trigger.event == "Stance/Form/Aura" and triggerData.trigger.use_formID ~= nil
        changed = RenameFields(triggerData.trigger, renamedTriggerFields, warn) or changed
        changed = ConvertTrigger(triggerData.trigger, warn) or changed
        if HasUnreadGroupRule(data, triggerData.trigger, index) then
          warn(("Trigger %d: Unit Count, Match Count and one icon per unit are not read, check it in game"):format(index))
        end
      end
    end
  end

  local function ConvertFormConditions(check)
    if type(check) ~= "table" then
      return
    end
    if formTriggers[check.trigger] and check.variable == "formID" then
      local spell = formSpellByFormID[tonumber(check.value)]
      if not spell then
        warn(("Condition on form ID %s has no equivalent, it never matches"):format(tostring(check.value)))
      end
      check.variable, check.value = "form", spell
      changed = true
    elseif formTriggers[check.trigger] and check.variable == "form" then
      warn("Condition on form by position, select the form again")
    end
    for _, subCheck in ipairs(type(check.checks) == "table" and check.checks or {}) do
      ConvertFormConditions(subCheck)
    end
  end
  for _, condition in ipairs(type(data.conditions) == "table" and data.conditions or {}) do
    ConvertFormConditions(type(condition) == "table" and condition.check)
  end

  local function WarnConditionVariables(check)
    if type(check) ~= "table" then
      return
    end
    if check.variable == "totalSlots" or check.variable == "freePercent" then
      warn(("Condition on Bag Space %s, it never matches"):format(check.variable))
    end
    for _, subCheck in ipairs(type(check.checks) == "table" and check.checks or {}) do
      WarnConditionVariables(subCheck)
    end
  end
  for _, condition in ipairs(type(data.conditions) == "table" and data.conditions or {}) do
    WarnConditionVariables(type(condition) == "table" and condition.check)
  end

  -- From their internal version 93, Inverse on an icon drawn by the Modern display means the opposite. Musca hands
  -- Inverse straight to the swipe (SecretAuraAppearance.lua), so the setting and its conditions are turned back.
  local version = tonumber(data.internalVersion) or 0
  if version >= 93 and IsModernDisplayIcon(data) then
    data.inverse = data.inverse ~= true
    for _, condition in ipairs(type(data.conditions) == "table" and data.conditions or {}) do
      for _, change in ipairs(type(condition) == "table" and type(condition.changes) == "table" and condition.changes or {}) do
        if type(change) == "table" and change.property == "inverse" and type(change.value) == "boolean" then
          change.value = not change.value
        end
      end
    end
    changed = true
  end

  data.internalVersion = (tonumber(data.internalVersion) or 0) >= 90 and 91 or 89
  return changed or #warnings > warningCount
end

-- Same game client as this one, any patch: 16001, 16100 and 17000 are all WoW Forever, 11507 (Classic Era, below
-- 16000) and 120001 (retail) are not.
function Private.IsThisGameClient(tocVersion)
  tocVersion = tonumber(tocVersion)
  local build = WeakAuras.BuildInfo
  return tocVersion ~= nil and math.floor(tocVersion / 10000) == math.floor(build / 10000)
     and (tocVersion >= 16000) == (build >= 16000)
end

-- Warnings of the last conversion of an import, by its first aura, for the import window (OpenUpdate).
local importWarnings = setmetatable({}, {__mode = "k"})
function Private.ImportWarnings(aura)
  return importWarnings[aura]
end

-- An aura exported on this game client (any patch) by another addon, up to the newest version known, carries that addon's internal version, which can be above
-- Musca's without the aura being newer: without this, an aura with nothing to convert (a group, a plain icon)
-- is refused as "created with a newer version". Exports from another game client keep that check, and so does a
-- version above the newest known one: it can be a newer Musca as well as a newer ForeverAuras.
local function LowerForeignInternalVersion(aura, importTocVersion)
  if type(aura) ~= "table" then return end
  local tocVersion = tonumber(aura.tocversion) or tonumber(importTocVersion)
  local version = tonumber(aura.internalVersion) or 0
  if Private.IsThisGameClient(tocVersion) and version > WeakAuras.InternalVersion() and version <= newestKnownVersion then
    aura.internalVersion = 91
  end
end

function Private.ConvertForeverAurasImport(data, children)
  local converted = false
  local warnings = {}
  if IsForeverAurasData(data) then
    converted = ConvertAura(data, warnings) or converted
  else
    LowerForeignInternalVersion(data)
  end
  if type(children) == "table" then
    for _, child in ipairs(children) do
      if IsForeverAurasData(child) then
        converted = ConvertAura(child, warnings) or converted
      else
        LowerForeignInternalVersion(child, type(data) == "table" and data.tocversion)
      end
    end
  end
  if type(data) == "table" then
    importWarnings[data] = #warnings > 0 and warnings or nil
  end
  if converted or #warnings > 0 then
    if converted then WeakAuras.prettyPrint("Converted from ForeverAuras.") end
    for _, message in ipairs(warnings) do
      WeakAuras.prettyPrint(message)
    end
  end
  return converted
end
