-- Version announce between players (VersionCheck.lua): compare, send once per group joined, wait for the end of
-- combat, one chat line per session, never an answer to a received version, /wa announce turns it off.
return function(test)
  local private = test.Loader.LoadAddon(test.tocPath, "WeakAuras", { displays = {} })
  local Same = test.Assertions.Same
  local Fire, WowApi = test.Frames.Fire, test.WowApi

  local Compare = private.CompareMuscaVersions
  Same(Compare("1.9.0", "1.19.0"), -1, "1.9.0 older than 1.19.0")
  Same(Compare("1.19.0", "1.9.0"), 1, "1.19.0 newer than 1.9.0")
  Same(Compare("1.23", "1.23.0"), 0, "missing part counts as 0")
  Same(Compare("1.23.0", "1.23.1"), -1, "last digit")
  Same(Compare("1.23.0", "hello"), nil, "not a version")
  Same(Compare("1.23.0", nil), nil, "no text")

  local sent = {}
  C_ChatInfo.SendAddonMessage = function(prefix, message, channel)
    sent[#sent + 1] = prefix .. " " .. message .. " " .. channel
    return 0
  end
  C_ChatInfo.InChatMessagingLockdown = function() return false end
  local inGroup = false
  local realIsInGroup = IsInGroup
  IsInGroup = function(category) return inGroup and category == nil end

  -- Login delay: not in a guild, not in a group, nothing sent.
  test.Environment.Advance(11)
  Same(#sent, 0, "nothing sent alone")

  inGroup = true
  Fire("GROUP_ROSTER_UPDATE")
  Same(sent[1], "MuscaVersion 5.22.0 PARTY", "sent on joining a group")
  Fire("GROUP_ROSTER_UPDATE")
  Same(#sent, 1, "a roster change in the same group sends nothing")

  -- Left, then joined again in combat: waits for the end of combat.
  inGroup = false
  Fire("GROUP_ROSTER_UPDATE")
  WowApi.inCombat = true
  inGroup = true
  Fire("GROUP_ROSTER_UPDATE")
  Same(#sent, 1, "nothing sent in combat")
  test.Environment.Advance(31)
  Same(#sent, 1, "still in combat: still waiting")
  -- The group became a raid while the message waited: the raid gets it.
  local realIsInRaid = IsInRaid
  IsInRaid = function() return true end
  WowApi.inCombat = false
  test.Environment.Advance(31)
  Same(sent[2], "MuscaVersion 5.22.0 RAID", "sent after combat, to the group as it is now")
  IsInRaid = realIsInRaid

  local function Lines()
    local count = 0
    for _, line in ipairs(WowApi.printed) do
      if line:find("A newer version of Musca Auras exists", 1, true) then
        count = count + 1
      end
    end
    return count
  end
  Fire("CHAT_MSG_ADDON", "MuscaVersion", "5.21.0", "PARTY", "Other")
  Fire("CHAT_MSG_ADDON", "OtherAddon", "9.0.0", "PARTY", "Other")
  Same(Lines(), 0, "older version or other prefix: no line")
  Fire("CHAT_MSG_ADDON", "MuscaVersion", "5.23.0", "PARTY", "Other")
  Fire("CHAT_MSG_ADDON", "MuscaVersion", "5.24.0", "PARTY", "Other")
  Same(Lines(), 1, "one line per session")
  Same(#sent, 2, "a received version is not answered")

  -- Refused for the chat lockdown (11): tried again later.
  local refuse = true
  local send = C_ChatInfo.SendAddonMessage
  C_ChatInfo.SendAddonMessage = function(...)
    if refuse then
      refuse = false
      return 11
    end
    return send(...)
  end
  inGroup = false
  Fire("GROUP_ROSTER_UPDATE")
  inGroup = true
  Fire("GROUP_ROSTER_UPDATE")
  Same(#sent, 2, "refused by the lockdown")
  test.Environment.Advance(31)
  Same(sent[3], "MuscaVersion 5.22.0 PARTY", "sent again after the lockdown")

  -- Refused for the throttle (3): tried again later.
  refuse = true
  C_ChatInfo.SendAddonMessage = function(...)
    if refuse then
      refuse = false
      return 3
    end
    return send(...)
  end
  inGroup = false
  Fire("GROUP_ROSTER_UPDATE")
  inGroup = true
  Fire("GROUP_ROSTER_UPDATE")
  Same(#sent, 3, "refused by the throttle")
  test.Environment.Advance(31)
  Same(sent[4], "MuscaVersion 5.22.0 PARTY", "sent again after the throttle")
  C_ChatInfo.SendAddonMessage = send

  -- Outgoing addon messages restricted: tried again once the restriction ends.
  local restricted = true
  local realRestricted = C_ChatInfo.AreOutgoingAddonChatMessagesRestricted
  C_ChatInfo.AreOutgoingAddonChatMessagesRestricted = function() return restricted end
  inGroup = false
  Fire("GROUP_ROSTER_UPDATE")
  inGroup = true
  Fire("GROUP_ROSTER_UPDATE")
  Same(#sent, 4, "restricted: nothing sent")
  restricted = false
  test.Environment.Advance(31)
  Same(sent[5], "MuscaVersion 5.22.0 PARTY", "sent once the restriction ends")
  C_ChatInfo.AreOutgoingAddonChatMessagesRestricted = realRestricted

  private.ToggleVersionAnnounce()
  Same(private.db.versionAnnounceOff, true, "/wa announce turns it off")
  inGroup = false
  Fire("GROUP_ROSTER_UPDATE")
  inGroup = true
  Fire("GROUP_ROSTER_UPDATE")
  Same(#sent, 5, "off: nothing sent")
  private.ToggleVersionAnnounce()
  Same(private.db.versionAnnounceOff, nil, "typed again: on")

  IsInGroup = realIsInGroup
end
