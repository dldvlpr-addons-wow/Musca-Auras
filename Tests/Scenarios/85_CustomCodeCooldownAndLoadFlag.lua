-- Custom code helpers: IsSpellReady, GetSpellCooldownDurationNoGCD and SetSpellCooldownState read a watched spell
-- cooldown; SetLoadFlag keeps another aura unloaded until custom code gives it back to its load options.
return function(test)
  local function Icon(id)
    return {
      id = id, uid = id, regionType = "icon", internalVersion = 91,
      triggers = { { trigger = { type = "custom", custom_type = "status", check = "update", events = "",
        custom = "function() return true end" }, untrigger = {} }, activeTriggerMode = -10 },
      load = {}, information = {}, conditions = {}, actions = { start = {}, finish = {}, init = {} },
      animation = { start = { type = "none" }, main = { type = "none" }, finish = { type = "none" } },
      subRegions = {}, width = 64, height = 64, anchorPoint = "CENTER", selfPoint = "CENTER", anchorFrameType = "SCREEN",
    }
  end
  local private = test.Loader.LoadAddon(test.tocPath, "WeakAuras", { displays = { Wand = Icon("Wand") } })
  test.Environment.Advance(2)
  local Units = test.Units

  -- SetLoadFlag
  assert(private.loaded["Wand"] == true, "aura not loaded at start")
  WeakAuras.SetLoadFlag("Wand", false)
  assert(private.loaded["Wand"] == true, "load flag scanned before the next frame")
  test.Environment.Advance(0.1)
  assert(not private.loaded["Wand"], "load flag off did not unload the aura")
  private.ScanForLoads({ Wand = true })
  test.Environment.Advance(0.1)
  assert(not private.loaded["Wand"], "a later scan loaded the aura again")
  WeakAuras.SetLoadFlag("Wand", true)
  test.Environment.Advance(0.1)
  assert(private.loaded["Wand"] == true, "load flag on did not load the aura again")
  WeakAuras.SetLoadFlag("Missing aura", false)
  WeakAuras.SetLoadFlag(42, false)
  test.Environment.Advance(0.1)

  -- Cooldown helpers on a watched spell
  local SPELL, UNKNOWN = 20572, 20554
  local cooldown = { startTime = 0, duration = 0, isEnabled = true, modRate = 1, isActive = false, isOnGCD = false }
  local cooldownDuration
  WeakAuras.IsSpellKnown = function(spell) return spell == SPELL end
  local idle = { startTime = 0, duration = 0, isEnabled = true, modRate = 1, isActive = false, isOnGCD = false }
  C_Spell.GetSpellCooldown = function(spell) return spell == SPELL and cooldown or idle end
  C_Spell.GetSpellCharges = function() return nil end
  C_Spell.GetSpellCooldownDuration = function() return cooldownDuration end
  C_Spell.GetSpellLossOfControlCooldownInfo = nil

  WeakAuras.WatchSpellCooldown(SPELL)
  WeakAuras.WatchSpellCooldown(UNKNOWN)
  assert(WeakAuras.IsSpellReady(SPELL) == true, "spell off cooldown not ready")
  assert(WeakAuras.IsSpellReady(UNKNOWN) == nil, "unknown spell answered")
  assert(WeakAuras.IsSpellReady(12345) == nil, "spell not watched answered")
  assert(WeakAuras.GetSpellCooldownDurationNoGCD(UNKNOWN) == nil, "unknown spell duration")

  cooldown = { startTime = GetTime() - 10, duration = 120, isEnabled = true, modRate = 1, isActive = true,
    isOnGCD = false }
  cooldownDuration = Units.NewDuration()
  cooldownDuration:SetTimeFromStart(cooldown.startTime, cooldown.duration)
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(0.1)
  assert(WeakAuras.IsSpellReady(SPELL) == false, "spell on cooldown read as ready")
  assert(WeakAuras.GetSpellCooldownDurationNoGCD(SPELL) == cooldownDuration, "cooldown duration without the GCD")

  -- A wand shot returns its own timer in place of the real cooldown: the spell is not ready.
  local realCooldown = cooldown
  local shoot = { startTime = GetTime(), duration = 1.5, isEnabled = true, modRate = 1, isActive = true, isOnGCD = true }
  C_Spell.GetSpellCooldown = function(spell)
    return spell == SPELL and cooldown or spell == 5019 and shoot or idle
  end
  cooldown = shoot
  test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", 5019)
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(0.1)
  assert(WeakAuras.IsSpellReady(SPELL) == false, "wand shot read as a cooldown reset")
  cooldown, shoot = realCooldown, idle
  test.Environment.Advance(2)
  assert(WeakAuras.IsSpellReady(SPELL) == false, "real cooldown lost after the wand shot")

  -- Cooldown started in combat, then combat ends during a wand shot: only the timer of the shot can be read.
  cooldown = idle
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(4)
  assert(WeakAuras.IsSpellReady(SPELL) == true, "spell reset not ready")
  local Wrap = test.Secret.Wrap
  local combatStart = GetTime()
  test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", SPELL)
  cooldown = { startTime = Wrap(combatStart), duration = Wrap(120), isEnabled = true, modRate = 1, isActive = true,
    isOnGCD = false }
  cooldownDuration = nil
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(2)
  assert(WeakAuras.IsSpellReady(SPELL) == false, "secret cooldown read as ready")
  shoot = { startTime = GetTime(), duration = 1.5, isEnabled = true, modRate = 1, isActive = true, isOnGCD = true }
  cooldown = shoot
  test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", 5019)
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Frames.Fire("PLAYER_REGEN_ENABLED")
  test.Environment.Advance(0.3)
  assert(WeakAuras.IsSpellReady(SPELL) == false, "combat end during a wand shot read as ready")
  shoot = idle
  cooldown = { startTime = combatStart, duration = 120, isEnabled = true, modRate = 1, isActive = true, isOnGCD = false }
  test.Environment.Advance(2)
  assert(WeakAuras.IsSpellReady(SPELL) == false, "real cooldown lost after combat")

  -- Same with a readable duration object: without any other event, the real cooldown is read after the shot
  -- and its end fires READY once.
  cooldown = idle
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(4)
  combatStart = GetTime()
  test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", SPELL)
  cooldown = { startTime = Wrap(combatStart), duration = Wrap(20), isEnabled = true, modRate = 1, isActive = true,
    isOnGCD = false }
  cooldownDuration = Units.NewDuration()
  cooldownDuration:SetTimeFromStart(combatStart, 20)
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(2)
  shoot = { startTime = GetTime(), duration = 1.5, isEnabled = true, modRate = 1, isActive = true, isOnGCD = true }
  cooldown = shoot
  test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", 5019)
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Frames.Fire("PLAYER_REGEN_ENABLED")
  test.Environment.Advance(0.3)
  assert(WeakAuras.IsSpellReady(SPELL) == false, "combat end with a readable duration read as ready")
  shoot = idle
  cooldown = { startTime = combatStart, duration = 20, isEnabled = true, modRate = 1, isActive = true, isOnGCD = false }
  test.Environment.Advance(1.7)
  local _, readDuration = WeakAuras.GetSpellCooldown(SPELL)
  assert(readDuration == 20, "cooldown not read again after the shot: " .. tostring(readDuration))
  local readyEvents = 0
  local ScanEventsByID = private.ScanEventsByID
  private.ScanEventsByID = function(event, id, ...)
    if event == "SPELL_COOLDOWN_READY" and id == SPELL then readyEvents = readyEvents + 1 end
    return ScanEventsByID(event, id, ...)
  end
  test.Environment.Advance(combatStart + 19 - GetTime())
  assert(readyEvents == 0, "READY before the end of the cooldown")
  cooldown = idle
  test.Environment.Advance(3)
  private.ScanEventsByID = ScanEventsByID
  assert(readyEvents == 1, "READY fired " .. readyEvents .. " time(s) at the end of the cooldown")

  -- Ready spell in combat: a shot whose timer is not flagged as a GCD leaves it ready, without a new READY.
  test.Environment.Advance(4)
  assert(WeakAuras.IsSpellReady(SPELL) == true, "spell not ready before the shots")
  readyEvents = 0
  private.ScanEventsByID = function(event, id, ...)
    if event == "SPELL_COOLDOWN_READY" and id == SPELL then readyEvents = readyEvents + 1 end
    return ScanEventsByID(event, id, ...)
  end
  for shot = 1, 3 do
    cooldown = { startTime = Wrap(GetTime()), duration = Wrap(1.5), isEnabled = true, modRate = 1, isActive = true,
      isOnGCD = false }
    cooldownDuration = Units.NewDuration()
    cooldownDuration:SetTimeFromStart(GetTime(), 1.5)
    test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", 5019)
    test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
    test.Environment.Advance(0.3)
    local start, length = WeakAuras.GetSpellCooldown(SPELL)
    assert(start == 0 and length == 0, "ready spell on cooldown at shot " .. shot)
    test.Environment.Advance(1.2)
    cooldown = idle
    test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
    test.Environment.Advance(0.3)
    assert(WeakAuras.IsSpellReady(SPELL) == true, "ready spell lost after shot " .. shot)
  end
  private.ScanEventsByID = ScanEventsByID
  assert(readyEvents == 0, "READY fired by a shot on a ready spell")

  cooldown, shoot = realCooldown, idle
  cooldownDuration = Units.NewDuration()
  cooldownDuration:SetTimeFromStart(cooldown.startTime, cooldown.duration)
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(0.1)

  local state = {}
  WeakAuras.SetSpellCooldownState(state, SPELL, true)
  assert(state.progressType == "durationObject" and state.durationObject == cooldownDuration, "state duration")
  assert(state.onCooldown == true and state.changed == true, "state flag")
  state.changed = nil
  WeakAuras.SetSpellCooldownState(state, SPELL, true)
  assert(state.changed == nil, "unchanged state marked changed")

  local unknownState = {}
  WeakAuras.SetSpellCooldownState(unknownState, UNKNOWN, true)
  assert(unknownState.durationObject == nil and unknownState.onCooldown == false, "unknown spell state")

  -- Another rank of the watched spell finds it by name.
  local OTHER_RANK = 20573
  local GetEffectiveSpellId = private.ExecEnv.GetEffectiveSpellId
  private.ExecEnv.GetEffectiveSpellId = function(spell, ...)
    if spell == OTHER_RANK then return SPELL end
    return GetEffectiveSpellId(spell, ...)
  end
  assert(WeakAuras.IsSpellReady(OTHER_RANK) == false, "other rank not found by name")
  assert(WeakAuras.GetSpellCooldownDurationNoGCD(OTHER_RANK) == cooldownDuration, "other rank duration")
  private.ExecEnv.GetEffectiveSpellId = GetEffectiveSpellId

  -- Custom code also reaches the helpers through the ForeverAuras alias.
  local func = assert(WeakAuras.LoadFunction("return function(spell) local state = {} "
    .. "ForeverAuras.SetSpellCooldownState(state, spell, true) ForeverAuras.SetLoadFlag('Wand', false) "
    .. "return ForeverAuras.IsSpellReady(spell), ForeverAuras.GetSpellCooldownDurationNoGCD(spell), state.onCooldown end",
    "custom-code-helpers"), "custom code not compiled")
  local ready, duration, onCooldown = func(SPELL)
  assert(ready == false and duration == cooldownDuration and onCooldown == true, "helpers from custom code")
  test.Environment.Advance(0.1)
  assert(not private.loaded["Wand"], "SetLoadFlag from custom code")

  -- A secret cooldown the game does not settle reads as unknown, not as ready.
  local Secret = test.Secret
  cooldown = { startTime = Secret.Wrap(GetTime()), duration = Secret.Wrap(120), isEnabled = true, modRate = 1,
    isActive = Secret.Wrap(true) }
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(0.1)
  assert(WeakAuras.IsSpellReady(SPELL) == nil, "unsettled secret cooldown answered")

  -- In combat the GCD is secret: a ready spell still reads as on the GCD ("On Global Cooldown", Hide GCD Text).
  local GCD = 29515
  local gcdInfo = { startTime = Secret.Wrap(GetTime()), duration = Secret.Wrap(1.5), isEnabled = true, modRate = 1,
    isActive = true }
  local gcdDuration = Units.NewDuration()
  gcdDuration:SetTimeFromStart(Secret.Wrap(GetTime()), 1.5)
  cooldown = idle
  C_Spell.GetSpellCooldown = function(spell)
    if spell == GCD then return gcdInfo end
    return spell == SPELL and cooldown or idle
  end
  C_Spell.GetSpellCooldownDuration = function(spell) return spell == GCD and gcdDuration or nil end
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(0.05)
  local _, _, gcdCooldown = WeakAuras.GetSpellCooldown(SPELL, nil, true)
  assert(gcdCooldown == true, "secret GCD not seen as the GCD of a ready spell")
  _, _, gcdCooldown = WeakAuras.GetSpellCooldown(SPELL, nil, false)
  assert(not gcdCooldown, "GCD reported without Show GCD")
  -- Load switches and spell sets: a bad switch is ignored, a bare list is a set.
  WeakAuras.SetLoadSwitch("Switch", true)
  assert(WeakAuras.IsLoadSwitchOn("Switch") == true, "switch not on")
  WeakAuras.SetLoadSwitches({ Switch = false })
  assert(WeakAuras.IsLoadSwitchOn("Switch") == false, "switch not off")
  assert(pcall(WeakAuras.SetLoadSwitch, "", true), "empty switch name raised")
  assert(pcall(WeakAuras.SetLoadSwitches, 42), "bad switch table raised")
  assert(pcall(WeakAuras.SetAuraSpellSet, "Set", { spellIDs = { 774, "8936" } }), "spell set refused")
  assert(pcall(WeakAuras.SetAuraSpellSet, "List", { 774 }), "bare spell list refused")
end
