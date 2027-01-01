-- Wand shots and the Show option of the "Cooldown/Charges/Count" trigger: a shot neither hides the icon of a ready
-- spell (On Ready), nor shows the one of a ready spell (On Cooldown), nor swaps them while the cooldown runs.
return function(test)
  local SPELL, SHOOT = 20572, 5019
  local function Icon(id, showOn, showGCD)
    return {
      id = id, uid = id, regionType = "icon", internalVersion = 91,
      triggers = { { trigger = { type = "spell", event = "Cooldown Progress (Spell)", spellName = SPELL,
        use_spellName = true, use_exact_spellName = true, genericShowOn = showOn, use_genericShowOn = true,
        track = "auto", use_track = true, use_showgcd = showGCD }, untrigger = {} }, activeTriggerMode = -10 },
      load = {}, information = {}, conditions = {}, actions = { start = {}, finish = {}, init = {} },
      animation = { start = { type = "none" }, main = { type = "none" }, finish = { type = "none" } },
      subRegions = {}, width = 64, height = 64, anchorPoint = "CENTER", selfPoint = "CENTER", anchorFrameType = "SCREEN",
    }
  end
  local idle = { startTime = 0, duration = 0, isEnabled = true, modRate = 1, isActive = false, isOnGCD = false }
  local cooldown, shoot, cooldownDuration = idle, idle, nil
  local private = test.Loader.LoadAddon(test.tocPath, "WeakAuras", { displays = {
    Ready = Icon("Ready", "showOnReady"), ReadyGCD = Icon("ReadyGCD", "showOnReady", true),
    Cooldown = Icon("Cooldown", "showOnCooldown"), CooldownGCD = Icon("CooldownGCD", "showOnCooldown", true),
  } })
  WeakAuras.IsSpellKnown = function(spell, pet) return spell == SPELL and not pet end
  WeakAuras.IsSpellKnownIncludingPet = function(spell) return spell == SPELL end
  C_Spell.GetSpellCooldown = function(spell)
    return spell == SPELL and cooldown or spell == SHOOT and shoot or idle
  end
  C_Spell.GetSpellCharges = function() return nil end
  C_Spell.GetSpellCooldownDuration = function(spell) return spell == SPELL and cooldownDuration or nil end
  C_Spell.GetSpellLossOfControlCooldownInfo = nil
  GetSpellBaseCooldown = function(spell) return spell == SPELL and 20000 or 0, 1500 end
  test.Environment.Advance(2)
  test.Frames.Fire("SPELLS_CHANGED")
  test.Environment.Advance(1)

  -- An icon that blinks within one frame plays its On Show sound again: each change counts, refreshes do not.
  local toggles, shown = 0, {}
  for _, id in ipairs({ "Ready", "ReadyGCD", "Cooldown", "CooldownGCD" }) do
    local region = WeakAuras.GetRegion(id)
    shown[id] = region.toShow and true or false
    local function Note(visible)
      if shown[id] ~= visible then
        shown[id] = visible
        toggles = toggles + 1
      end
    end
    hooksecurefunc(region, "Expand", function() Note(true) end)
    hooksecurefunc(region, "Collapse", function() Note(false) end)
  end
  local function Expect(ready, when)
    for id, expected in pairs({ Ready = ready, ReadyGCD = ready, Cooldown = not ready, CooldownGCD = not ready }) do
      local visible = WeakAuras.GetRegion(id).toShow and true or false
      assert(visible == expected, id .. (visible and " shown " or " hidden ") .. when)
    end
  end

  local Wrap = test.Secret.Wrap
  local function Timer(start, length, onGCD, secret)
    if secret then
      start, length = Wrap(start), Wrap(length)
    end
    return { startTime = start, duration = length, isEnabled = true, modRate = 1, isActive = true, isOnGCD = onGCD }
  end
  local function Duration(start, length, secret)
    local duration = test.Units.NewDuration()
    if secret then
      start = Wrap(start)
    end
    duration:SetTimeFromStart(start, length)
    return duration
  end
  -- afterShot: cooldown info and duration object of the spell once the timer of the shot is over.
  local function Shoot(onGCD, secret, ready, when, afterShot, afterDuration)
    local now = GetTime()
    cooldown, cooldownDuration = Timer(now, 1.5, onGCD, secret), Duration(now, 1.5, secret)
    shoot = Timer(now, 1.5, onGCD, secret)
    test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", SHOOT)
    test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
    for _ = 1, 7 do
      test.Environment.Advance(0.2)
      Expect(ready, when)
    end
    test.Environment.Advance(0.1)
    cooldown, cooldownDuration, shoot = afterShot, afterDuration, idle
    test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
    test.Environment.Advance(0.3)
    Expect(ready, when .. ", after the shot")
  end

  Expect(true, "before any shot")
  for _, secret in ipairs({ false, true }) do
    for _, onGCD in ipairs({ true, false }) do
      local when = (secret and "secret" or "readable") .. (onGCD and " flagged" or " unflagged") .. " shot"
      toggles = 0
      for shot = 1, 3 do
        Shoot(onGCD, secret, true, "on a ready spell, " .. when .. " " .. shot, idle)
      end
      assert(toggles == 0, toggles .. " show or hide on a ready spell, " .. when)

      local start = GetTime()
      local real, realDuration = Timer(start, 20, false, secret), Duration(start, 20, secret)
      cooldown, cooldownDuration = real, realDuration
      test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", SPELL)
      test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
      test.Environment.Advance(2)
      Expect(false, "after the cast, " .. when)
      toggles = 0
      for shot = 1, 3 do
        Shoot(onGCD, secret, false, "on a running cooldown, " .. when .. " " .. shot, real, realDuration)
      end
      assert(toggles == 0, toggles .. " show or hide on a running cooldown, " .. when)

      test.Environment.Advance(start + 20 - GetTime())
      cooldown, cooldownDuration = idle, nil
      test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
      test.Environment.Advance(4)
      Expect(true, "once the cooldown is over, " .. when)
    end
  end

  -- A potion or a trinket used while the timer of the shot runs is no spell of the player: nothing changes.
  local POTION = 17534
  toggles = 0
  for shot = 1, 2 do
    local now = GetTime()
    cooldown, cooldownDuration = Timer(now, 1.5, false, true), Duration(now, 1.5, true)
    test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", SHOOT)
    test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
    test.Environment.Advance(0.5)
    test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", POTION)
    test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
    test.Environment.Advance(0.5)
    Expect(true, "after a potion, shot " .. shot)
    test.Environment.Advance(0.5)
  end
  cooldown, cooldownDuration = idle, nil
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(4)
  assert(toggles == 0, toggles .. " show or hide around a potion")

  -- Combat ends during a shot: its timer becomes readable, and the poll reads it before any event.
  local now = GetTime()
  cooldown, cooldownDuration = Timer(now, 1.5, false, true), Duration(now, 1.5, true)
  shoot = cooldown
  test.Frames.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castGUID", SHOOT)
  test.Frames.Fire("SPELL_UPDATE_COOLDOWN")
  test.Environment.Advance(0.5)
  cooldown, cooldownDuration = Timer(now, 1.5, false), Duration(now, 1.5)
  shoot = cooldown
  test.Environment.Advance(0.5)
  Expect(true, "when combat ends during a shot")
  cooldown, cooldownDuration, shoot = idle, nil, idle
  test.Environment.Advance(4)
  assert(toggles == 0, toggles .. " show or hide when combat ends during a shot")
end
