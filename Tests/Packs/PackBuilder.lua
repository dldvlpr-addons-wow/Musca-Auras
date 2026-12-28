local Pack = {}

-- PACK_TARGET=ForeverAuras builds the same pack for the ForeverAuras addon: no native threshold or desaturation on
-- cooldown there, and the swing timer weapon is a number.
local FOREVER_AURAS = os.getenv("PACK_TARGET") == "ForeverAuras"

local RED = {1, 0.3, 0.3, 1}
local BLUE = {0.4, 0.5, 1, 1}
local FULL = {0.7, 0.3, 1, 1}
local POWER_COLORS = {
  [0] = {0, 0.44, 0.87, 1}, [1] = {0.78, 0.25, 0.25, 1}, [2] = {1, 0.5, 0.25, 1},
  [3] = {1, 0.96, 0.41, 1}, [4] = {1, 0.82, 0, 1},
}
local SEGMENT_COLORS = {
  {1, 1, 0.2, 1}, {1, 0.8, 0.1, 1}, {1, 0.6, 0.1, 1}, {1, 0.4, 0.1, 1}, {1, 0.15, 0.1, 1},
}

local BORDER = { type = "subborder", border_visible = true, border_size = 1, border_color = {0, 0, 0, 1},
  border_edge = "Square Full White", border_offset = 0 }
local GLOW = { type = "subglow", glow = true, glowType = "Pixel", useGlowColor = false, glowColor = {1, 1, 1, 1},
  glowLines = 8, glowFrequency = 0.25, glowDuration = 1, glowLength = 10, glowThickness = 1, glowScale = 1,
  glowBorder = false, glowXOffset = 0, glowYOffset = 0 }
-- Red pulse lit by the last seconds of an aura.
local BLINK = { type = "subglow", glow = false, glowType = "Proc", useGlowColor = true, glowColor = {1, 0, 0, 1},
  glowLines = 8, glowFrequency = 0.25, glowDuration = 0.5, glowLength = 10, glowThickness = 1, glowScale = 1,
  glowBorder = false, glowXOffset = 0, glowYOffset = 0 }

-- HUD width: 8 main icons of 40 with 2 px gaps. Bars and resource pips use it too.
local WIDTH = 334
local SIZES = {
  reminder = {34, 28}, proc = {30, 22}, aura = {30, 22}, main = {40, 30}, utility = {34, 26}, totem = {30, 22},
}

-- Played when a proc or a cooldown aura shows.
local READY_SOUND = "Interface\\AddOns\\WeakAuras\\Media\\Sounds\\RobotBlip.ogg"
-- Blessings of Protection, Freedom and Sacrifice, Power Word: Shield ranks, Pain Suppression, then defensive potion
-- buffs, from any caster. A class adds its own shields with spec.defensives.
local DEFENSIVES = { 1022, 5599, 10278, 1044, 6940, 20729,
  17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901, 402004,
  6615, 3169, 2379, 7840, 3680, 11392, 24364, 17540, 24360 }

local TOTEM_ICONS = {
  "Interface\\Icons\\Spell_Fire_SearingTotem", "Interface\\Icons\\Spell_Nature_StoneSkinTotem",
  "Interface\\Icons\\INV_Spear_04", "Interface\\Icons\\Spell_Nature_Windfury",
}

local function Text(text, point, size)
  return {
    type = "subtext", text_text = text, text_color = {1, 1, 1, 1}, text_font = "Friz Quadrata TT",
    text_fontSize = size or 14, text_fontType = "OUTLINE", text_visible = true, text_justify = "CENTER",
    text_selfPoint = "AUTO", anchor_point = point, anchorXOffset = 0, anchorYOffset = 0,
    text_shadowColor = {0, 0, 0, 1}, text_shadowXOffset = 0, text_shadowYOffset = 0, rotateText = "NONE",
    text_automaticWidth = "Auto", text_fixedWidth = 64, text_wordWrap = "WordWrap",
  }
end

local function Animation()
  local step = { duration_type = "seconds", easeStrength = 3, easeType = "none", type = "none" }
  return { start = step, main = step, finish = step }
end

local function Ids(ids)
  local list = {}
  for index, spellId in ipairs(ids) do list[index] = tostring(spellId) end
  return list
end

local function Condition(variable, value, property, change, op)
  return { check = { trigger = 1, variable = variable, value = value, op = op },
    changes = { { property = property, value = change } } }
end

local function Generic(fields)
  fields.names, fields.spellIds, fields.debuffType = {}, {}, "HELPFUL"
  fields.subeventPrefix, fields.subeventSuffix = "SPELL", "_CAST_START"
  fields.unit = fields.unit or "player"
  return fields
end

local function CooldownTrigger(spellId)
  local trigger = Generic({ type = "spell", event = "Cooldown Progress (Spell)", spellName = spellId,
    use_exact_spellName = false, genericShowOn = "showAlways", use_genericShowOn = true,
    use_showgcd = true, use_hidegcdtext = true,
    use_desaturateOnCooldown = true, desaturateOnCooldown = true })
  if FOREVER_AURAS then trigger.use_desaturateOnCooldown, trigger.desaturateOnCooldown = nil, nil end
  return trigger
end

local function AuraTrigger(ids, showOn, unit, kind)
  return { type = "secretAura", unit = unit or "player", debuffType = kind or "HELPFUL",
    useExactSpellId = true, auraspellids = Ids(ids), secretUseSpellIDs = true,
    nativeFilters = { PLAYER = true }, secretShowOn = showOn }
end

local function IdSet(ids)
  local keys = {}
  for index, spellId in ipairs(ids) do keys[index] = "[" .. spellId .. "] = true" end
  return "{ " .. table.concat(keys, ", ") .. " }"
end

-- Stacks counted from the player's casts, for a stacking debuff on the player that spell ID filters miss in combat:
-- each cast of add adds one stack up to max, the duration runs from the first cast and is not
-- restarted by the next ones, a cast of reset (optional) drops them.
local function CastCountTrigger(casts, max, threshold)
  local code = [[function(allstates, event, unit, castGUID, spellID)
  if event ~= "UNIT_SPELLCAST_SUCCEEDED" or not spellID or issecretvalue and issecretvalue(spellID) then
    return false
  end
  local env, now = aura_env, GetTime()
  env.add, env.reset = env.add or %s, env.reset or %s
  if env.add[spellID] then
    if (env.expires or 0) > now then
      env.stacks = math.min((env.stacks or 0) + 1, %d)
    else
      env.stacks, env.expires = 1, now + %d
    end
  elseif env.reset[spellID] then
    env.stacks, env.expires = 0, now
  else
    return false
  end
  allstates[""] = { show = env.stacks >= %d, changed = true, progressType = "timed", duration = %d,
    expirationTime = env.expires, autoHide = true, stacks = env.stacks, icon = C_Spell.GetSpellTexture(spellID) }
  return true
end]]
  return { type = "custom", custom_type = "stateupdate", check = "event", events = "UNIT_SPELLCAST_SUCCEEDED:player",
    custom = code:format(IdSet(casts.add), IdSet(casts.reset or {}), max, casts.duration, threshold, casts.duration) }
end

-- Five seconds from every cast of the player that costs mana, read from the current cost of the spell.
-- A buff that makes a spell free can come or go before the spell succeeds: the cost is noted when the cast is sent,
-- then again when its cast time starts, since a queued cast is sent before the previous one uses up the buff.
-- shortcut: an instant queued behind a free cast has no start event and counts as free, until the game tells the paid cost.
local function FiveSecondRuleTrigger()
  local code = [[function(allstates, event, unit, ...)
  local env = aura_env
  env.costsMana = env.costsMana or {}
  local castGUID, spellID = select(event == "UNIT_SPELLCAST_SENT" and 2 or 1, ...)
  if not castGUID or not spellID or issecretvalue and (issecretvalue(castGUID) or issecretvalue(spellID)) then
    return false
  end
  local noted = env.costsMana[castGUID]
  env.costsMana[castGUID] = nil
  local succeeded = event == "UNIT_SPELLCAST_SUCCEEDED"
  if not succeeded and event ~= "UNIT_SPELLCAST_SENT" and event ~= "UNIT_SPELLCAST_START" then return false end
  local costsMana = false
  for _, info in ipairs(C_Spell.GetSpellPowerCost(spellID) or {}) do
    if info.type == 0 and (info.requiredAuraID == 0 or info.hasRequiredAura)
      and not (issecretvalue and issecretvalue(info.cost)) and info.cost > 0 then
      costsMana = true
    end
  end
  if not succeeded then
    env.costsMana[castGUID] = costsMana
    return false
  end
  if noted ~= nil then costsMana = noted end
  if not costsMana then return false end
  allstates[""] = { show = true, changed = true, progressType = "timed", duration = 5,
    expirationTime = GetTime() + 5, autoHide = true, spellId = spellID }
  return true
end]]
  return { type = "custom", custom_type = "stateupdate", check = "event",
    events = "UNIT_SPELLCAST_SENT:player, UNIT_SPELLCAST_START:player, UNIT_SPELLCAST_SUCCEEDED:player, "
      .. "UNIT_SPELLCAST_FAILED:player, UNIT_SPELLCAST_FAILED_QUIET:player, UNIT_SPELLCAST_INTERRUPTED:player",
    custom = code, customVariables = "{ expirationTime = true, duration = true }" }
end

local function PowerTrigger(powerType, threshold, above, unit)
  local trigger = Generic({ type = "unit", event = "Power", unit = unit or "player", use_unit = true,
    use_powertype = true, powertype = powerType })
  if threshold then
    trigger.use_nativeThreshold, trigger.nativeThreshold = true, tostring(threshold)
    if above then trigger.use_nativeThresholdAbove = true end
  end
  return trigger
end

local function GateTrigger(powerType)
  local trigger = PowerTrigger(powerType)
  trigger.use_requirePowerType = true
  return trigger
end

-- A number is one form; a list of form indexes loads in any of them.
local function FormTrigger(form)
  if type(form) == "table" then
    local multi = {}
    for _, index in ipairs(form) do multi[index] = true end
    return Generic({ type = "unit", event = "Stance/Form/Aura", use_form = false, form = { multi = multi } })
  end
  return Generic({ type = "unit", event = "Stance/Form/Aura", use_form = true, form = { single = form, multi = {} } })
end

local function OffhandTrigger()
  local weapons = {}
  for subclass = 0, 20 do
    if not ({ [9] = 1, [11] = 1, [12] = 1, [14] = 1, [17] = 1 })[subclass] then weapons[2 * 256 + subclass] = true end
  end
  return Generic({ type = "item", event = "Item Type Equipped", use_itemSlot = true, itemSlot = 17,
    use_itemTypeName = false, itemTypeName = { multi = weapons } })
end

local function TotemTrigger(fields)
  fields.type, fields.event = "spell", "Totem"
  return Generic(fields)
end

function Pack.Build(spec)
  local name, prefix = spec.name, spec.prefix
  local root = name .. (FOREVER_AURAS and " HUD" or " (Musca)")
  local children, groups, uids = {}, {}, {}

  -- Derived from the aura id, not from the creation order: a reimport matches the auras already installed
  -- and updates them in place, even after rows are added or reordered.
  local function Uid(id)
    local hash = 5381
    for index = 1, #id do hash = (hash * 33 + id:byte(index)) % 2147483647 end
    local uid = string.format("%s%08x", prefix, hash)
    assert(not uids[uid], id .. ": uid collides with " .. tostring(uids[uid]))
    uids[uid] = id
    return uid
  end

  local function Load(options)
    local load = { use_class = true, class = { single = spec.class, multi = {} },
      size = { multi = {} }, spec = { multi = {} }, talent = { multi = {} } }
    if options.outOfCombat then load.use_combat = false end
    if options.inCombat then load.use_combat = true end
    if options.known then load.use_spellknown = true load.spellknown = options.known end
    if options.unknown then load.use_not_spellknown = true load.not_spellknown = options.unknown end
    if options.level then load.use_level, load.level, load.level_operator = true, { tostring(options.level) }, { ">=" } end
    -- The ForeverAuras format of the specialization option is not verified: it loads in every specialization.
    if options.spec and not FOREVER_AURAS then load.use_forever_spec, load.forever_spec = true, { single = options.spec } end
    return load
  end

  local function Base(id, parent, regionType, trigger, options)
    local triggers = { { trigger = trigger, untrigger = {} }, activeTriggerMode = -10 }
    local required = {}
    if options.gate then required[#required + 1] = GateTrigger(options.gate) end
    if options.form then required[#required + 1] = FormTrigger(options.form) end
    if options.needsPet then required[#required + 1] = Generic({ type = "unit", event = "Conditions", use_HasPet = true }) end
    if options.notResting then required[#required + 1] = Generic({ type = "unit", event = "Conditions", use_resting = false }) end
    if options.offhand then required[#required + 1] = OffhandTrigger() end
    assert(not (FOREVER_AURAS and #required > 0 and options.fallback),
      id .. ": gate, form, pet, rest or offhand and fallback cannot be combined")
    if options.fallback and #required > 0 then
      -- The aura or its cooldown, but only under the requirements; the secret aura falls back on the cooldown only.
      triggers[2] = { trigger = options.fallback, untrigger = {} }
      local terms = {}
      for index, extra in ipairs(required) do
        triggers[index + 2] = { trigger = extra, untrigger = {} }
        terms[index] = tostring(index + 2)
      end
      triggers.disjunctive, triggers.activeTriggerMode = "expression", 1
      triggers.triggerExpression = "(1 or 2) and " .. table.concat(terms, " and ")
      triggers.secretFallback = 2
      required = {}
    elseif options.fallback then
      triggers[2] = { trigger = options.fallback, untrigger = {} }
      triggers.disjunctive, triggers.activeTriggerMode = "any", 1
    end
    for index, extra in ipairs(required) do triggers[index + 1] = { trigger = extra, untrigger = {} } end
    if #required > 0 then triggers.disjunctive, triggers.activeTriggerMode = "all", 1 end
    if trigger.type == "secretAura" and #required > 0 then triggers.secretFallback = "none" end
    local conditions = options.conditions or {}
    if FOREVER_AURAS and trigger.use_nativeThreshold then
      -- ForeverAuras reads an alpha condition on the power percent in combat through a curve.
      local copy = {}
      for index, condition in ipairs(conditions) do copy[index] = condition end
      conditions = copy
      conditions[#conditions + 1] = Condition("percentpower", trigger.nativeThreshold, "alpha", 0,
        trigger.use_nativeThresholdAbove and "<" or ">=")
      trigger.use_nativeThreshold, trigger.nativeThreshold, trigger.use_nativeThresholdAbove = nil, nil, nil
    end
    return {
      id = id, uid = Uid(id), parent = parent, regionType = regionType, internalVersion = 91, tocversion = 16001,
      triggers = triggers, load = Load(options), conditions = conditions, config = {},
      authorOptions = {}, actions = { start = {}, finish = {}, init = {} }, animation = Animation(),
      subRegions = options.subRegions or {},
      information = { forceEvents = true, ignoreOptionsEventErrors = true, showNilIsFalse = true },
    }
  end

  local function Group(label, regionType, yOffset, grow, columns)
    local group = Base(name .. " - " .. label, root, regionType,
      { type = "aura2", unit = "player", debuffType = "HELPFUL", names = {} }, {})
    group.controlledChildren, group.anchorPoint, group.selfPoint = {}, "CENTER", "CENTER"
    group.xOffset, group.yOffset = 0, yOffset
    if grow == "GRID" then
      group.grow, group.gridType, group.gridWidth, group.rowSpace, group.columnSpace = "GRID", "HD", columns, 2, 2
      group.selfPoint, group.sort, group.useLimit = "TOP", "none", false
    elseif regionType == "dynamicgroup" then
      group.grow, group.align, group.space, group.stagger, group.sort = grow or "HORIZONTAL", "CENTER", 3, 0, "none"
    elseif grow ~= "FIXED" then
      group.blizzardFlow, group.blizzardFlowGrowth, group.blizzardFlowSpacing = true, grow or "CENTER_HORIZONTAL", 3
    end
    groups[#groups + 1] = { group = group, members = {} }
    return groups[#groups]
  end

  -- Hangs a row under another one: the row follows when the target grows a second line.
  -- A target without members is not exported, so the row keeps its fixed place.
  local function Below(holder, target, yOffset)
    if #target.members == 0 then return end
    local group = holder.group
    group.anchorFrameType, group.anchorFrameFrame = "SELECTFRAME", "WeakAuras:" .. target.group.id
    group.anchorFrameParent, group.anchorPoint, group.selfPoint, group.yOffset = false, "BOTTOM", "TOP", yOffset
  end

  local function Add(holder, data)
    data.parent = holder.group.id
    holder.group.controlledChildren[#holder.group.controlledChildren + 1] = data.id
    holder.members[#holder.members + 1] = data
    return data
  end

  local outOfRange = Condition("spellInRange", 0, "color", RED)
  local noMana = Condition("insufficientResources", 1, "color", BLUE)
  local idle = { check = { trigger = -2, variable = "AND", checks = {
      { trigger = -1, variable = "incombat", value = 0 }, { trigger = -1, variable = "hastarget", value = 0 } } },
    changes = { { property = "alpha", value = 0.4 } } }

  local function Requirements(entry, options)
    options.known = options.known or entry.known or entry.spell
    options.unknown, options.form, options.level, options.warn = entry.unknown, entry.form, entry.level, entry.warn
    options.gate, options.offhand, options.flash = options.gate or entry.gate, entry.offhand, entry.flash
    options.needsPet, options.sound = entry.needsPet, entry.sound
    options.texture, options.spec = entry.texture, entry.spec
    return options
  end

  local function Icon(holder, label, trigger, options)
    local subRegions, conditions = {}, {}
    for index, subRegion in ipairs(options.subRegions or {}) do subRegions[index] = subRegion end
    for index, condition in ipairs(options.conditions or {}) do conditions[index] = condition end
    subRegions[#subRegions + 1] = BORDER
    if options.missing then
      local missing = Condition("faAuraMissing", nil, "desaturate", true)
      missing.changes[2] = { property = "color", value = {1, 1, 1, 0.5} }
      conditions[#conditions + 1] = missing
    end
    if trigger.type == "secretAura" and trigger.secretShowOn ~= "showOnMissing" then
      -- Flash and blink both glow on a time window, and an aura holds only one such glow: the blink wins.
      local flash = not options.warn and options.flash
      if options.pandemic then
        -- Off by default: lit by the refresh window, and by a missing DoT when the icon allows it.
        local glow = {}
        for key, value in pairs(GLOW) do glow[key] = value end
        glow.glow = false
        subRegions[#subRegions + 1] = glow
        conditions[#conditions + 1] = Condition("faAuraPandemic", nil, "sub." .. #subRegions .. ".glow", true)
        if options.missing then
          conditions[#conditions + 1] = Condition("faAuraMissing", nil, "sub." .. #subRegions .. ".glow", true)
        end
      elseif flash or (options.glow ~= false and not options.flash) then
        subRegions[#subRegions + 1] = GLOW
        -- ForeverAuras rejects an Elapsed Time condition on a glow: the glow stays on while the aura is up.
        if flash and not FOREVER_AURAS then
          conditions[#conditions + 1] = Condition("faAuraElapsed", flash, "sub." .. #subRegions .. ".glow", true, "<")
        end
        if options.fallback or options.missing then
          conditions[#conditions + 1] = Condition("faAuraMissing", nil, "sub." .. #subRegions .. ".glow", false)
        end
      end
      if options.warn then
        subRegions[#subRegions + 1] = BLINK
        conditions[#conditions + 1] = Condition("faAuraRemaining", options.warn, "sub." .. #subRegions .. ".glow", true, "<")
      end
    end
    if options.idle then conditions[#conditions + 1] = idle end
    if FOREVER_AURAS and trigger.event == "Cooldown Progress (Spell)" then
      conditions[#conditions + 1] = Condition("onCooldown", 1, "desaturate", true)
    end
    options.subRegions, options.conditions = subRegions, conditions
    local data = Base(name .. " - " .. label, nil, "icon", trigger, options)
    data.width, data.height, data.keepAspectRatio = options.size[1], options.size[2], true
    data.iconSource, data.displayIcon = -1, options.texture
    data.cooldown, data.cooldownTextDisabled = true, true
    data.desaturate, data.color, data.zoom = false, {1, 1, 1, 1}, 0.3
    -- A sound on a ForeverAuras secret aura is not verified.
    if options.sound and not (FOREVER_AURAS and trigger.type == "secretAura") then data.actions.start = { do_sound = true, sound = READY_SOUND, sound_channel = "Master" } end
    return Add(holder, data)
  end

  local function SpellIcon(holder, entry, size)
    -- ForeverAuras cannot combine a requirement with the fallback: its buff stays a separate icon (foreverAurasOnly).
    local required = entry.gate or entry.form or entry.needsPet or entry.offhand
    if entry.aura and not (FOREVER_AURAS and required) then
      local unit = entry.unit or "player"
      assert(({ player = 1, target = 1, focus = 1, pet = 1, targettarget = 1, focustarget = 1 })[unit],
        entry.name .. ": unit without fallback")
      assert(not (entry.kind == "HARMFUL" and (unit == "player" or unit == "pet")), entry.name .. ": debuff on self")
      return Icon(holder, entry.name, AuraTrigger(entry.aura, "showAlways", entry.unit, entry.kind),
        Requirements(entry, { size = size, fallback = CooldownTrigger(entry.spell),
        idle = true }))
    end
    local trigger = CooldownTrigger(entry.spell)
    local data = Icon(holder, entry.name, trigger,
      Requirements(entry, { size = size, conditions = { noMana, outOfRange }, idle = true }))
    if entry.highlightReady and not FOREVER_AURAS then
      -- Only the spell's own cooldown should interrupt the ready glow.
      trigger.use_showgcd, trigger.use_hidegcdtext = false, nil
      data.cooldownSwipe, data.cooldownTextDisabled = true, false
      local glow = {}
      for key, value in pairs(GLOW) do glow[key] = value end
      glow.glow, glow.glowLength = false, 8
      glow.useGlowColor, glow.glowColor = true, {1, 0.82, 0.12, 1}
      data.subRegions[#data.subRegions + 1] = glow
      data.conditions[#data.conditions + 1] = { check = { trigger = -2, variable = "AND", checks = {
          { trigger = -1, variable = "incombat", value = 1 }, { trigger = 1, variable = "onCooldown", value = 0 } } },
        changes = { { property = "sub." .. #data.subRegions .. ".glow", value = true } } }
    end
    return data
  end

  local function AuraIcon(holder, label, entry, unit, kind, noGlow)
    local subRegions = {}
    if entry.stacks then subRegions[1] = Text("%s", "INNER_BOTTOMRIGHT", 12) end
    local options = Requirements(entry, { size = SIZES.aura, subRegions = subRegions, missing = entry.missing,
      glow = not noGlow and entry.glow })
    -- A flash aura (a proc) blinks only when asked: it is spent before it expires.
    options.warn = options.warn or not options.flash and 3 or nil
    -- A DoT glows when it can be refreshed. A tracked missing DoT loads in combat only:
    -- native aura conditions cannot be combined with the combat state.
    options.pandemic = kind == "HARMFUL" and not noGlow and entry.dot
    assert(not entry.missing or options.pandemic, label .. ": a tracked missing debuff must be a DoT")
    assert(not entry.missing or options.known ~= nil or options.level, label .. ": a tracked missing DoT needs known or level")
    -- Other debuffs (Sunder Armor, Judgements, curses) do not glow.
    if kind == "HARMFUL" and not options.pandemic and entry.glow == nil then options.glow = false end
    options.inCombat = options.pandemic and entry.missing
    if entry.totem then
      local data = Icon(holder, label, TotemTrigger({ use_totemType = true, totemType = entry.slot,
        use_totemName = true, totemName = tostring(entry.totem) }), options)
      data.xOffset = -(SIZES.totem[1] + 2)
      return data
    end
    local trigger = AuraTrigger(entry.aura, entry.missing and "showAlways" or "showOnActive", unit, kind)
    -- A buff from another player counts on the player too; a debuff on the target from anyone with anyCaster.
    if entry.anyCaster or (unit or "player") == "player" then trigger.nativeFilters = nil end
    -- In combat Blizzard keeps debuffs on the player out of spell ID filters: match by learned duration instead.
    if kind == "HARMFUL" and (unit or "player") == "player" then trigger.secretApproximate = true end
    return Icon(holder, label, trigger, options)
  end

  local function TotemIcon(holder, slot)
    local data = Icon(holder, "Totem " .. slot, TotemTrigger({ use_totemType = true, totemType = slot }),
      { size = SIZES.totem })
    data.triggers[2] = { trigger = TotemTrigger({ use_totemType = true, totemType = slot, use_inverse = true }),
      untrigger = {} }
    data.triggers.disjunctive, data.triggers.activeTriggerMode = "any", 1
    data.displayIcon = TOTEM_ICONS[slot]
    data.conditions[#data.conditions + 1] = { check = { trigger = 2, variable = "show", value = 1 },
      changes = { { property = "desaturate", value = true }, { property = "alpha", value = 0.5 } } }
    return data
  end

  local function Bar(holder, label, trigger, options, color, text, height)
    local data = Base(name .. " - " .. label, nil, "aurabar", trigger, {
      gate = options.gate, known = options.known, offhand = options.offhand, conditions = options.conditions,
      subRegions = { { type = "subbackground" }, { type = "subforeground" },
        Text(text or "%p", "INNER_RIGHT", 11), Text(options.title or label, "INNER_LEFT", 11) },
    })
    data.width, data.height = WIDTH, height
    data.barColor, data.backgroundColor = color, {0, 0, 0, 0.5}
    data.texture, data.orientation, data.icon = "Blizzard", "HORIZONTAL", false
    return Add(holder, data)
  end

  local function Label(holder, label, trigger, text, color, options)
    local data = Base(name .. " - " .. label, nil, "text", trigger, options)
    data.displayText, data.font, data.fontSize, data.outline = text, "Friz Quadrata TT", 30, "OUTLINE"
    data.color, data.justify = color or {1, 0.82, 0, 1}, "CENTER"
    return Add(holder, data)
  end

  local reminders = Group("Reminders", "dynamicgroup", 120, "UP")
  local reminderEntries = {}
  for _, entry in ipairs(spec.reminders or {}) do
    -- The ForeverAuras ammo trigger reads other fields: no ammo reminder in that variant.
    if not (FOREVER_AURAS and entry.ammo) then reminderEntries[#reminderEntries + 1] = entry end
  end
  for _, entry in ipairs(reminderEntries) do
    -- combat = "in" loads a reminder in combat only, "always" in and out of combat.
    local options = Requirements(entry, { size = SIZES.reminder,
      outOfCombat = not entry.lowPower and not entry.pet and not entry.combat, notResting = not entry.lowPower })
    options.inCombat = entry.combat == "in"
    assert(entry.lowPower or options.known ~= nil or options.level, entry.name .. ": a reminder needs known or level")
    local label, trigger, text, color = "Missing " .. entry.name, nil, "Missing: " .. entry.name, nil
    if entry.aura then
      trigger = AuraTrigger(entry.aura, "showOnMissing")
      trigger.nativeFilters = nil
    elseif entry.enchant then
      trigger = Generic({ type = "item", event = "Weapon Enchant", weapon = entry.enchant, use_weapon = true,
        showOn = "showOnMissing", use_showOn = true })
    elseif entry.item then
      label, text = "Low " .. entry.name, entry.name .. ": %s"
      trigger = Generic({ type = "item", event = "Item Count", itemName = entry.item, use_itemName = true,
        use_count = true, count = tostring(entry.below), count_operator = "<" })
      if entry.icon then options.subRegions = { Text("%s", "INNER_BOTTOMRIGHT", 12) } end
    elseif entry.ammo then
      -- Count of the equipped ammo, whatever its rank.
      label, text = "Low " .. entry.name, entry.name .. ": %s"
      trigger = Generic({ type = "item", event = "Ammo", use_count = true, count = tostring(entry.below),
        count_operator = "<" })
    elseif entry.pet then
      trigger = Generic({ type = "unit", event = "Conditions", use_HasPet = false, use_vehicle = false })
    elseif entry.lowPower then
      label, text, color = entry.name, entry.name, BLUE
      trigger = PowerTrigger(entry.lowPower, entry.below)
    end
    local data = entry.icon and Icon(reminders, label, trigger, options) or Label(reminders, label, trigger, text, color, options)
    -- Display.Validate rejects any animation on a secretAura, and a pulse on the alpha would override the native
    -- threshold of a low power reminder: only the other reminders pulse. A text has no scale, it flashes.
    if not entry.aura and not entry.lowPower then
      data.animation.main = { type = "preset", preset = entry.icon and "pulse" or "alphaPulse", duration_type = "seconds" }
    end
    -- fading = seconds: the buff is up but runs out before the pull. The native remaining time filter needs a
    -- single icon on an active aura; ForeverAuras support is not verified.
    if entry.aura and entry.fading and not FOREVER_AURAS then
      local fading = AuraTrigger(entry.aura, "showOnActive")
      fading.nativeFilters = nil
      fading.secretUseRem, fading.secretRemOperator, fading.secretRem = true, "<", entry.fading
      local fadingOptions = Requirements(entry, { size = SIZES.reminder, outOfCombat = true, notResting = true,
        glow = false, subRegions = { Text("Fading", "BOTTOM", 10) } })
      fadingOptions.warn = nil
      Icon(reminders, "Fading " .. entry.name, fading, fadingOptions)
    end
  end

  -- In range reads secret in combat: the text starts at alpha 0, and the range condition sets alpha 1.
  -- ForeverAuras has no secret range test, its condition never fires: no range text for it.
  local range = Group("Range", "group", 160, "FIXED")
  for _, entry in ipairs(not FOREVER_AURAS and spec.meleeRange or {}) do
    local trigger = Generic({ type = "spell", event = "Cooldown Progress (Spell)", spellName = entry.spell,
      use_exact_spellName = false, genericShowOn = "showAlways", use_genericShowOn = true })
    -- inside = true lights the text in melee range instead, for a ranged class.
    local text = entry.inside and "In melee range" or "Not in melee range"
    local data = Label(range, text .. " (" .. entry.name .. ")", trigger, text, RED, Requirements(entry,
      { inCombat = true, conditions = { Condition("spellInRange", entry.inside and 1 or 0, "alpha", 1) } }))
    data.alpha, data.fontSize = 0, 20
  end

  local procs = Group("Procs", "dynamicgroup", 92)
  for _, entry in ipairs(spec.procs or {}) do
    if entry.usable then
      Icon(procs, entry.name, Generic({ type = "spell", event = "Action Usable", spellName = entry.usable,
        use_exact_spellName = false }), Requirements(entry, { size = SIZES.proc, known = entry.usable, subRegions = { GLOW } }))
    elseif entry.queued then
      Icon(procs, entry.name, Generic({ type = "spell", event = "Queued Action", spellName = entry.queued,
        use_exact_spellName = false }), Requirements(entry, { size = SIZES.proc, known = entry.queued }))
    end
  end

  local effects = Group("Effects", "group", 66)
  for _, entry in ipairs(spec.debuffs or {}) do
    AuraIcon(effects, entry.name .. " (target)", entry, "target", "HARMFUL")
  end
  for _, entry in ipairs(spec.buffs or {}) do
    if FOREVER_AURAS or not entry.foreverAurasOnly then AuraIcon(effects, entry.name, entry, entry.unit, entry.kind) end
  end
  -- Protections any class can receive or drink, plus the class shields: one icon on the player.
  local defensives = { unpack(DEFENSIVES) }
  for _, id in ipairs(spec.defensives or {}) do defensives[#defensives + 1] = id end
  AuraIcon(effects, "Defensives", { aura = defensives }, "player")
  if spec.stance then
    local stance = Icon(effects, "Stance", Generic({ type = "unit", event = "Stance/Form/Aura" }),
      { size = SIZES.aura, known = spec.stance })
    stance.xOffset = -(WIDTH + SIZES.aura[1]) / 2 - 2
  end

  local function Pip(count)
    local width = (WIDTH - (count - 1) * 3) / count
    return width, function(index) return (index - (count + 1) / 2) * (width + 3) end
  end

  -- A Modern Aura Group places only aura triggers: custom cast counters sit in a fixed group.
  local segments = Group("Segments", "group", 46, spec.segments and spec.segments.casts and "FIXED" or nil)
  if spec.segments then
    local width, column = Pip(spec.segments.count)
    for count = 1, spec.segments.count do
      local trigger
      if spec.segments.casts then
        trigger = CastCountTrigger(spec.segments.casts, spec.segments.count, count)
      else
        local unit = spec.segments.unit or "player"
        trigger = AuraTrigger(spec.segments.aura, "showOnActive", unit, unit == "player" and "HELPFUL" or "HARMFUL")
        -- A debuff on the target stacked by anyone (Sunder Armor) counts with anyCaster.
        if spec.segments.anyCaster then trigger.nativeFilters = nil end
        trigger.secretUseStacks, trigger.secretStacksOperator, trigger.secretStacks = true, ">=", count
      end
      local segment = Icon(segments, spec.segments.name .. " " .. count, trigger,
        Requirements(spec.segments, { size = { width, 6 }, glow = false }))
      -- Native stack conditions only colour text: the last segment carries the "full" colour.
      if count == spec.segments.count then segment.color = FULL end
      if spec.segments.casts then segment.xOffset, segment.yOffset = column(count), 0 end
    end
  end

  local points = Group("Points", "group", 36, "FIXED")
  local resource = Group("Resource", "dynamicgroup", 20, "DOWN")
  for _, power in ipairs(spec.power or {}) do
    if power.segments then
      local width, column = Pip(power.segments)
      for point = 1, power.segments do
        local data = Base(name .. " - " .. power.label .. " " .. point, nil, "texture",
          PowerTrigger(power.type, (point - 0.5) * 100 / power.segments, true), { gate = power.gate })
        data.texture, data.color, data.blendMode = "Interface\\Buttons\\WHITE8X8", SEGMENT_COLORS[point], "BLEND"
        data.width, data.height, data.xOffset, data.yOffset = width, 6, column(point), 0
        Add(points, data)
      end
    else
      local bar = Bar(resource, power.label, PowerTrigger(power.type, nil, nil, power.unit), { gate = power.gate },
        POWER_COLORS[power.type] or POWER_COLORS[0], "%p", 12)
      if power.type == 0 and not power.gate and not FOREVER_AURAS then
        -- A secret power percent picks the bar colour through a curve, in combat too.
        bar.conditions[#bar.conditions + 1] = Condition("percentpower", tostring(spec.manaWarning or 30), "barColor",
          RED, "<")
      elseif power.type == 0 and not power.gate then
        -- ForeverAuras: the native threshold drives the alpha of its whole aura, not a trigger state: a red copy
        -- laid over the mana bar is opaque below the value and transparent above, in combat too.
        local warning = Group(power.label .. " warning", "group", 0, "FIXED")
        warning.group.anchorFrameType, warning.group.anchorFrameFrame = "SELECTFRAME", "WeakAuras:" .. bar.id
        warning.group.anchorFrameParent = false
        local red = Bar(warning, power.label .. " low", PowerTrigger(0, spec.manaWarning or 30, nil, power.unit),
          { title = power.label }, RED, "%p", 12)
        red.frameStrata = 5
      end
    end
  end
  local main = Group("Main", "dynamicgroup", 4, "GRID", 8)
  for _, entry in ipairs(spec.rotation or {}) do
    SpellIcon(main, entry, SIZES.main)
  end

  local utility = Group("Utility", "dynamicgroup", -30, "GRID", 9)
  for _, entry in ipairs(spec.cooldowns or {}) do
    SpellIcon(utility, entry, SIZES.utility)
  end
  -- "Is useable" leaves out an empty slot and a passive trinket: neither has a cooldown to show.
  for _, slot in ipairs({ 13, 14 }) do
    Icon(utility, "Trinket " .. (slot - 12), Generic({ type = "item", event = "Cooldown Progress (Equipment Slot)",
      itemSlot = slot, use_itemSlot = true, genericShowOn = "showAlways", use_genericShowOn = true,
      use_testForCooldown = true }),
      { size = SIZES.utility, idle = true })
  end
  -- Racials load on the spell being known: each race sees its own, no race filter needed.
  -- "Known" falls back on the spell name. Forever has a single Berserking racial, 20554.
  -- Eureka! (gnome, Forever) has one ID per class (1259812 to 1259823): the name fallback finds the player's own.
  for _, racial in ipairs({
    { "Perception", 20600 }, { "Stoneform", 20594 }, { "Shadowmeld", 20580 }, { "Escape Artist", 20589 },
    { "Eureka!", 1259823 },
    { "Blood Fury", 20572 }, { "Will of the Forsaken", 7744 }, { "Cannibalize", 20577 }, { "War Stomp", 20549 },
    { "Berserking", 20554 },
  }) do
    SpellIcon(utility, { name = racial[1], spell = racial[2], known = racial[2] }, SIZES.utility)
  end

  local bars = Group("Bars", "dynamicgroup", -96, "DOWN")
  if spec.castBar then
    Bar(bars, "Cast", Generic({ type = "unit", event = "Cast", unit = "player", use_unit = true }),
      { title = "%n", conditions = { Condition("interruptible", 0, "barColor", {0.5, 0.5, 0.5, 1}) } },
      RED, "%p", 20)
    -- Name, time and interruptible flag of an enemy cast read secret: the bar only shows them.
    Bar(bars, "Enemy Cast", Generic({ type = "unit", event = "Cast", unit = "target", use_unit = true }),
      { title = "%n", conditions = { Condition("interruptible", 0, "barColor", {0.5, 0.5, 0.5, 1}) } },
      {1, 0.6, 0.1, 1}, "%p", 16)
  end
  if spec.pet then
    Bar(bars, "Pet", Generic({ type = "unit", event = "Health", unit = "pet", use_unit = true }), {},
      {0.2, 0.8, 0.2, 1}, "%p", 10)
  end
  for _, hand in ipairs(spec.swing or {}) do
    local swing = FOREVER_AURAS and { type = "unit", event = "Swing Timer", swingType = ({ main = 0, off = 1, ranged = 2 })[hand] }
      or { type = "unit", event = "Swing Timer", hand = hand, use_hand = true }
    Bar(bars, "Swing " .. hand, Generic(swing),
      { known = spec.swingKnown, offhand = hand == "off" }, {0.8, 0.8, 0.8, 1}, "%p", 10)
  end
  if spec.fiveSecondRule then
    Bar(bars, "5 sec rule", FiveSecondRuleTrigger(),
      { conditions = { Condition("expirationTime", "1", "barColor", {0.3, 1, 0.3, 1}, "<") } },
      {0.6, 0.6, 1, 1}, "%p", 10)
  end

  local upkeep = Group("Upkeep", "dynamicgroup", -176)
  for _, entry in ipairs(spec.upkeep or {}) do
    AuraIcon(upkeep, entry.name, entry, entry.unit, entry.kind, true)
  end
  for _, weapon in ipairs(spec.enchants or {}) do
    Icon(upkeep, "Enchant " .. weapon, Generic({ type = "item", event = "Weapon Enchant", weapon = weapon,
      use_weapon = true, showOn = "showOnActive", use_showOn = true }),
      { size = SIZES.aura, offhand = weapon == "off" })
  end

  local totems = Group("Totems", "group", -204, "FIXED")
  local totemColumn = SIZES.totem[1] + 2
  for slot = 1, spec.totems and 4 or 0 do
    TotemIcon(totems, slot).xOffset = (slot - 2.5) * totemColumn
    local buffs = spec.totemBuffs and spec.totemBuffs[slot]
    if buffs then
      local trigger = AuraTrigger(buffs, "showOnActive")
      trigger.nativeFilters = nil
      local glow = Icon(totems, "Totem " .. slot .. " buff", trigger, { size = SIZES.totem })
      table.remove(glow.subRegions, 1)
      glow.blizzardAuraDisplay = { maxIcons = 1, sharedDisplay = true }
      glow.xOffset, glow.color, glow.cooldown, glow.inverse = (slot - 2.5) * totemColumn, {1, 1, 1, 0}, false, true
    end
  end

  -- Overflow: past 8 known spells the main grid opens a second line, and every row below moves down with it.
  -- Resource bars grow down from their top, so a druid's mana bar under the form bar pushes the main grid too.
  resource.group.selfPoint, resource.group.yOffset = "TOP", 26
  Below(main, resource, -10)
  Below(utility, main, -4)
  local offset = -6
  if #upkeep.members > 0 then
    Below(upkeep, utility, offset)
    offset = offset - SIZES.aura[2] - 4
  end
  if #totems.members > 0 then
    -- A plain group always anchors by its center.
    Below(totems, utility, offset - SIZES.totem[2] / 2)
    offset = offset - SIZES.totem[2] - 4
  end
  Below(bars, utility, offset)

  local rootData = Base(root, nil, "group", { type = "aura2", unit = "player", debuffType = "HELPFUL", names = {} }, {})
  rootData.controlledChildren = {}
  rootData.anchorFrameType, rootData.anchorPoint, rootData.selfPoint, rootData.xOffset, rootData.yOffset =
    "SCREEN", "CENTER", "CENTER", 0, -180

  for _, holder in ipairs(groups) do
    if #holder.members > 0 then
      rootData.controlledChildren[#rootData.controlledChildren + 1] = holder.group.id
      children[#children + 1] = holder.group
      for _, member in ipairs(holder.members) do children[#children + 1] = member end
    end
  end

  return { m = "d", s = "5.22.0", v = 2000, d = rootData, c = children }
end

-- Shared with the utility packs builder.
Pack.Parts = {
  FOREVER_AURAS = FOREVER_AURAS, RED = RED, BORDER = BORDER, GLOW = GLOW, BLINK = BLINK, READY_SOUND = READY_SOUND,
  Text = Text, Animation = Animation, Ids = Ids, Condition = Condition, Generic = Generic, AuraTrigger = AuraTrigger,
}

return Pack
