-- Musca Auras, original work by dldvlpr, GPL-2.0. See CHANGES.md.
if not WeakAuras.IsLibsOK() then return end
local _, Private = ...

-- Tells the group and the guild which Musca Auras version this player runs, and says once a session that a newer
-- one exists. A received version is never answered, so a group never sends more than one message per member.

local L = WeakAuras.L
local PREFIX = "MuscaVersion"
local LOGIN_DELAY = 10
local RETRY_DELAY = 30
local MAX_TRIES = 120
local version = C_AddOns.GetAddOnMetadata("WeakAuras", "Version")
local announced, ready, groupSent, retryPlanned
local pending = {}

-- "1.9.0" < "1.19.0". nil for a text that is not a version, so a broken message is ignored.
function Private.CompareMuscaVersions(a, b)
  if type(a) ~= "string" or type(b) ~= "string"
    or not a:match("^%d+[%.%d]*$") or not b:match("^%d+[%.%d]*$") then
    return nil
  end
  local nextA, nextB = a:gmatch("%d+"), b:gmatch("%d+")
  while true do
    local partA, partB = nextA(), nextB()
    if not partA and not partB then
      return 0
    end
    local numberA, numberB = tonumber(partA or 0), tonumber(partB or 0)
    if numberA ~= numberB then
      return numberA < numberB and -1 or 1
    end
  end
end

local function Off()
  return Private.db and Private.db.versionAnnounceOff
end

local function GroupChannel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
    return "INSTANCE_CHAT"
  elseif IsInRaid() then
    return "RAID"
  elseif IsInGroup() then
    return "PARTY"
  end
end

local Send

local function SendPending()
  retryPlanned = nil
  local waiting = pending
  pending = {}
  for target, tries in pairs(waiting) do
    Send(target, tries)
  end
end

-- In combat, while the chat is locked or after a refusal that passes, the message is tried again a little later.
-- After an hour the message is dropped: the restriction is not one that passes.
local function Wait(target, tries)
  if tries >= MAX_TRIES then
    return
  end
  pending[target] = tries + 1
  if not retryPlanned then
    retryPlanned = true
    C_Timer.After(RETRY_DELAY, SendPending)
  end
end

-- target is "GUILD" or "GROUP". The group channel is read when the message leaves: a group that became a raid
-- while the message waited still gets it, a group left is not told.
Send = function(target, tries)
  tries = tries or 0
  local channel = target == "GUILD" and "GUILD" or GroupChannel()
  if Off() or not version or not channel then
    return
  end
  local chatInfo = C_ChatInfo
  if InCombatLockdown() or chatInfo.InChatMessagingLockdown()
    or chatInfo.AreOutgoingAddonChatMessagesRestricted and chatInfo.AreOutgoingAddonChatMessagesRestricted() then
    return Wait(target, tries)
  end
  local result, results = chatInfo.SendAddonMessage(PREFIX, version, channel), Enum.SendAddonMessageResult
  if result ~= results.Success and result ~= results.NotInGroup and result ~= results.NotInGuild then
    Wait(target, tries)
  end
end

local function SendToGroup()
  if GroupChannel() and not groupSent then
    groupSent = true
    Send("GROUP")
  elseif not GroupChannel() then
    groupSent = nil
  end
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_ENTERING_WORLD" then
    local isInitialLogin = ...
    frame:UnregisterEvent("PLAYER_ENTERING_WORLD")
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    ready = true
    if not isInitialLogin then
      -- A /reload is not a login: the group already in place is not told again.
      groupSent = GroupChannel() ~= nil or nil
      return
    end
    -- The guild is known some seconds after login.
    C_Timer.After(LOGIN_DELAY, function()
      if IsInGuild() then
        Send("GUILD")
      end
      SendToGroup()
    end)
  elseif event == "GROUP_ROSTER_UPDATE" then
    if ready then
      SendToGroup()
    end
  elseif event == "CHAT_MSG_ADDON" then
    local prefix, text = ...
    if Private.IsSecret(prefix, text) or prefix ~= PREFIX or announced or Off() then
      return
    end
    if Private.CompareMuscaVersions(version, text) == -1 then
      announced = true
      WeakAuras.prettyPrint(L["A newer version of Musca Auras exists: %s. You have %s. Type /wa announce to stop this message."]
        :format(text, version))
    end
  end
end)
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("CHAT_MSG_ADDON")

-- /wa announce: no version is sent nor shown until it is typed again.
function Private.ToggleVersionAnnounce()
  Private.db.versionAnnounceOff = not Private.db.versionAnnounceOff or nil
  WeakAuras.prettyPrint(Private.db.versionAnnounceOff and L["Version announce is off. Type /wa announce to turn it on again."]
    or L["Version announce is on."])
end
