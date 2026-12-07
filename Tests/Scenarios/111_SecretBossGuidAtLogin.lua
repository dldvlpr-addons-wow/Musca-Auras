-- Login in combat during a saved encounter: a secret boss GUID is not used as a table key.
return function(test)
  local Secret = test.Secret
  local bossGuids = setmetatable({ ["Creature-0-boss1"] = true }, { __index = function(_, key)
    -- The 12.x client raises when a secret value indexes a table.
    if Secret.IsSecret(key) then
      error("attempted to index a table with a secret key")
    end
  end })
  test.Loader.LoadAddon(test.tocPath, "WeakAuras",
    { displays = {}, CurrentEncounter = { id = 1084, zone_id = 0, boss_guids = bossGuids } },
    function()
      test.Units.DefineUnit("boss1", { guid = Secret.Wrap("Creature-0-boss1") })
      test.Units.SetCombat(true)
    end)
  test.Environment.Advance(2)
  assert(WeakAurasSaved.CurrentEncounter == nil, "saved encounter kept behind a secret boss GUID")
  assert(WeakAuras.CurrentEncounter == nil, "encounter resumed from a secret boss GUID")
  test.Units.SetCombat(false)
end
