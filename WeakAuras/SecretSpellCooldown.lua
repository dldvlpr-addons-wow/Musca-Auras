-- Musca Auras, original work by dldvlpr, GPL-2.0. See CHANGES.md.
if not WeakAuras.IsLibsOK() then return end
local _, Private = ...

-- Readiness of spells whose cooldown timing is secret in combat, for the
-- spell cooldown trigger. Without readable start and duration, the module
-- tells a real cooldown from the global cooldown, sends the ready event and
-- re-checks the spell when its cooldown should end.

local State = Private.SpellCooldownState
local IsSecret = Private.IsSecret

local POLL_INTERVAL = 0.1
local RECHECK_MARGIN = 0.05
local DEFAULT_GCD_LENGTH = 1.5
local GCD_LATENCY = 0.1
-- A cast of the spell this long before its last ready time belongs to an
-- older cooldown.
local CAST_TOLERANCE = 0.2
-- The cooldown event of a wand shot can come just before the shot itself.
local SHOT_TOLERANCE = 0.1
-- No wand shot puts a longer timer on the other spells.
local LONGEST_SHOT_TIMER = 3
local SECRET_READY_FIELDS = {
  "secretReady", "secretGCDOnly", "notReadySince", "notReadyWand", "gcdHoldOnly", "disabledAt",
}

local function ReadableBoolean(value)
  if type(value) == "boolean" and not IsSecret(value) then
    return value
  end
end

-- true while running, false when empty or expired, nil when unreadable.
function Private.IsDurationObjectRunning(duration)
  local zeroOk, isZero = pcall(duration.IsZero, duration)
  local expiredOk, hasExpired = pcall(duration.HasExpired, duration)
  if not (zeroOk and expiredOk) then
    return nil
  end
  isZero, hasExpired = ReadableBoolean(isZero), ReadableBoolean(hasExpired)
  if isZero == nil or hasExpired == nil then
    return nil
  end
  return not isZero and not hasExpired
end

-- ready (true, false or nil when unknown), active, readable remaining time.
local function ReadReadiness(spellID)
  local info = C_Spell.GetSpellCooldown(spellID)
  local isActive = info and ReadableBoolean(info.isActive)
  if isActive == nil then
    return nil, false
  end
  if ReadableBoolean(info.isEnabled) == false then
    -- A disabled spell (Inner Focus while its buff is up) has no running cooldown.
    return false, false
  end
  if not isActive then
    return true, false
  end
  local ok, duration = pcall(C_Spell.GetSpellCooldownDuration, spellID, true)
  if ok and State.IsDuration(duration) then
    local zeroOk, isZero = pcall(duration.IsZero, duration)
    if zeroOk and ReadableBoolean(isZero) ~= nil then
      if isZero then
        return true, true
      end
      return false, true, State.ReadableRemaining(duration)
    end
  end
  -- No readable timer: only the GCD flag recorded on the last cooldown event.
  -- A spell outside the GCD (Judgement, Bloodrage) has no isOnGCD at all: its
  -- active cooldown is a real one.
  return State.GetGCDFlag(spellID) == true, true
end

function Private.CreateSecretSpellCooldown(SpellDetails, GetRuneDuration)
  local gcdSpellID = 29515
  local gcdLength = DEFAULT_GCD_LENGTH
  local tracked = {}
  local timers = {}
  local polled = {}
  local pollFrame = CreateFrame("Frame")
  pollFrame:Hide()

  -- Shortest time a spell must stay unavailable to count as a real cooldown.
  local function GCDWindow()
    local info = C_Spell.GetSpellCooldown(gcdSpellID)
    local duration = info and info.duration
    if type(duration) == "number" and not IsSecret(duration) and duration > 0 then
      gcdLength = duration
    end
    return gcdLength + GCD_LATENCY
  end

  local function CancelTimer(spellID)
    local scheduled = timers[spellID]
    if scheduled then
      scheduled.timer:Cancel()
      timers[spellID] = nil
    end
  end

  local function StopRecheck(spellID)
    CancelTimer(spellID)
    polled[spellID] = nil
  end

  local function Forget(spellID)
    StopRecheck(spellID)
    tracked[spellID] = nil
    State.SetWandOnly(spellID, false)
    State.ForgetGCDFlag(spellID)
  end

  local function Recheck(spellID)
    local detail = SpellDetails.data[spellID]
    if not (detail and detail.secret) then
      Forget(spellID)
      return
    end
    SpellDetails.quietSecretCheck = true
    SpellDetails:CheckSpellCooldown(spellID, GetRuneDuration())
    SpellDetails.quietSecretCheck = nil
  end

  -- Scratch lists, reused on every call.
  local due, orphans = {}, {}

  local function ClearList(list)
    for index = #list, 1, -1 do
      list[index] = nil
    end
  end

  local sinceLastPoll = 0
  pollFrame:SetScript("OnUpdate", function(frame, elapsed)
    sinceLastPoll = sinceLastPoll + elapsed
    if sinceLastPoll < POLL_INTERVAL then
      return
    end
    sinceLastPoll = 0
    -- A recheck can add or remove polled spells.
    ClearList(due)
    for spellID in pairs(polled) do
      due[#due + 1] = spellID
    end
    for _, spellID in ipairs(due) do
      if polled[spellID] then
        Recheck(spellID)
      end
    end
    if next(polled) == nil then
      frame:Hide()
    end
  end)

  -- Without a readable deadline, the spell is polled instead.
  local function ScheduleRecheck(spellID, recheckAt)
    if not recheckAt then
      CancelTimer(spellID)
      polled[spellID] = true
      pollFrame:Show()
      return
    end
    polled[spellID] = nil
    local scheduled = timers[spellID]
    if scheduled and math.abs(scheduled.deadline - recheckAt) < RECHECK_MARGIN then
      return
    end
    CancelTimer(spellID)
    local entry = { deadline = recheckAt }
    entry.timer = C_Timer.NewTimer(math.max(recheckAt - GetTime(), 0) + RECHECK_MARGIN, function()
      if timers[spellID] == entry then
        timers[spellID] = nil
      end
      Recheck(spellID)
    end)
    timers[spellID] = entry
  end

  -- The casts of the pet are not seen: its cooldowns cannot be told apart from a shot.
  local function IsPetOnlySpell(spellID)
    return WeakAuras.IsSpellKnown(spellID, true) and not WeakAuras.IsSpellKnown(spellID, false)
  end

  -- A not ready span started while the wand held the spell, with no cast of
  -- the spell since it was last ready, only showed the Shoot timer.
  local function IsWandOnlySpan(spellID, detail)
    if not detail.notReadyWand or IsPetOnlySpell(spellID) then
      return false
    end
    -- Disabled during the span: its real cooldown follows.
    if detail.disabledAt and detail.notReadySince and detail.disabledAt >= detail.notReadySince then
      return false
    end
    local cast = State.GetLastCast(spellID)
    if not cast then
      return true
    end
    local readyAt = detail.lastReadyAt
    if readyAt == nil then
      return false
    end
    local oldestCurrentCast = readyAt - CAST_TOLERANCE
    return cast < oldestCurrentCast
  end

  -- A cooldown runs at most one base cooldown after the cast, or after the
  -- time the spell was last seen disabled. nil when the base is unknown.
  local function LatestCooldownEnd(spellID, detail)
    local ok, baseCooldown = pcall(GetSpellBaseCooldown, spellID)
    if ok and type(baseCooldown) == "number" and not IsSecret(baseCooldown) and baseCooldown > 0 then
      local start = math.max(State.GetLastCast(spellID) or 0, detail.notReadySince or 0, detail.disabledAt or 0)
      return start + baseCooldown / 1000
    end
  end

  -- A wand shot puts its own GCD on every spell, in place of the real cooldown
  -- that still runs. The real one ends at the latest one base cooldown after
  -- the cast.
  local function IsHiddenByWand(self, spellID, detail, now)
    if not State.IsWandHeld(spellID) then
      return false
    end
    local knownEnd = self.spellCdsOnlyCooldown.expirationTime[spellID]
    -- Seen ready since that reading: the spell was reset.
    local seenReady = detail.secretReady == true or detail.gcdHoldOnly
    if knownEnd and knownEnd > now and not seenReady then
      return true
    end
    local since = detail.notReadySince
    if detail.secretReady ~= false or not since or detail.gcdHoldOnly or IsWandOnlySpan(spellID, detail) then
      return false
    end
    local cooldownEnd = LatestCooldownEnd(spellID, detail)
    return cooldownEnd == nil or now < cooldownEnd
  end

  -- The timer a wand shot puts on every spell is not always flagged as a GCD.
  -- On a spell that was ready before the shot, it is no cooldown.
  -- The second value is true when a real cooldown has run out meanwhile.
  local function IsShotOnReadySpell(self, spellID, detail, remaining, now)
    local shotAt = State.GetExplainingShot(spellID)
    if not shotAt or (remaining and remaining > LONGEST_SHOT_TIMER) then
      return false
    end
    if IsPetOnlySpell(spellID) then
      return false
    end
    local seenReady = detail.secretReady == true or detail.gcdHoldOnly
    local knownEnd = self.spellCdsOnlyCooldown.expirationTime[spellID]
    if knownEnd and knownEnd > now and not seenReady then
      return false
    end
    local readyAt = detail.lastReadyAt
    local cast = State.GetLastCast(spellID)
    if cast and cast >= (readyAt or cast) - CAST_TOLERANCE then
      local cooldownEnd = LatestCooldownEnd(spellID, detail)
      local ended = cooldownEnd ~= nil and now >= cooldownEnd
      return ended, ended
    end
    if seenReady then
      return true
    end
    if not readyAt then
      return false
    end
    return detail.secretReady == nil
           or detail.notReadySince ~= nil and detail.notReadySince >= shotAt - SHOT_TOLERANCE
  end

  -- Not ready span after this update, from the values of the previous one:
  -- start time, wand flag, and whether only GCD holds made it so far.
  local function NextSpan(spellID, detail, ready, gcdHold, now)
    if ready ~= false then
      return nil, nil, nil
    end
    local since = detail.notReadySince
    if since and detail.secretReady == false then
      local holdOnly = nil
      if gcdHold then
        holdOnly = detail.gcdHoldOnly
      end
      return since, detail.notReadyWand, holdOnly
    end
    return now, State.IsWandHeld(spellID) or nil, gcdHold or nil
  end

  -- A real cooldown, longer than the GCD window, has just ended. A span made
  -- only of GCD holds never counts.
  local function EndsRealCooldown(spellID, detail, ready, now, window)
    if ready ~= true or detail.secretReady ~= false then
      return false
    end
    local since = detail.notReadySince
    if not since or detail.gcdHoldOnly then
      return false
    end
    if now - since <= window + 2 * RECHECK_MARGIN then
      return false
    end
    return not IsWandOnlySpan(spellID, detail)
  end

  function SpellDetails:UpdateSecretReady(spellID)
    local detail = self.data[spellID]
    if not tracked[spellID] then
      tracked[spellID] = true
      State.UpdateGCDFlag(spellID)
    end

    local ready, active, remaining = ReadReadiness(spellID)
    local now = GetTime()
    local window = GCDWindow()
    local recheckAt = remaining and now + remaining

    if ready and active and IsHiddenByWand(self, spellID, detail, now) then
      ready = false
      -- Until the next cooldown event, the active cooldown is the real one.
      State.ForgetGCDFlag(spellID)
    end

    -- Ready inside the GCD of a spell flagged on GCD: the empty timer is the
    -- GCD itself, so the spell is held as not ready until the window ends.
    local onGCD, onGCDSince = State.GetGCDFlag(spellID)
    local gcdHold = ready == true and active and onGCD == true and onGCDSince ~= nil
                    and now - onGCDSince < window
    if gcdHold then
      ready = false
      recheckAt = onGCDSince + window
    end

    if ready == false and not active then
      detail.disabledAt = now
    end

    local wandOnly, cooldownEnded = false, false
    if ready == false and active and not gcdHold then
      wandOnly, cooldownEnded = IsShotOnReadySpell(self, spellID, detail, remaining, now)
    end
    State.SetWandOnly(spellID, wandOnly)
    if wandOnly then
      gcdHold = true
      -- The span can have started as a real cooldown, just before the shot.
      -- After a real cooldown, READY still fires once the shot is over.
      if not cooldownEnded then
        detail.gcdHoldOnly = true
      end
    end

    local since, wand, holdOnly = NextSpan(spellID, detail, ready, gcdHold, now)
    if EndsRealCooldown(spellID, detail, ready, now, window) and not WeakAuras.IsPaused() then
      self:SendEventsForSpell(spellID, "SPELL_COOLDOWN_READY", spellID)
    end
    detail.notReadySince = since
    detail.notReadyWand = wand
    detail.gcdHoldOnly = holdOnly

    if ready == false then
      ScheduleRecheck(spellID, recheckAt)
    else
      if ready then
        detail.lastReadyAt = now
      end
      StopRecheck(spellID)
    end

    local secretGCDOnly = gcdHold or nil
    local changed = detail.secretReady ~= ready or detail.secretGCDOnly ~= secretGCDOnly
    detail.secretReady, detail.secretGCDOnly = ready, secretGCDOnly
    return changed
  end

  function SpellDetails:ClearSecretReady(spellID)
    local detail = self.data[spellID]
    if detail then
      for _, field in ipairs(SECRET_READY_FIELDS) do
        detail[field] = nil
      end
    end
    Forget(spellID)
  end

  -- A spell is watched under the rank the player knows, a cast can be another rank.
  local function NoteCast(spellID)
    State.NotePlayerCast(spellID)
    if type(spellID) ~= "number" or IsSecret(spellID) or spellID == State.SHOOT_SPELL_ID then
      return
    end
    local watchedID = Private.ExecEnv.GetEffectiveSpellId(spellID, false, false)
    if type(watchedID) == "number" and not IsSecret(watchedID)
      and watchedID ~= spellID and watchedID ~= State.SHOOT_SPELL_ID
    then
      State.NotePlayerCast(watchedID)
    end
  end

  -- The cooldown event can have been read before the shot was known.
  local function RecheckAfterShot()
    ClearList(due)
    for spellID in pairs(tracked) do
      local detail = SpellDetails.data[spellID]
      if detail and detail.secretReady == false and not detail.gcdHoldOnly then
        due[#due + 1] = spellID
      end
    end
    for _, spellID in ipairs(due) do
      Recheck(spellID)
    end
  end

  -- Returns true when the event is fully handled here.
  return function(inWorld, event, ...)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
      local spellID = select(3, ...)
      NoteCast(spellID)
      if inWorld and not IsSecret(spellID) and spellID == State.SHOOT_SPELL_ID then
        RecheckAfterShot()
      end
      return true
    elseif event == "SPELL_UPDATE_COOLDOWN" then
      if inWorld then
        State.NoteCooldownEvent(...)
        ClearList(orphans)
        for spellID in pairs(tracked) do
          if SpellDetails.data[spellID] then
            State.UpdateGCDFlag(spellID)
          else
            orphans[#orphans + 1] = spellID
          end
        end
        for _, spellID in ipairs(orphans) do
          Forget(spellID)
        end
      end
    elseif event == "PLAYER_ENTERING_WORLD" then
      State.ClearWandHold()
    elseif event == "PLAYER_LEAVING_WORLD" then
      State.ClearGCDFlags()
    end
  end
end
