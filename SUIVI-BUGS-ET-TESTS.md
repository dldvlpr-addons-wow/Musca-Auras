# Suivi des bugs et des tests : Musca Auras

Fichier interne unique (non publié, exclu par `.pkgmeta`). Il remplace `BUGS-A-TRAITER.txt` et `TESTS-EN-JEU.md`
(fusionnés le 2026-10-08) et ajoute les constats de l'audit `wow-api` du même jour.

1. Bugs à traiter : signalements reçus et tests KO, avec leur état.
2. Audit `wow-api` du 2026-10-08 : écarts entre le code et le source Blizzard de Forever 70245.
3. Tests en jeu : l'ordre des tests, ce qu'il faut voir, les résultats déjà notés.
4. Résultats reçus, puis le prompt à donner à Claude à la fin.

Pour chaque test, note **OK**, **KO** (avec le texte exact de l'erreur ou ce que tu vois) ou **non testé**.
Les tests marqués 🔴 sont bloquants : s'ils échouent, note-le et passe quand même aux suivants.

---

# 1. Bugs à traiter

### B1. Throw Weapon absent (clos 2026-10-16 : non reproduit le 2026-10-09, Thrown présent dans Load et Item Type Equipped)
Signalement : « The Throw Weapon item type is missing in both the trigger type and in the "Load" conditionals. »

Constat dans le code : `WeakAuras/Types.lua:4484-4488` n'exclut pas le type 16 (Thrown) sur Forever, seul Glaives (9)
l'est. La liste vient de `C_Item.GetItemSubClassInfo(2, i)` (`Types.lua:4490-4494`) et sert au trigger
(`Prototypes.lua:9394-9397`) comme au chargement (`Prototypes.lua:2223-2229`), d'où l'absence aux deux endroits.
Cause probable, non vérifiée : `C_Item.GetItemSubClassInfo(2, 16)` renvoie nil sur Forever. Test : étape 12.1.

### B2. Masque : icônes géantes en jeu (corrigé, reste le test en jeu : étape 12.6)
État au 2026-10-16 : `Private.MasquePinSize` (`SecretAuraAppearance.lua:84`) est appelé par `SyncMasque` (`:118`) et par `RegionTypes/Icon.lua:395`, et il est couvert en headless par `Tests/Scenarios/39_AppearanceContract.lua`. Seule l'étape 12.6 reste à faire, avant le 22 octobre.

Signalement court : « using any masque skin, any WA you make looks normal when you have the options menu open and
making the aura, as soon as it triggers in game the icon is like gigantic ».

Rapport détaillé (ForeverAuras 0.70.3-BETA.1, Masque 12.1.1-Alpha), résumé :
- Symptôme : une icône skinnée par Masque est plus grande que la largeur et la hauteur de l'aura. Ça arrive dès qu'un
  nouveau bouton d'aura apparaît en combat, et après un relog pour toutes les icônes skinnées. Changer la taille dans
  les options corrige jusqu'au prochain nouveau bouton.
- Cause : Masque recalcule l'échelle du skin depuis `Frame:GetSize()` à chaque passe (`_mcfg:ForceUpdate()` puis
  `SetFrameSize()` sans argument, `Core/Core.lua` de Masque). Une taille donnée par `Group:SetFrameSize()` ne sert que
  si `GetSize()` est secret. Dans `SecretAuraAppearance.lua`, `SkinWithMasque` skinne la base depuis le callback
  `initializeFrame` du conteneur, avant que Blizzard pose le bouton à `elementWidth`/`elementHeight` et le restreigne.
  `GetSize()` renvoie alors la taille d'avant la mise en page. Masque la garde en cache, puis `GetSize()` devient
  secret et Masque ne la remet plus à jour. `RegionTypes/Icon.lua`, `UpdateSize`, a le même défaut pour les régions
  Icon dans une géométrie secrète.
- Correctif proposé : fixer la taille configurée dans la config Masque du bouton (`_MSQ_CFG.FrameWidth` et
  `FrameHeight`) et remplacer le `SetFrameSize` du bouton : sans argument (ForceUpdate de Masque), il garde la taille
  fixée ; avec arguments (`Group:SetFrameSize`), il la met à jour. Une fonction `Private.MasquePinSize(button, width,
  height)`, appelée dans `SkinWithMasque` avant `SetFrameSize`/`ReSkin`, et dans `Icon.lua`, `UpdateSize`, avant le
  `ReSkin` de `UpdateTexCoords`. Taille fixée : `Display.Dimensions(data)` (chemin natif), `region.width * |scalex|`
  (chemin Icon).
- Testé par l'auteur du rapport : la taille tient en entrant en combat avec de nouveaux buffs et après un relog.
- Note de l'auteur : le défaut est surtout chez Masque ; le correctif reste sans effet si Masque change.
- Vérifié dans Musca Auras (2026-10-08) : le rapport vise ForeverAuras, mais le même chemin existe ici sous d'autres
  noms. `SkinWithMasque` y correspond à `AttachToMasque` (`SecretAuraAppearance.lua:105-126`), appelée par
  `Display.StyleMasque` (`:128`). Elle passe `Display.Dimensions(data)` à `group:SetFrameSize` puis `ReSkin`, sans
  fixer la taille dans `_MSQ_CFG`. `Icon.lua`, `UpdateSize` (`:348`) puis `UpdateTexCoords` (`:361`) : même
  exposition. Le bug a donc toutes les chances de se produire aussi dans Musca Auras.
- Test : étape 12.6.

Texte d'origine du rapport détaillé :

```text
Version: ForeverAuras 0.70.3-BETA.1, Masque 12.1.1-Alpha

Symptom
Icons with a Masque skin applied are drawn larger than the aura's configured width/height. It happens as soon as a fresh aura button appears in combat, and after a relog for every skinned icon. Changing the width/height in the options "fixes" it until the next fresh button.

Cause
Masque computes its skin scale from Frame:GetSize() at the start of every skin pass (_mcfg:ForceUpdate() -> SetFrameSize() with no arguments in Core/Core.lua). A size supplied via Group:SetFrameSize() is kept only as a fallback for when GetSize() returns a secret — if the size is readable, Masque overwrites the supplied value with whatever it measures.

In SecretAuraAppearance.lua -> SkinWithMasque, the shared base is skinned from the container's initializeFrame callback, i.e. before Blizzard has laid the button out to elementWidth/elementHeight and before it restricts the frame. GetSize() is still readable at that moment and returns the pre-layout size, so Masque caches that and scales the Icon/Cooldown regions to it. Once the button is restricted, GetSize() is secret and Masque keeps using the stale cached size. Re-styling an already laid-out button (e.g. editing the size in options) reads the correct size, which is why that appears to fix it temporarily.

RegionTypes/Icon.lua -> UpdateSize has the same exposure for ordinary Icon regions inside secret geometry.

Fix (patch attached)
Pin the configured size on the button's Masque config so Masque never re-derives it from GetSize(): set _MSQ_CFG.FrameWidth/FrameHeight and replace the per-button SetFrameSize so a no-argument call (Masque's ForceUpdate) keeps the pinned size, while an explicit call (Group:SetFrameSize) still updates it. One helper, Private.MasquePinSize(button, width, height), called from:

    SecretAuraAppearance.lua SkinWithMasque — before SetFrameSize/ReSkin
    RegionTypes/Icon.lua UpdateSize — before the ReSkin in UpdateTexCoords

The pinned size is Display.Dimensions(data) (native path) / region.width * |scalex| (Icon path) — the same values already passed to Masque, so intended sizing is unchanged.

Tested: icons hold their configured size through entering combat with fresh buffs and through a relog.

Note: The root issue is arguably Masque's — SetFrameSize() without arguments shouldn't overwrite an explicitly supplied size. The pin works with the current Masque API and would be harmless if Masque changes that later.
```

### B3. Tests KO notés à l'étape 5 (clos 2026-10-16 : les trois tests sont OK le 2026-10-09)
Code relu le 2026-10-09 contre l'API Forever 70291 : Durability et Tracking collent à l'API, aucune cause trouvée. Instance Type : ids Forever 242, 243, 233, 250 sans nom dans `Types.lua`. Corrections suspendues aux `/dump` de l'étape 12.7.
- **Equipment Durability** : ok 2026-10-09 (overall 17, lowest 0, broken 1 ; aura du slot 6 ok), aucun correctif.
- **Tracking** : ok 2026-10-09 (Find Herbs 2383 et Inverse), aucun correctif.
- **Load, Instance Type** : ok 2026-10-09 (Gouffre de Ragefeu, difficulté 1 : Dungeon (Normal) chargé dedans, None dehors), aucun correctif.
- Tranché le 2026-10-16 : les tests du 2026-10-09 confirment `CHANGES.md` (2026-10-04), qui dit Equipment Durability
  et Tracking « Tested in game on WoW Forever 70124 ». Aucun correctif, ni dans `CHANGES.md` ni dans le code.

### B4. Étape 8 marquée « bug » sans détail (clos 2026-10-16 faute de constat)
Le titre de l'étape 8 portait « bug » sans précision. Les tests de l'étape 8 sont OK le 2026-10-09, sauf le mode
groupe, non testé faute de groupe. À rouvrir avec le test concerné et ce qui a été vu si le bug revient.

### B5. Fenêtre /wa : la barre d'outils déborde (clos 2026-10-21 : corrigé en 1.13.0, OK en jeu)
Signalé le 2026-10-21 sur capture, client en français : la barre d'outils dépasse la fenêtre, le bouton Guide est
tronqué, « Changelog » chevauche « Mettre à jour les auras ». Auras inutilisées, Remplacer et Masquer le CDM en
icône ou case seule, bouton Guide à la largeur de son texte, libellés français raccourcis. OK en jeu le 2026-10-21,
taille minimale comprise.

### B6. HUD Voleur : les points de combo ne suivent pas la cible (clos 2026-10-21 : corrigé en 1.13.0, OK en jeu)
Signalé le 2026-10-21 : après un changement de cible, les pastilles gardent les points de la cible précédente. Le
trigger écoute `PLAYER_TARGET_CHANGED` et `COMBO_TARGET_CHANGED`, et le seuil des pastilles se calcule sur
`GetComboPoints` au lieu de `UnitPowerPercent`. Scénario 77. OK en jeu le 2026-10-21, en combat et hors combat.

---

# 2. Audit `wow-api` du 2026-10-08

Source : mémoire de l'agent `wow-api` (clone Blizzard Forever 1.60.1.70245, live 12.1.0.69933). Tous les TOC
sont en Interface 16001 : seul Forever est concerné. Aucun bug bloquant.

### Important (prouvé dans le source)
- **A1. Absorbs masqués sur Forever.** `Prototypes.lua:3361-3367` (événements `UNIT_ABSORB_AMOUNT_CHANGED`,
  `UNIT_HEAL_ABSORB_AMOUNT_CHANGED`) et `Prototypes.lua:3578-3592` (champs `absorb`, `healabsorb`) sont réservés à
  `IsMistsOrRetail()`. Or `UnitGetTotalAbsorbs` et `UnitGetTotalHealAbsorbs` existent sur Forever
  (`UnitDocumentation.lua:1286` et `:1302`, événements `:4090` et `:4297`). Comportement en jeu non prouvé : étape 12.2.
  Fait le 2026-10-21 (1.13.0) : options Show Absorb et Show Heal Absorb du trigger Health, texte seulement (montants
  toujours secrets, ni condition ni seuil). Reste le test en jeu avec un bouclier : étape 12.2, test 5.

### Risques (information non vérifiée, à tester en jeu)
- **A2. Cooldown des icônes sans `pcall`.** `RegionTypes/Icon.lua:454-455`, `:686-688`, `:715` appellent `SetCooldown`
  et `SetCooldownFromDurationObject`, marquées protégées dans le source Forever. `SecretAuraSingle.lua:1196` et `:1201`
  utilisent `pcall`. Le test 2.1 (icône de cooldown en combat) est OK : pas d'erreur vue sur ce chemin.
- **A3. Valeurs pouvant être secrètes, lues sans garde.** Rôle (`UnitGroupRolesAssigned`) : `BuffTrigger2.lua:1463`
  (clé de table) et `:1588`, `GenericTrigger.lua:4080` et `:4090`, `WeakAuras.lua:1753`. Portée (`UnitInRange`) :
  `BuffTrigger2.lua:189-190`. Spécialisation d'arène (`GetArenaOpponentSpec`) : `BuffTrigger2.lua:1481`. Modèle déjà
  protégé : `ClassicEraTriggers.lua:373`. Test : étape 12.3.
- **A4. Sortie de combat sans nouvel essai différé.** `SecretRestrictions.lua:87-100` relance la mise à jour sur
  `PLAYER_REGEN_ENABLED` sans relecture différée. Selon des sources web, le secret se lève 0,3 à 1 s après la fin du
  combat. Sans `ADDON_RESTRICTION_STATE_CHANGED` ensuite, les auras ne seraient pas relues. Test : étape 12.4.
- **A5. `C_Item.IsItemInRange` sans `pcall`.** `GenericTrigger.lua:5212`. Des sources web la disent protégée en
  combat. `IsSpellInRange` est sous `pcall` (`Prototypes.lua:35`). Test : étape 12.5.
- **A6. Enchantement d'arme.** Les champs de `GetWeaponEnchantInfo` ne passent pas par `IsSecret`
  (`GenericTrigger.lua:4521-4525`). Unité de `timeLeft` non documentée (le code la traite en millisecondes). Le test
  de l'étape 3 (enchantement temporaire) est OK.
- **A7. `WA_GetUnitAura` (code des utilisateurs).** `AuraEnvironment.lua:28-39` : aucun test de secret ; un résultat
  vide en combat ne prouve pas que l'aura est absente.
- **A8. `IsAuraFilteredOutByInstanceID`.** `BuffTriggerNativeFilter.lua:32-34` compare le résultat hors du `pcall`.
  Qu'il ne soit pas secret est une supposition. Réponse attendue de la commande 1.14.

### Pistes (API disponibles, non utilisées)
- `PLAYER_PVP_FLAG_CHANGED` (Forever) : le chargement sur le flag PvP ne se rafraîchit que via `UNIT_FLAGS`
  (`WeakAuras.lua:1987`).
- `UnitUsesAmmo`, `C_Spell.GetItemCooldown` : présents seulement en 70245, tester leur existence avant l'appel.
- `C_Secrets.CanCompareUnitTokens` : utile pour `Private.UnitIsUnit` (`SecretRestrictions.lua:20-33`).

### Conforme
`C_Secrets`, objets `Duration`, `SetTimerDuration`, `GetAuraDuration`, `GetAuraApplicationDisplayCount`, options des
conteneurs d'auras et des textures de dissipation, `C_SwingTimer`, `IsSpellKnown`, `AddAuraSound`, filtre
`IMPORTANT`, `GetTotemDuration`, `C_LossOfControl`, détection de saveur (par le TOC).

### Non couvert
Reste de `Prototypes.lua` pour les rôles ; `WeakAurasOptions/` (grep seulement). Deux écarts sans effet tant qu'il n'y
a pas de TOC retail : `RemoveDispelTypeTexture` (`SecretAuraConditions.lua:1032`), `SetAuraGroupEnabled` sans garde.

---

# 3. Tests en jeu

---

## Étape 0 : préparation (5 min)

- [ ] Installer **BugGrabber + BugSack** : ils gardent le texte complet des erreurs, mieux que la fenêtre de base.
- [ ] Désactiver ForeverAuras (les deux addons ne doivent pas tourner ensemble).
- [ ] En jeu : `/console scriptErrors 1`, puis `/reload`.
- [x] `/wa` ouvre les options, sans erreur.
- [x] `/wa tutorial` ouvre le tutoriel, et les deux boutons d'import marchent.

Pour copier une erreur : ouvre BugSack, copie la première ligne et les 5 lignes de pile qui suivent.

---

## Étape 1 : vérifications du client (2 min, à coller telles quelles)

Tape chaque commande et note le résultat affiché.

| # | Commande | Résultat attendu | Résultat noté |
|---|---|---|---|
| 1.1 | `/dump select(4, GetBuildInfo())` | un nombre inférieur à 20000 (16001) | OK : 16001 |
| 1.2 | `/dump WOW_PROJECT_ID, WOW_PROJECT_MAINLINE` | noter les deux valeurs | 1, 1 (voir note) |
| 1.3 | `/dump C_SpecializationInfo and C_SpecializationInfo.GetSpecialization()` | un numéro de spé, ou nil | OK : 1 |
| 1.4 | `/dump C_Secrets ~= nil, issecretvalue ~= nil` | `true, true` | OK : true, true |
| 1.5 | `/dump C_CooldownViewer ~= nil` | `true` | OK : true |
| 1.6 | `/dump GetInventoryItemDurability(1)` | deux nombres (si casque équipé) | OK (2026-10-09) |
| 1.7 | `/dump C_Minimap.GetNumTrackingTypes()` | un nombre ≥ 1 | OK : 23 |
| 1.8 | `/dump GetInstanceInfo()` dans un donjon | noter le 3ᵉ nombre (ID de difficulté) | fait hors donjon (Kalimdor, 0) : à refaire en donjon |
| 1.9 | `/dump C_EncounterTimeline and C_EncounterTimeline.IsFeatureAvailable()` | noter (décide la phase E) | false (hors combat de boss) |
| 1.10 | `/dump C_EncounterTimeline and C_EncounterTimeline.IsFeatureEnabled()` | noter | false (hors combat de boss) |
| 1.11 | `/dump C_Texture.GetAtlasInfo("RaidFrame-Icon-DebuffMagic") ~= nil` | `true` | OK : true |
| 1.12 | `/run local f=CreateFrame("Frame") print(pcall(f.RegisterEvent,f,"COMBAT_LOG_EVENT_UNFILTERED"))` | noter : `true` = journal de combat utilisable, `false` + erreur = interdit | interdit (2026-10-09) : `true false` + `ADDON_ACTION_FORBIDDEN` (ForceTaint_Strong, `UNKNOWN()`) |
| 1.13 | `/dump C_CombatLog.IsCombatLogRestricted(), CombatLogGetCurrentEventInfo ~= nil` | `true false` (2026-10-09) : journal restreint, `CombatLogGetCurrentEventInfo` absent |
| 1.14 | **en combat**, avec un buff sur toi : `/run local a=C_UnitAuras.GetAuraDataByIndex("player",1,"HELPFUL") print(a and issecretvalue(C_UnitAuras.IsAuraFilteredOutByInstanceID("player",a.auraInstanceID,"RAID")))` | noter : `false` = on peut reconnaître un buff secret par ses filtres, `true` = non | erreur (2026-10-09) : « GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by '*** ForceTaint_Strong ***' ». Non mesurable par `/run` en combat (A8) |

Notes :
- Tape la commande seule, sans le texte de la colonne « Résultat attendu » : coller `` ` | `true, true` `` à la suite
  donne l'erreur `` '<eof>' expected near '`' ``.
- 1.2 : `WOW_PROJECT_ID` = 1 sur le client testé (70124). D'après le source 70245, `WOW_PROJECT_ID` vaut
  `WOW_PROJECT_CAMELOT` (18) sur les builds récents. Sans effet sur l'addon : la saveur vient du TOC (`Init.lua:389-398`).
- 1.9 et 1.10 : false hors combat de boss. Refaire pendant un boss (étape 10) avant de fermer la phase E.

---

## Étape 2 : 🔴 le combat de base (15 min, sur n'importe quel mob)

### 2.1 Icône de cooldown en combat
- [ok ] Crée une aura Icon, trigger **Cooldown** sur un de tes sorts (ID exact).
- [ ok] Hors combat : lance le sort, le cadran tourne et le chiffre descend.
- [ ok] En combat : pareil, sans erreur. **Risque n°1** : si une erreur parle de `SetCooldown` ou de fonction protégée, note-la en entier.

### 2.2 Buff posé en combat
- [ ok] Aura Icon, trigger **Aura**, sur toi, un buff que tu te poses (spell ID exact).
- [ok 2026-10-09] Ajoute un texte `%p` et un texte `%s`.
- [ok 2026-10-09] Hors combat : icône, durée qui descend, stacks.
- [ok, corrigé] Pose le buff **en combat** : l'icône apparaît, `%p` descend, `%s` montre les stacks. Relance en combat de ton propre buff : minuteur remis à zéro (option B). Stacks figés en combat : limite du moteur, notée dans TUTORIAL.md.
- [ok] À la fin du combat, l'aura reste juste (pas de doublon, pas de figé).

### 2.3 Barre de vie et de mana en combat
- [ok] Aura Progress Bar, trigger **Health** sur `target`, puis une autre **Power** sur `player`.
- [ok, corrigé : UNIT_HEALTH, texte %p / %t natif] En combat, les deux barres bougent.
- [ok 2026-09-30, natif] Même chose en **Progress Texture** : Left to Right sur Health `target`, Clockwise sur Power `player`, les deux bougent en combat.
- [ok 2026-09-30, natif] Aura **Text** `%percenthealth% (%health / %maxhealth)` sur `target` : les chiffres changent en combat.
- [ok 2026-09-30, natif] Aura **Progress Bar**, trigger **Cast** sur `target` : la barre apparaît et avance quand le mob incante en combat.
- [corrigé 2026-10-09 (doc) : TUTORIAL.md:54 corrigé, cible non joueur = « Show only below (%) ». ko 2026-10-09 : la barre ne passe jamais au rouge. `/dump issecretvalue(UnitHealth("target"))` = true hors combat : PV de la cible secrets même hors combat, condition numérique ignorée (`Conditions.lua:323`). TUTORIAL.md:54 à corriger pour la cible. Contournement natif « Show only below (%) » 50 sur Health `target` : ok 2026-10-09, la barre s'affiche] Ajoute une condition « Health < 50 % » : elle garde son dernier état en combat (attendu), et se remet à jour à la fin.

### 2.4 Global Cooldown
- [ok 2026-10-09] Trigger **Global Cooldown** : il s'affiche à chaque sort, en combat aussi.
- [ok 2026-10-09, pack chaman] `/wa pstart`, 20 s de combat, `/wa pstop`, `/wa pprint` : 117 ms dans WA sur 19,7 s (0,59 %). Auras : Bouclier de foudre 138,83 ms, Chaman - Mana 85,56 ms, Horion de terre 39,09 ms. Systèmes : frame tick 317,59 ms, dynamic conditions 67,67 ms, UNIT_POWER_FREQUENT 25,39 ms. Anomalie : « generictrigger cd tracking ERROR: count is not zero: 6 ».

---

## Étape 3 : armes, munitions, enchantements (10 min)

- [ok ] **Swing Timer, main hand** : la barre repart à chaque coup.
- [non testé, écarté par l'utilisateur 2026-10-09] **Off hand** (si deux armes) : barre séparée, juste après un buff de vitesse d'attaque.
- [ok 2026-10-09, chasseur] **Ranged / baguette** : la barre suit le tir automatique.
- [ok 2026-10-09 après correctif : Out of Range loin sans coup, In Range au contact avant le premier coup, In Range + Inverse au contact sans coup seulement. Filtre de portée actif sans coup en cours (`Prototypes.lua`). ko 2026-10-09, chasseur : « MÊLÉE » et sans cible OK, « LOIN » (Out of Range) jamais affiché. API OK (`IsTargetWithinSwingRange` true collé, false loin). Cause confirmée : le trigger exige un coup en cours (`duration > 0`, `Prototypes.lua:7029`), aucun coup de loin. Avec Inverse + Out of Range : loin affiché, collé caché, sans cible caché, ok. À trancher : filtre de portée sans coup en cours, ou doc « Inverse pour hors portée »] **Swing Timer, Target In Range** : réglé sur In Range, l'aura s'affiche au corps à corps ; sur Out of Range, loin de la cible ; sans cible, ni l'un ni l'autre.
- [ok 2026-10-09, chasseur : Count, Total Carried, filtre Ammo Item] **Ammo** (chasseur, guerrier, voleur) : Count = munitions équipées, Total Carried = toutes les munitions des sacs ; le filtre d'objet Ammo Item ne montre l'aura qu'avec la munition choisie.
- [ok ] **Enchantement temporaire** (poison, pierre à aiguiser, huile) : sur les deux armes, les deux s'affichent avec leur durée.

---

## Étape 4 : dissipation (10 min, un mob ou un joueur qui pose des débuffs)

Reporté le 2026-10-09 : pas de source de débuffs disponible pour le moment.

- [ ] Bordure avec **Color by Dispel Type** sur une aura de débuff : magie bleue, malédiction violette, poison verte, maladie marron.
- [ ] Même test **en combat** : les couleurs restent justes. Si une couleur est fausse, note le type et la couleur vue (les ID de type sont supposés).
- [ ] Sous-élément **Dispel Type Icon** : hors combat, l'icône Blizzard du type ; en combat, un rond de la couleur du type.
- [ ] Une condition qui change la couleur de la bordure gagne toujours sur la couleur de dissipation.

---

## Étape 5 : nouveaux triggers et options (15 min)

- [ok] **Bag Space** : ramasse un objet, Free Slots baisse ; Include Specialty Bags compte le carquois.
- [ok 2026-10-09] **Equipment Durability** : meurs une fois, Lowest et Overall baissent ; un seul slot fonctionne.
- [ok, corrigé] **Role** : en groupe, choisis un rôle dans la recherche de groupe, l'aura suit.
- [ok 2026-10-09] **Tracking** : Find Herbs par son ID de sort, l'aura suit l'activation ; Inverse fait l'inverse.
- [ok 2026-10-09] **Load, Instance Type** : dans un donjon, la liste des difficultés est remplie et le filtre marche.
- [ok 2026-10-09, chaman] **Conditions, Game Hides Combat Data** (ex-Secret Restrictions Active) : vrai en combat, faux après.
- [ ok] **Cooldown, condition On Global Cooldown** (avec Show Global Cooldown) + Hide Cooldown Text : le chiffre disparaît pendant le GCD seulement.
- [ ok] **Aura, Elapsed Time ≥ 5** : l'aura s'affiche 5 s après la pose du buff.
- [ok 2026-10-09 après correctif : WeakAuras `9:59`, Old `9m`, Modern `9m 59s` (groupe « Test %p Old Modern », Bouclier de foudre). Règles Old / Modern ajoutées au formatter natif (`DurationText.lua`). ko 2026-10-09, chaman, Bouclier de foudre en secretAura : les 3 formats (WeakAuras, Old, Modern) donnent le même affichage `9:59`. Formatter natif `SubTextNative.lua:8-29` mis hors de cause : `/run` hors combat, `CreateSecondsFormatter` puis `Format(599)` donne « 9 Minutes 59 Seconds » par défaut, « 9 m » avec SetDesiredUnitCount(1) + OneLetter, « 9 m 59 s » avec 2, pcall true. Le texte `9:59` ne vient donc pas de ce formatter : le binding n'est pas utilisé ou ignore SetFormatter. À corriger après les tests] **Texte `%p`** : format Old / Modern et Increase Precision Below suivent les réglages, en combat aussi.

---

## Étape 6 : Cooldown Manager (5 min)

- [ ok] `/wa cdm` hors combat : le Cooldown Manager de Blizzard s'affiche / se cache. En combat : message de refus.
- [ok ] Après `/wa cdm`, aucune erreur « action bloquée » (taint) en combat.
- [ok] Trigger Cooldown : la liste **From the Cooldown Manager** est remplie et règle le sort.
- [ok ] Trigger Aura (Exact Spell ID coché) : la liste **From the Cooldown Manager** ajoute les ID d'un buff suivi.

### 6.5 Lien Cooldown Manager ↔ aura en combat (décide si on reconnaît un buff secret par son sort)

But : savoir si un addon peut lire, en combat, quel buff le Cooldown Manager affiche. Si oui, on pourra reconnaître
par son ID de sort un buff posé en combat dont les données sont secrètes (comme le fait ForeverAuras).

1. [ok 2026-10-09, chaman, Bouclier de foudre suivi] Hors combat : `/wa cdm` pour afficher le Cooldown Manager. Dans ses réglages (Edit Mode > Cooldown Manager),
   mets 2 ou 3 de tes buffs dans **Tracked Buffs**, dont un qui apparaît en combat (proc, bijou, talent).
2. [ok 2026-10-09 : 6 lignes ; Bouclier de foudre = `200311 15 324` (entrée, instance, sort lisibles) ; 5 autres entrées `nil nil`] Hors combat, buff actif, colle cette commande (une seule ligne) :
   ```
   /run local S=issecretvalue for _,v in ipairs({BuffIconCooldownViewer,BuffBarCooldownViewer})do for _,f in ipairs(v:GetItemFrames())do local c,a,s=f.cooldownID,f.auraInstanceID,f.auraSpellID if c then print(c,S(a)and"S"or a,S(s)and"S"or s)end end end
   ```
   Note ce qui s'affiche : une ligne par buff suivi (ID d'entrée, ID d'instance, ID de sort ; S = secret).
3. [fait 2026-10-09 : buff gardé depuis le hors combat, `200311 15 324` lisible. Bouclier reposé en combat : `200311 S S`, ID d'entrée lisible, ID d'instance et ID de sort secrets. Conclusion : l'ID d'instance ne sert pas ; l'ID d'entrée Cooldown Manager reste lisible et identifie le buff suivi] **En combat**, avec le buff posé pendant le combat, recolle la même commande. Note les lignes.
4. [interdit 2026-10-09 : « GetUnitAuraInstanceIDs(): Auras cannot be accessed when secret while tainted by '*** ForceTaint_Strong ***' », non mesurable par `/run`] Toujours en combat, colle :
   ```
   /run local t=C_UnitAuras.GetUnitAuraInstanceIDs("player","HELPFUL") print(#t) for _,i in ipairs(t) do print(i, C_Secrets and C_Secrets.ShouldUnitAuraInstanceBeSecret and C_Secrets.ShouldUnitAuraInstanceBeSecret("player", i)) end
   ```
   Résultat déjà noté (combat non précisé) : 3 auras, ID 25, 3 et 1, toutes `false`.
   Note si l'ID d'instance vu à l'étape 3 apparaît ici, et si sa ligne dit `true` (aura secrète).

Résultat utile : à l'étape 3, l'ID d'entrée est un nombre et l'ID d'instance est un nombre (pas `SECRET`), présent à
l'étape 4. Si la commande 2 ou 3 affiche une erreur, copie-la en entier.

---

## Étape 7 : 🔴 filtres natifs et auras secrètes (10 min)

Passée le 2026-10-09 : pas de contrôle disponible (chaman niveau 16). Aura de test prête (groupe « Test 7 Filtres natifs »). Reste bloquante pour la release.

- [ ] Trigger Aura sur `target`, Debuff, **Game Categories** (ex-Native Filter) seul, Is = Crowd Control.
- [ ] Hors combat : un contrôle posé s'affiche, avec son nom.
- [ ] En combat : un contrôle posé s'affiche sans nom, avec icône, durée et stacks dessinés par le jeu.
- [ ] Même aura avec **Clones** et deux contrôles : pas d'erreur, deux icônes.
- [ ] Is = Cast by Me or my Pet : seulement tes débuffs.
- [ ] Une aura sans filtre natif se comporte exactement comme avant.

---

## Étape 8 : groupe, glow, divers (10 min) (voir B4, clos)

- [ok 2026-10-09, Pixel, Autocast, Bouton, Proc] Action **Glow** (Pixel, Autocast, Proc) sur une icône : le glow est visible et bien dessiné.
- [non testé 2026-10-09, pas de groupe] Trigger Aura en mode groupe (party) : les membres sont trouvés, pas d'erreur de GUID en combat.
- [ok 2026-10-09] L'unité Multi-target n'est plus proposée dans le trigger Aura.
- [ok 2026-10-09] Un trigger Combat Log affiche l'avertissement « combat log fermé ».
- [ok 2026-10-09 : condition spellInRange sur Horion de terre, condition range ≤ 10 sur Range Check target] Portée : une aura avec condition de portée sur la cible change bien en s'éloignant.

---

## Étape 9 : import ForeverAuras (10 min)

Validée avant le 2026-10-09 selon l'utilisateur. Aucune trace écrite des résultats (texte du chat, auras qui diffèrent).

- [ ] Dans ForeverAuras (réactivé seul), exporte 3 ou 4 auras variées : Cooldown Manager, Aura (Blizzard), Swing, Ammo, Bag Space, bordure ou icône de dispel.
- [ ] Désactive ForeverAuras, réactive Musca Auras, importe les chaînes.
- [ ] Le chat affiche « Converted from ForeverAuras. » et la liste de ce qui n'est pas converti.
- [ ] Chaque aura importée marche comme dans ForeverAuras. Note celles qui diffèrent.

---

## Étape 10 : donjon ou raid (si possible, 30 min)

Reportée le 2026-10-09 : pas de donjon ni de raid accessible (chaman niveau 16).

- [ ] Un vrai combat de boss avec 5 à 10 auras chargées : pas d'erreur, pas de chute de FPS.
- [ ] `/wa pstart encounter`, fais le boss, `/wa pprint` : note les 3 lignes les plus chères.
- [ ] Refais les commandes 1.9 et 1.10 pendant le combat.

---

## Étape 11 : tests du 2026-10-05 (chaman 16, 30 min)

Exports à importer avec `/wa` > Import. Relance le jeu avant (nouveaux fichiers). Garde BugSack ouvert.

### 11.1 Lot 2 BuffTrigger2 (code déplacé, même comportement attendu)
1. [ok 2026-10-09, couvert par l'étape 2 (buff sur soi hors combat, en combat, relance)] **Lightning Shield sur toi** : l'icône apparaît avec la durée et les charges. Relance avant la fin : la durée repart à zéro.
   Export « Lot2 A: Lightning Shield player » :
   ```
   !WA:2!DnvZoTTtqCqTsizPIu9bouHudrcU0cTkPLdi1pIPofQcXiBdxtw7DS9wS31S76abPEHt9CEeY5EIl9EEcwLhH(iKNGURnv)L(7dZoFS78BMFZ417BxyJTX)C75KygnGvXJHTxBjQsMX4ELscJkSMJbbswXrsiJp1ljras8MZ5qQoC40sWX8y)ywoJ)TNO)CUJXkw)(yglhZUHo2)gcwMD9I)5WfNQZekUo9h6lKiU0kkHqjImlh9H06EjNKMcCXM7XFunXrQXYhPlKoZmskQaeVOt3oVJxjGHARXllqY4mqeKXUXJUquF0td0eq3frvjjM6LFI7GZ7FXaNknurL5OPaFwf9rCSkFoQ(fHn2NXWWVwZjNHWxotd0O4CKqmosIYbQCl)IQCjXYV27ErccnnhIcoP3z9gQAB5ikH4TQvi3bgLveQe4uu(L62tZa)E1vau2ZCpPpsZjzZqusHrJEO6z9xInuV2yKP)5cqt2yHY2HYOWcajGajhOPYSnU3yz6q1(oficTV6vQxRSv7Royd1B0hB()90MGlF5aMStREh1Aajnts1nqRGmcKJB1qnpGOX61HZz6cp6y3HHU(ZeqEsTdv3vnH7Z1dad2rbh776oKFBZMY0ovempzIbKECcDIPfYMlQI8RxGehTLYEP2mcfFvkNvrXtu2CTdjCRCMrmYiAVB5IAJjebjkhgVOb3rLMYyXPdh66pYXlm07SL13lHrLbAoFNMN99kHKKmv19)IwVl4Dr4Gth6QXu9b1hBVRq9PXQp)NM8f6DU)PF9KqLZoQJvDvFr5gLbgA665MXaP5pKhi0egVzKzfPdKqsTSfrV)GoDo4T2tE6p(7
   ```
2. [ko 2026-10-09 : rien ne s'affiche (trigger aura2). Même constat que le pack chaman avant passage en secretAura] **Flame Shock sur la cible** : l'icône apparaît. Relance sur le même mob : la durée repart. Change de cible : l'icône disparaît.
   Export « Lot2 B: Flame Shock target » :
   ```
   !WA:2!DnvZoTnqqyqfjKSurQ(ahqCiej4sluuqGQqQ)etDkursqogUMS2ES9wS31S76abPEHt9CEeY5EIl9EEcwLhH(iWtqN1MQkvFy35BMDMVz)2Xl3Xo3oYo6hBoJgYzd4LIqyZLwqkvPCr)cfLZKwZIajrvkikivmPFCSeuRyntajyy)jfGJjzVqEgx81xGFo3Z55l)qiNNfXVLnY7wAKk9M5)1HBucwjsyv5pYtQicLvqmLrLPwo4MY6bLGMKac5A7iE2m2rHC5rWgP1uZkJKdYnCE3(hUVOuc9q4Of5evykihKYVTpBUSARnY0yaVgbLXXMgwCABVUDU8CNsKRaK(eqnTK9mrwfVIuLHFnUlpc(5sozCs0vtrIggMrKYryEzatTUxEzMIA5v5DNajLLKbbdoTD3290nTCKfq46vg07bJXtuMcems2v49dLGF901au02CoLhbfL0Pegn3yXos)YolImApcgAeaHeq1osQTDyCgmhisyGsaSev6QpyqMBOExNCcL1r)A9B026D17TQ(T42A)VNM0OInoNRA1W54gDYqnSbQDHx3OwvEKWcXrHl4yphCIBpFxVPsilUYH(GNQd3rG5zOnyWjEUU9e3vpLmPvjnsep2uFhbLn209PZKLbEvdpYJxxBVaHbKWRte8sw0yTTaDOG7utnldnln3UyEfymvsdYGrZR5DyHPnMFwVEUEdD6773V7IQZfZzQbOCVvDAFRuQOXt0h8VOvJb9V0)8Z65ICQFV(dn3wQ)4i9N(DD987FH3zF5uFTZw6t0hO)S2nifOjPQBMzEbO1)D8iLfZf1VwwbyGyAILTm4W9A1AV9ThVY3)Zp
   ```
3. [ko 2026-10-09 : rien ne s'affiche, comme le test 2] **Flame Shock, filtre natif Cast by Me** : comme le test 2, seul ton Flame Shock compte. Si rien ne s'affiche alors que le test 2 marche, note-le.
   Export « Lot2 C: Flame Shock target native PLAYER » :
   ```
   !WA:2!Dn1ZQTntq8eAHacAGAd(qPhCdKqpL6AiMsovjJuC(WwoiReONSwjTsABK3vz3voXb6LCO0Z(rWN7PaLE3pbl(rOpc(j4BwPuAP6WUZF2zMFZVz0UonM1iUr83E9kseJoHvYJWVENnOszgJpUqsyuHXQySajl5ijoJVyCsIal)Xkoof86VOaBPJ1lILZ4)3ZGpR7zSz7(qeJLhZULg4DljwMDZ6FBWoofsekQk798esexAeMqOerMHfCjnEqYjPPyUy)J4pj(1TLcSlssMJDi5smpWscf3dbaRlVY3mCWsTkfKeVY6dDoPZA6FfrRWlgA(jBVGnZqYOmSysg72X01IQlZi9lHMnSmjr3x8bMEJCUCOvjaPqaLPy5Ys6t4XO4LOQi8R1hXIXFFhRCgk(QLaCMgLJeIaiUCmv2YBwzUKy4vz9OqbHMMJdNmWCKPR6qdlrboQvLa5ESwylHcqMIYVcObGP(52RX4ct97KEqtXYwIOKzAjAp1lC2eRNqGYunTWfyyOelunTOmkEngjWtKCmnvMT3dAnDhQ6yndrOoQJvVt1u1r9(9uDHR9)xlhqIlE7qMSB7(N22jh432a3fDD7AwPDnl3UMEFerJG1Nlyqhe232132BPaNNuzq1BBTBhoKfnicN03Z22LFx9M1IULKyEYCD16Zj056EjBLOm0RAJtCAlvZnGAik66uoRKgpx1KdgK47Kl1ht1hhCyX6kL5ebjmhhSUUUtl0Wy95UU2EtTg77pE0MQ3LWOYja5)M6W(CPqsswO69hVvlfJV0F45U2qnvFuzEWHcLvGQ)VQZN)4l8o)Sb(k73OCu9uNPgeMHjPzYBwPNhK6)OEKqty86zNri4iHKA0qeEYXD7ECNgZF(x()d
   ```

### 11.2 Barre de progression dans un Modern Aura Group
4. [ok 2026-10-09] Le groupe s'affiche avec la barre Lightning Shield (temps à droite) et l'icône Flame Shock à côté. Plus de message « use an Icon display ». En combat aussi.
   Export « Fix 1: Modern Aura Group with bar » :
   ```
   !WA:2!Ls5ZpTXruCCCjPu2wf14KqXuizdQH2qBPGtaLsvtLxQnqLXGwBSQ6f7z3D8Utz9mBMzwZpK6fupWz)NGpNtCj39FbpXFk8xqFZA3gAupePAjVEEJN5nV33VF2jxZ8(lFXdhW8f86IuPpD(j8siskxN84kStSxBt79ebuj3UuQKyVTuKMyFmthz7rKxrs1rc5(jAMGRSCmzPDFfnUZbcgx7Tv5Ank7kpD)oDuuDUbsAiUWgNMqLemByg8IOSWi9tLA6j6uj9CNy2zNrKb9n5QLIfqDQwUsJR9i(hfIhopylrSq(l5YL7GjxDL1DpMfOJ(Zprs8ZkInCvAIuB51HXzQiSM4mT15AjlmKkv3zj54HntEGI6lP6dvuxc)O6j044D)zvBhnwFdg9FMEo5tn16nxYCfFwXNpiG6L2PtwZSt5Qhu5WQoP4z5LetoLk7NYhFqwj31uB9OngfBKZxprMI3YpRxMe)CnQxOktIBIvj2iVXjwqcA2pvrB5htuQ2EAsmAlZ42nnwZSCZMDjpfJhgt9QVtP9kvd(klhvc1FMSbSZOMb9jCwxIrD2aUxLRcWUXe0Y0NsSpf8afuWHl40HuIIwxJ2FOoAQZnrMgewZPlHXRaFhSkuawdkof8m8N7)UZSiliz(mSHSPDvJZYXYZUEeJghyiMljCFKyYWdyQZXzgzNgVSyMHIsXO1urs6MD6E13YTC5AYtgJrftzb970dpM1W9lz8EM2iAGk1ZndWulpdu4km8TqtpOGeNWqz9npAzES4tsgMf0JPyEX02dhDYTsmL3L7wRwz3wU7U9onUkBzDeCDDuulmAx)EQsZ6CQ77SImIy)dBuD3ALVuizONLP3d2zF3D)T9R1Ou1bgnNn6LMlz8oc5i)XYd)JoSqRlwaYn)eWTSGpaMejnfrBCnAe8r5GPHB7(wWX5mHOBUZ9fI4aXX82WDF1W)oOCqiUL8OTBb33cEGfmZDwc(SMWSTrtBo4ZNZ5fRU(QWcYDk5UhsWWJqktgs1WJTGfF9eWtAcl1g(sdgbpDjyz4RnJ(MS4Vn75x8MRpIstkzWoTRPnIGvmG27clp)9dFMndF820Usm6)i6i8pY28YcSbmf8H43xaFpSzo4hgZamFo8JrWlNdnD4NGp(vqvlyplOMv(U5dYhCXSj5XTRLI4yAWwrS4aKVxgwh(vuG98es86nuyJNgM21qljd9gFjuLyXXT)363CO(TbuW1CNqr4rGnSa8quTgokpJruuvsYFZSG3BESoc2()J0atMCVBMZ6jeF8TRB)FjkHYKm96LwVhw4)OxkV1xPyXvwnFVB9h)1d
   ```

### 11.3 Remaining Time avec une texture en plus
5. [partiel 2026-10-09 : trigger ok (même réglage sans bande de texture : rien avant 5 s, icône sous 5 s). Aura complète avec bande et sous-texte %s : rien ne s'affiche, cause non trouvée (export d'origine sans backslashes dans le chemin de texture ; région à suspecter)] Flame Shock sur un mob : rien les 7 premières secondes, puis sous 5 s l'icône **et** la bande rouge apparaissent ensemble, et disparaissent ensemble. En combat aussi.
   Export « Fix 2: Flame Shock under 5 s with texture » :
   ```
   !WA:2!DnvZUTnoq4y0TOaQaz3y4Mdl6bVfTbOhQRRbCqBrVyLAVXlITdKusoAtjosI1sKkKuo)aSxYHIE2pc(WEApLl9UFci8JqFeYtWskPTPO6G4W5B4WVVrFQ2G6c)UT60Pv76P1X1XF5PRibmQllNhapDRnOCzmJpjtsyuH1kmiqYCoscX8RMegkajE7vCisd7DvgyBoStalHX)RhOFSVMXsRDtaJLGzxqN5CbblJpF9)NOpos3juqr733rirCPLFiHseXw26fP1nsojkc4IT3Jxf(5SNiGaoipraoi6C3mijz4hfZSLAoSQeRNMMRVVmiDw2VH05(Xd872VTD32llRsxYJ1c0ppm0if(H9Cgn4KJY257Wt0zrsgV(hSZ1uZxZ2iqUmNwXlRSDmszb4vUFedd)7w2jme(0L5cyAqcsiMPpxcqL76KMNijwofz3ZxqOrjGV7H9g1BS65w2Imiy3IaY1Gj4ocvcCkk5u94qpX(6DZbiRNPoPdspdJxIOKuteDF12d2GnFQ0BMAMlCToyuSq1WMYOWAajaxjhOrY4hDJzNr2QxBNIi0bQxPAPAOETQ9JuVrV8R)CMNrWzVCa5YMDEFZbjOuOPBmlyEZCkg4n72u08cImUPeUuByGBr0aTr6yMwc(h0FSxFh9ypjSiHQ7DLWd46(yyHV7bo97pMFzPh7Qo5e8YWf6RRdhs5e6cJCIxjY9DkmFI3VRQXg9wFuW8iotZI)r1WGxra17Q9TQqVYLSUdnJZqua0dJNqfNbO5gxJyeGjOQQeUNNJ4W0b5jjNftKG6XNVYW8PzfAXEIN3KrRRA9bLo)A1o(bTBTFLONMQ9bofLRE4d9JbsuSCN1vGf574n54fQg8k(U08AQ51ZErwrVNUGii(jWm1HRhoECFNPLx8McWqgv6Qnj)rzTFkxijHxP6EpAHJEYjEhnCCF1FE(kJtGu(t9TeAiJx6AS81aHKiR6l(L)()(d
   ```
6. [ ] Même aura, ajoute un texte `%s` : sous le seuil, il suit les stacks (pas figé).

### 11.4 Power « Show at or above the value instead »
7. [ok 2026-10-09] Le texte « MANA OK » s'affiche à 50 % de mana ou plus, disparaît en dessous, en combat aussi.
   Export « Fix A: Mana 50% or more » :
   ```
   !WA:2!TjvZUnnqq4gfKQKbHGGuHdfKBLApwfvibesCWUkw8tBsXX0cNAw7DC8IC21A21PjvIlrCGZ5apa5mN6fUZnUzLhbEeYta7AhXHkU4D(2XZ8nFZ(vZRHmS1bhE4bnBmQbTb9Bpbf5QughWEFi4430TZSybx1NDfSZssUkrG9YumbxADnLjZsjtdGjQfN401XU37S3lZnvqONnpxcxeLsKYbHkskWvB5pkpvXS8lVD)qjJpmfc7)AhDTf32YvMbrBvgOjZeGt7fhlb1VxGWqnLbtZaxLMTLYecvC5hRsxFn8tvWT3y2LcKEosYMD(6GfXSja9CgvL8178hTmeJikwu5fUoAisIkfvBFPIGkRWygNjtSC1hkRzkKnCiGY7UpUo87UkZ0KRtN9aJw56gogcsqqMisPd8HXAr7FQ4sal2n0SOaCEMbAQS2QBuWUTAM9O)tJCcfJHblnz(xXdMzGgUhmpNVEISYUVre6sRWNiOWp2W186LDppKDL97ZjuKOi2bbRyCfGCs6zAvPf(pXpNlvS4PUh3XlyoHZmlibVDX2ElP5yj4cd3OeIeCQSyhxUGd)cisOVcb(qvYMZmiZZurB3reg3R4zfTk2PODXZ3S4f6JhFZB2LrZEOhBITZlTpHWj2TAUNTaThjqWpsKkW3EA9Mh8uZN21RpxcPXNk0tF4rD6g0XFfHhP9KEizujXH9pYVtNU4KkZqTdZz05XJ1m4OxFxx93LnO4vlK5H(LolTzUYdDujJ1QvR(cJkzRD6mESaR2iwH6eXSHwngFRV83
   ```
8. [ok 2026-10-09, pas d'erreur Lua. « MANA » reste blanc de 100 à 0 de mana, hors combat aussi : puissance secrète, condition toujours fausse. Disparition de toutes les auras vue une fois avec le groupe complet « Test 11 Restants » après un combat (pas d'erreur BugSack, IsPaused false, WeakAurasFrame affiché). Non reproduite ensuite : ni avec le groupe découpé en 4 (A Cast Succeeded, B Cast, C Power, D Glow), ni avec le groupe complet réimporté (deux combats), ni au banc. À surveiller] Ajoute une condition numérique « Power >= 50 » sur un trigger Power : en combat, aucune erreur Lua (la condition reste fausse, attendu).
9. [ ] (voleur, si possible) Swing Timer « Remaining <= 0.2 » + Power sans comparaison, Show only below 80 + Show at or above coché, All Triggers : « NOW » s'affiche en fin de swing avec 80 d'énergie ou plus.

### 11.5 Pixel Glow
10. [ok 2026-10-09] Lightning Shield actif : les points du glow tournent. Clique plusieurs fois sur l'aura dans `/wa` : le glow continue de tourner.
   Export « Fix B: Lightning Shield pixel glow » :
   ```
   !WA:2!DjvSUTnpq4eexeanK2y46HIm4MHmKMAeO2KHUzLAH0cNedzNSgtkEsIW0KYKu2XbOlE4h)Z(rWZDklDppbe(rjpbLu2fOOAG8UV70DFFhVTdRQWN103V5PvhvLuL8)hSKgl49efYy4GTwHk0zc5n5AQGR8wsafsxirAito7MKefOR4TucP2W9NLdbUFokwWeYVVJ9l4rHy02ZJfcgrmLpiAkLOZg)8FaAtsTvcfxw(ZJuAKu7HtOCQkZlWEP9MRL00uqQ27i5gZ7YFRcILG(wfeH4d7Ldm23(QAqG2YHLRJ1YsZ83GSN)DkVZ)t(F2kdCrsIJWYlB3PB4TDckS9cNZqZa5Ic(Mg5LVVJBtG(R9VsqGFUvatGi3TOqb3hZqk1aSgXaUUE0OcMM6fvIEewr5Pma37Ywx16AZ79cu5qC9sd6JGZ4fkxdsoIDNvF2rWVEzia5TC5PJq2Hs2ceNoYzXp3Sx4kIB2BDU3juPvOcorzQfWfC4zaPGEAjWt1z7o355uO5KGrikp0CS5dMAMtmFCxtt71R)xKdPK8ddPp0i4ln6qtZ0Cl)B0lJcmsJC6daRrktm9jep2Us0vy5o(I2x3VD0cfWskbm(VSoCOenQS94Exe1U91YhwVTmZVGswKmX2NGu2ujLpXPJSLQcCu5AK646MARSUyu8WuPOGt(VfUgFXMTQT3XutAJ7Ww5ocLW4cGhpRBLtB6F2ChMR1rDDKUmL(z04HCqPE1g6FpscOdXPLvUd1gA)aN5aCg40(4LUrlD9A)tuEIqU(zWdBdKqt9QoPYp(n
   ```
11. [ok 2026-10-09, glow Proc (le type Pulse n'existe pas)] Même chose avec le glow principal de l'aura (onglet Display, Glow, type Proc puis Pulse) : visible et animé après un clic.
12. [ok 2026-10-09] Même chose dans un Modern Aura Group.

### 11.6 Include Pets (Aura Modern)
13. [ ] En groupe avec un chasseur ou un démoniste : Aura (Modern), unité Party, Include Pets = Pets only, un buff du familier : seul le familier est suivi.
14. [ ] Players and Pets : joueurs et familiers. Le familier invoqué après coup est pris en compte sans `/reload`.

### 11.7 Jamais testés (anciennes versions)
15. [ ] **Charges de sort en combat** : Cooldown Progress (Spell) avec `%s`, sur un sort à charges.
16. [ok 2026-10-09] **Hide when target dies** (Spell Cast Succeeded) : l'aura se cache à la mort de la cible.
17. [ok 2026-10-09] **Hide when target changes** (Spell Cast Succeeded) : l'aura se cache au changement de cible.
18. [ok 2026-10-09] **Important** sur les incantations des autres unités (trigger Cast).
19. [ ] **Ignore out of checking range** (Unit Characteristics, en groupe) : un membre hors de portée est ignoré.

---

## Étape 12 : tests issus de l'audit du 2026-10-08 (20 min)

### 12.1 Throw Weapon (B1)
1. [fait 2026-10-09 : "Thrown", false. Le sous-type Thrown existe sur Forever] `/dump C_Item.GetItemSubClassInfo(2, 16)` : noter le résultat (nil, ou le nom du type).
2. [fait 2026-10-09 : 9 = "Warglaives", false ; 15 = "Daggers", false] `/dump C_Item.GetItemSubClassInfo(2, 9)` et `/dump C_Item.GetItemSubClassInfo(2, 15)` : noter, pour comparer.
3. [ok 2026-10-09 : Thrown présent dans Load ; le trigger lit la même liste] Un guerrier ou un voleur avec une arme de jet équipée : trigger Item Type Equipped (Item Type) et Load, Item Type Equipped.
   Le type Thrown est-il proposé ?

### 12.2 Absorbs (A1)
4. [fait 2026-10-09, chaman sans bouclier : « secret 0 » (valeur secrète, puis 0)] `/dump UnitGetTotalAbsorbs("player"), UnitGetTotalHealAbsorbs("player")` sans bouclier : noter (0 attendu).
5. [ ] Avec un bouclier d'absorption sur toi (prêtre : Power Word: Shield, ou un objet) : refaire la commande 4, noter.
   Puis une aura texte, trigger Health sur player, Show Absorb coché, texte `%absorb` : le montant du bouclier s'affiche.
   Deux nombres corrects = les absorbs peuvent être ouverts sur Forever.

### 12.3 Rôle et portée en groupe, en combat (A3)
6. [ ] En groupe, rôle choisi, **en combat** : `/dump issecretvalue(UnitGroupRolesAssigned("party1"))`. Noter.
7. [ ] Même chose avec `/dump issecretvalue((UnitInRange("party1")))`. Noter.
8. [ ] Une aura Aura (Legacy) en mode groupe, filtrée par rôle : en combat, pas d'erreur Lua.

### 12.4 Sortie de combat (A4)
9. [ok 2026-10-09, Lot2 A Bouclier de foudre posé en combat, mis à jour à la sortie] Aura Icon, trigger Aura sur un buff posé **en combat**. Sors du combat sans rien toucher : l'aura se met à
   jour (durée, stacks) dans les 2 secondes, sans changer de cible ni relancer le buff. Noter le délai vu.

### 12.5 Portée d'objet en combat (A5)
10. [ ] Trigger Cooldown Progress (Item) sur un objet utilisable à distance, condition **Item in Range** : sur une
    cible ennemie, **en combat**, pas d'erreur `ADDON_ACTION_BLOCKED` ni d'action bloquée dans BugSack.

### 12.6 Masque (B2)
11. [ ] Masque installé, un skin appliqué. Aura Icon sur un buff posé en combat : l'icône garde la taille réglée.
12. [ ] `/reload` puis relog : les icônes skinnées gardent leur taille.

### 12.7 Diagnostics des KO sans cause (B1, B3, 11.1)
13. [ok 2026-10-09 : 1, 19 ; slots lus ; aura de test conforme (overall 17, lowest 0, broken 1)] Durability : `/dump INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED`, puis `/run for s=1,19 do print(s, GetInventoryItemDurability(s)) end`. Noter ce que « un seul slot fonctionne » veut dire (quel réglage, quelle valeur vue).
14. [ok 2026-10-09 : active true, spellID 2383 ; aura de test et Inverse conformes] Tracking : Find Herbs actif, `/run for i=1,C_Minimap.GetNumTrackingTypes() do local t=C_Minimap.GetTrackingInfo(i) print(i, t.name, t.active, t.spellID) end`. Noter la ligne Find Herbs.
15. [ok 2026-10-09 : difficulté 1, Normal, party ; aura de test conforme dedans et dehors] Instance Type, **dans un donjon** : `/dump select(3, GetInstanceInfo())` et `/dump GetDifficultyInfo(select(3, GetInstanceInfo()))`. Noter, puis ouvrir la liste Instance Type du Load.
16. [ok 2026-10-09 : IsClassicEra() = true ; Thrown présent dans la liste du Load] Thrown : `/dump WeakAuras.IsClassicEra()`. Puis la liste Item Type du Load : Thrown présent ?
17. [écarté 2026-10-09 par l'utilisateur : débuff de cible = trigger Aura (Modern)] Flame Shock aura2 (11.1 tests 2 et 3), sur un mob, hors combat, Flame Shock posé : `/dump issecretvalue(C_UnitAuras.GetAuraDataByIndex("target",1,"HARMFUL|PLAYER").spellId)`. true = le trigger Aura (Legacy) ne peut pas voir ce débuff, utiliser Aura (Modern).

## Étape 13 : tests de la 1.15 (2026-10-29, 45 min)

Entrées du 2026-10-25, 2026-10-26 et 2026-10-29 de `CHANGES.md`. Rien n'est testé en jeu.

### 13.1 Code custom
1. [ ] Une aura custom qui appelle `WeakAuras.WatchSpellCooldown(id)` puis `WeakAuras.IsSpellReady(id)` : `true` sort prêt, `false` en recharge, `nil` pendant un cooldown secret en combat.
2. [ ] `WeakAuras.GetSpellCooldownDurationNoGCD(id)` : la recharge s'affiche sans le GCD.
3. [ ] Trigger custom qui appelle `WeakAuras.SetSpellCooldownState(state, id, true)` : barre de recharge, condition `onCooldown` utilisable.
4. [ ] `/run WeakAuras.SetLoadFlag("<id d'aura>", false)` : l'aura se décharge ; `true` la rend à ses options de chargement.

### 13.2 Page Packs
5. [ ] `/wa`, New Aura, bouton Packs au-dessus de Premade Auras : HUD de ta classe en tête, puis les packs utilitaires par catégorie.
6. [ ] Whole HUD sur un HUD installé : la boîte propose « Update », le HUD se met à jour.
7. [ ] Un bloc seul (Procs par exemple) sur un HUD installé et déplacé : seul ce bloc change, positions du reste gardées.
8. [ ] Les 24 packs utilitaires : chacun s'importe sans erreur Lua et s'affiche dans sa situation (combat, groupe, hors combat).

### 13.3 Son de voix retiré
9. [ ] Une aura 1.14.0 avec voix enregistrée : après chargement, plus de son de voix, pas d'erreur Lua.

### 13.4 Valeurs secrètes
10. [ ] Trigger Threat Situation en combat : pas d'erreur Lua.
11. [ ] Texte custom avec un nombre secret, format précision 0 : nombre arrondi affiché, pas d'erreur Lua.

### 13.5 Packs de classe
12. [ ] Son sur un proc (Overpower, Clearcasting...) ; rappel « Fading » avant la fin d'un buff ; barre Enemy Cast sur un mob qui incante ; swing timer à distance (chasseur, arme de jet).
13. [ ] Icône Defensives : Power Word: Shield reçu, potion défensive, et les défensifs de classe actifs (Shield Wall et Last Stand du guerrier, Barkskin du druide, Evasion du voleur, Deterrence du chasseur). Leur ancienne icône de buff a disparu, la recharge reste.
14. [ ] Prêtre : Power Word: Shield sur la cible en une seule icône (bouclier ou recharge). Paladin : proc Infusion of Light. Mage : 4 segments d'Arcane Blast, 18 s depuis le premier lancer, non relancés par les suivants.
15. [ ] Paladin : rappel « Fading » sur Righteous Fury à 60 s de la fin.
16. [ ] Chasseur : texte « In melee range » en combat quand la cible est au contact, caché à distance. Texte « Ammo: N » (aura Low Ammo) sous 200 munitions équipées, hors zone de repos.
17. [ ] Voleur : rappel de stock de poison sous 5 Instant Poison ou Deadly Poison du plus haut rang connu ; un seul rappel par poison.
18. [ ] Guerrier : plus d'icône Deep Wounds.
19. [ ] Debuff sur soi (Forbearance, Weakened Soul) : visible en combat après un premier passage hors combat.

### 13.6 Notice des packs de classe
20. [ ] Premier `/reload` en 1.15.0 : la notice des packs de classe s'affiche. Second `/reload` : elle ne revient pas.

## Étape 14 : tests de la 1.18, rebranding (2026-11-13, 25 min) : OK le 2026-11-13

Entrée du 2026-11-13 de `CHANGES.md`. Aucun test headless ne couvre le rendu : tout se vérifie ici. Client en
anglais, sauf 14.6.

### 14.1 Première connexion
1. [x] Connexion avec une sauvegarde 1.17 : le popup « Quoi de neuf 1.18 » s'ouvre, un seul bouton OK, textes aux
   couleurs de la charte. Second `/reload` : il ne revient pas.
2. [x] Fenêtre d'options, bouton « Changelog » : l'entrée 1.18.0 s'affiche.
3. [x] Chat : le préfixe des messages (`prettyPrint`) dit « Musca Auras » dans la couleur primaire, plus aucun
   « WeakAuras » affiché hors attribution et mention du Discord.

### 14.2 Icône et points d'entrée
4. [x] Liste des addons (écran de sélection et menu Échap) : icône Musca ronde sur les cinq addons, `## Notes`
   nouvelle sous Musca Auras.
5. [x] Bouton de la minicarte : icône Musca, couleur fixe (plus de teinte aléatoire). Infobulle aux couleurs de la
   charte. Clics inchangés : gauche ouvre `/wa`, Shift met en pause, droit ouvre le profilage, milieu cache l'icône.
6. [x] Menu des addons de la minicarte (compartiment) : entrée Musca Auras avec icône. Clic : ouvre `/wa`. Survol :
   infobulle.
7. [x] Échap, Options, AddOns, Musca Auras : nom, version 1.18.0, bouton « Open Musca Auras » et la ligne d'aide. Le
   bouton ferme le panneau et ouvre `/wa`.
8. [x] 🔴 Même chose en combat : pas d'erreur Lua, pas de `ADDON_ACTION_BLOCKED`. Attendu : `/wa` s'ouvre, le
   panneau Paramètres reste visible dessous (connu, à noter si gênant).

### 14.3 Guide
9. [x] `/wa tutorial` : fenêtre sombre, bande de titre avec le logo Musca à gauche du titre, croix de fermeture
   propre, barre de défilement habillée, boutons d'import plats. Échap ferme la fenêtre.

### 14.4 Couleurs dans les options
10. [x] `/wa` : arbre d'auras, boutons, champs, menus déroulants, couleurs des avertissements de triggers secrets et
    de l'onglet Information aux tokens de la charte. Aucun texte jaune ou bleu vif d'origine WeakAuras.
11. [x] Groupe dynamique et groupe : les vignettes d'axes suivent les couleurs de la charte.
12. [x] `/wa pstart`, 10 s, `/wa pstop`, `/wa pprint` : fenêtre de profilage aux couleurs de la charte, barres
    alternées lisibles, ligne « Time in Musca Auras: … ».

### 14.5 Compatibilité gardée
13. [x] 🔴 Auras existantes présentes après mise à jour (`WeakAurasSaved` intact).
14. [x] Lien d'aura dans le chat : envoyé et reçu par un autre client Musca ou WeakAuras, clic : import proposé.
15. [x] Export d'une aura : la chaîne commence par `!WA:2!` ; réimport sans erreur.
16. [x] `/wa cdm` sur une sauvegarde à reconfigurer : popup de rechargement qui nomme Musca Auras.

### 14.6 Langues
17. [x] Client en français (ou `GAME_LOCALE`), `/wa help` : les 16 lignes d'aide sont traduites, toutes disent
    `/wa`.
18. [x] Même chose dans une autre langue au choix (deDE, esES, koKR, zhCN…) : aide traduite, popup 1.18 en anglais
    (traduit seulement en frFR), pas de clé affichée brute.

## Étape 15 : tests de la 1.19, auras cliquables (2026-11-19, 60 min)

Auras de test Guerrier prêtes à importer : `Tests/Packs/Guerrier/PackTestGuerrier119.txt`. Le nom de chaque aura
commence par le numéro du test qu'elle sert (3, 4, 9, 12, 13, 14, 18, 19, 20, 21, 22, 24, 25, 27, 28, 29, 30, 31, 32, 34, 35, 36, 37, 40, 45). Les auras 29, 35
et 40 contiennent du code personnalisé.

Entrées du 2026-11-18 et du 2026-11-19 de `CHANGES.md`. Banc headless du 2026-11-19 : 136 scénarios, 0 échec.
Déjà testé en jeu le 2026-11-18 : clic gauche sort et clic droit retrait de buff sur une aura de Guerrier (Cri de
guerre), en combat et hors combat. Tout le reste est à faire ici. Erreurs Lua affichées (`/console scriptErrors 1`).
Un seul 🔴 en échec bloque la mise en production.

### 15.1 Mise à jour
1. [ ] 🔴 Connexion avec la sauvegarde 1.18.2 : aucune erreur Lua, toutes les auras présentes, pas de popup « Quoi de
   neuf » (il reste sur la 1.18).
2. [ ] Liste des addons : version 1.19.0 sur les cinq addons. `/wa`, bouton « Changelog » : entrée 1.19.0.

### 15.2 Click Action, hors combat
Aura Icon neuve, élément « Click Action » ajouté dans l'onglet Display.
3. [ ] 🔴 Clic gauche « sort » : le sort part. Clic droit « retirer un buff » : le buff part. Clic milieu « macro »
   (`/say test`) : la macro s'exécute.
4. [ ] Action « objet » (potion ou pierre de foyer) : l'objet est utilisé. Action « cibler une unité » (`player`) :
   le joueur est ciblé.
5. [ ] Key : une touche libre déclenche l'action du clic gauche. Aura cachée ou déchargée : la touche retrouve son
   action du jeu.
6. [ ] Key déjà prise par le jeu, puis par une autre aura : l'avertissement s'affiche dans les options, dans les
   deux cas.
7. [ ] Fenêtre `/wa` ouverte : le clic sur l'aura ne lance rien. Fenêtre fermée : il relance.
8. [ ] Aura déplacée et redimensionnée hors combat : la zone cliquable suit (moins d'une seconde).
9. [ ] Même élément sur Progress Bar, Text, Texture, Progress Texture et Empty : le clic marche sur chacun.
10. [ ] Élément retiré, puis type de région changé (Icon vers Text) : plus de zone cliquable fantôme, pas d'erreur.

### 15.3 Click Action, en combat
11. [ ] 🔴 Mode « Aura visible when combat starts » : aura visible à l'entrée en combat, clic et touche marchent tout
    le combat, aucun `ADDON_ACTION_BLOCKED`.
12. [ ] 🔴 Mode « When the aura shows, and the whole combat » sur un buff manquant : l'aura apparaît en combat, le
    clic à sa place relance le buff. Si l'aura n'apparaît pas en combat, c'est le trigger d'aura qui est en cause,
    pas le Click Action : le noter à part.
13. [ ] Mode « Always, while the aura is loaded » : le clic marche même aura cachée, en combat et hors combat
    (aura du pack : cachée tant que Bloodrage est prêt).
14. [ ] Mode « Macro Condition » `[combat,mod:shift] show; hide` : cliquable seulement en combat avec Maj. Le champ
    Key n'est pas proposé.
15. [ ] 🔴 Options modifiées en combat (action, touche, mode) : pas d'erreur, pas de `ADDON_ACTION_BLOCKED`, le
    changement s'applique à la sortie du combat.
16. [ ] Aura dans un groupe dynamique : en combat la zone reste à sa place d'entrée en combat, elle se recale à la
    sortie.
17. [ ] 🔴 `/reload` en combat avec une aura cliquable chargée : pas d'erreur, le clic revient au plus tard à la
    sortie du combat.

### 15.4 Aura (Modern)
18. [ ] Son « On Stack Increase » : joué quand une charge s'ajoute, pas à l'application ni au rafraîchissement.
19. [ ] Mode « New Aura(s) » avec « Display Time (seconds) » à 3 : l'aura s'affiche 3 s à chaque nouveau buff, puis
    se cache.
20. [ ] Filtres d'unité sur un groupe : classe, « ignore self », hors de portée. Chaque filtre retire les bonnes
    unités.
21. [ ] Type d'affichage Texture : la texture s'affiche et se cache avec l'aura suivie.
22. [ ] 🔴 Aura (Modern) chargée en combat (changement de cible ou de forme) : elle s'affiche tout de suite, sans
    erreur. Aura du pack : en combat, `/run WeakAuras.SetLoadSwitch("combat", true)`.
23. [ ] 🔴 Aperçu d'une Aura (Modern) ouvert dans `/wa`, entrée en combat : pas d'erreur, l'aperçu se cache au plus
    tard à la sortie du combat.
24. [ ] Entrée en combat avec un buff suivi actif : pas de faux « manquant » affiché au début du combat.
25. [ ] Aura (Modern) ancrée à une barre de nom ennemie : elle se place sur la barre de vie.
26. [ ] `/wa modern` : liste des auras à trigger Aura (Modern). `/wa modern <aura>` : ce qu'elle suit maintenant.

### 15.5 Load Switch et Spell Set
27. [ ] Aura avec l'option de chargement « Load Switch » nommée `test` : cachée. `/run
    WeakAuras.SetLoadSwitch("test", true)` : elle se charge. Avec `false` : elle se décharge.
28. [ ] Aura (Modern) avec le « Spell Set » `test` : `/run WeakAuras.SetAuraSpellSet("test", { spellIDs = { <id d'un
    buff actif> } })` : le buff s'affiche à la frame suivante. Autre id : il disparaît. Aura du pack : Bloodrage
    inactif, car elle garde aussi son propre id 29131.
29. [ ] `WeakAuras.CreateAuraSlot(frame, { helpful = { ... }, unit = "player" })` depuis un code personnalisé : le
    slot se dessine sur le cadre.

### 15.6 Valeurs secrètes (donjon ou champ de bataille si possible)
30. [ ] 🔴 Aura ancrée à un cadre à géométrie secrète (barre de nom ou cadre de groupe en combat), en Icon, Text,
    Progress Texture, Stop Motion et Model : pas d'erreur, la taille configurée est utilisée.
31. [ ] Texte `%n` avec couleur de classe sur une unité à identité restreinte : nom affiché, coloré ou non, sans
    erreur. Aura du pack : texte `n=[%n] unit=[%unit]`, les deux au format Unit. `%n` reste vide hors groupe
    (le format Unit attend une unité), `%unit` porte le nom et la couleur.
32. [ ] 🔴 Trigger Crowd Controlled, être contrôlé en combat : pas d'erreur. Avec « Specific Type » : l'aura reste
    cachée (affichée si Inverse).
33. [ ] 🔴 Message ou lien d'aura reçu dans le chat en combat de groupe : pas d'erreur dans le filtre de chat.
34. [ ] Texte `%p` avec « Hide GCD Text » et trigger de GCD en combat : pas d'erreur (hâte secrète).
35. [ ] Code personnalisé qui lit une valeur secrète : avertissement sur l'aura dans `/wa`, pas d'erreur Lua brute.

### 15.7 Vie et absorption
36. [ ] Trigger Health avec « Show Absorb » sur une Progress Bar, bouclier actif (Mot de pouvoir : Bouclier) :
    l'absorption se dessine après le remplissage de vie, hors combat et en combat.
37. [ ] Même trigger sur une Progress Texture en combat : l'overlay reste caché, pas d'erreur.

### 15.8 Import, Cooldown Manager, commandes
38. [ ] Import d'une aura ForeverAuras qui utilise Load Flag, Spell List, Aura(s) Gained ou On Stack Gain : importée,
    réglages retrouvés sous Load Switch, Spell Set, New Aura(s) et On Stack Increase.
39. [ ] Fenêtre d'import d'une aura avec Click Action en macro : la macro est listée avec le code personnalisé.
40. [ ] Aura importée dont le code appelle `GetItemInfo`, `GetItemCount` ou `IsAddOnLoaded` : pas d'erreur.
41. [ ] Pack de classe installé avec EllesmereUICooldownManager chargé : le Cooldown Manager n'est pas modifié.
42. [ ] `/wa cdm <aura>` sur une aura à trigger Cooldown Manager : ce qu'elle suit s'affiche dans le chat.
43. [ ] `/wa pstart`, 10 s de combat, `/wa pstop`, puis `/wa paura <aura>` : coût de l'aura. `/wa pslow` : frames
    lentes signalées, la même commande arrête. `/wa loadcost` hors combat : durée et mémoire d'un scan.
44. [ ] Changement de spécialisation ou d'équipement en rafale avec un trigger Cooldown Manager : pas de gel.
45. [ ] Chargement « taille d'instance » : aura chargée dans un donjon Forever, déchargée dehors. Trigger de boss :
    la liste contient les boss des donjons Forever.

### 15.9 Non-régression
46. [ ] 🔴 Étape 2 (combat de base) rejouée sur un mob : aucune erreur.
47. [ ] 🔴 Dix minutes en donjon ou en groupe avec les auras habituelles : aucune erreur Lua, aucun
    `ADDON_ACTION_BLOCKED`.
48. [ ] Aura supprimée puis restaurée depuis l'archive : elle revient avec son groupe et l'ordre des enfants.
49. [ ] Export d'une aura avec Click Action, suppression, réimport : actions, touche et mode conservés.

## Étape 16 : tests de la 1.20, accueil et commandes (2026-11-21, 30 min) : OK le 2026-11-22

Entrée du 2026-11-21 de `CHANGES.md`. Banc headless du 2026-11-21 : 137 scénarios, 0 échec. Rien n'est testé en
jeu. Erreurs Lua affichées (`/console scriptErrors 1`). Un seul 🔴 en échec bloque la mise en production.

### 16.1 Accueil
Compte neuf : quitter le jeu, retirer `WeakAuras.lua` des SavedVariables, relancer.
1. [ ] 🔴 Premier login : fenêtre d'accueil courte, nom de la classe lisible, quatre boutons sur une ligne (Install
   the full HUD, Choose blocks, Guide, Later), aucun texte coupé. Aucune erreur Lua.
2. [ ] Échap : la fenêtre se ferme. `/reload` : elle revient.
3. [ ] 🔴 « Install the full HUD » : le HUD de la classe s'installe. `/reload` : ni accueil, ni « Quoi de neuf », ni
   notice des packs, ni offre de HUD.
4. [ ] `/wa welcome`, puis « Choose blocks » : `/wa` s'ouvre sur la page Packs.
5. [ ] `/reload`, `/wa welcome` avant d'ouvrir `/wa`, puis « Choose blocks » en combat : ligne « Options will
   finish loading after combat ends », aucune erreur, aucun `ADDON_ACTION_BLOCKED`. Fin du combat : `/wa` s'ouvre
   sur la page Packs.
5b. [ ] Pendant le chargement des auras (ligne « ... is still loading » du chat, juste après `/reload`), cliquer
   « Install the full HUD » : le login se termine, puis l'import s'ouvre. Même chose avec `/wa unlock` tapé
   pendant le chargement : le mode placement s'ouvre à la fin du login. `/wa` tapé deux fois pendant le
   chargement : ligne du chat, puis `/wa` s'ouvre une fois à la fin du login et reste ouvert.
5c. [ ] `/wa unlock`, `/wa welcome`, « Choose blocks » : le mode placement se ferme, `/wa` s'ouvre sur la page
   Packs.
5e. [ ] `/wa unlock`, `/wa welcome`, « Install the full HUD » : le mode placement se ferme, la fenêtre d'import
   est visible.
5f. [ ] `/wa` ouvert puis fermé, `/wa welcome`, « Choose blocks » en combat : fin du combat, `/wa` s'ouvre sur
   la page Packs.
5g. [ ] `/wa unlock`, puis `/wa demo` : le mode placement se ferme, `/wa` s'ouvre et la démo joue.
5h. [ ] `/run print(WeakAuras.Import({}))` : infobulle « This text holds no aura to import. », ligne « nil This
   text holds no aura to import. » dans le chat, aucune erreur Lua.
5d. [ ] Sauvegarde d'avant la 1.17, ou `classPackNoticeSeen` retiré des SavedVariables, avec un HUD installé :
   popup « class pack changed ». Échap, `/reload` :
   elle revient. « Later », `/reload` : elle ne revient plus.
6. [ ] `/wa welcome`, puis « Guide » : le guide s'ouvre, section « Other changes » avec la ligne Swing Timer.
7. [ ] Sauvegarde 1.19 avec le HUD d'une classe, login d'un personnage d'une autre classe : offre courte du HUD de
   cette classe, une seule fois. « Later » ferme la popup. Personnage dont le HUD est déjà installé : aucune
   offre.
8. [ ] Sauvegarde 1.19 sans le HUD de la classe, premier login en 1.20 : l'offre de HUD s'affiche (« Quoi de
   neuf » 1.18.0 déjà vu, il ne revient pas). Sauvegarde d'avant la 1.18 : « Quoi de neuf », puis l'offre à sa
   fermeture.
Libellés : la fiche cite l'anglais. Client français : « Installer le HUD complet », « Choisir les blocs »,
« Plus tard », « Ce texte ne contient aucune aura à importer. ».

### 16.2 Page Packs et liste vide
9. [ ] Page Packs : « Whole HUD (N auras) », chaque bloc et chaque pack utilitaire avec son nombre. Installer un
   bloc : le nombre d'auras créées est celui affiché.
10. [ ] 🔴 `/wa` sans aucune aura : ligne de texte et boutons Packs, Guide, Import au milieu de la liste. Chaque
    bouton ouvre sa page.
11. [ ] Créer une aura, importer une chaîne, puis `/wa undelete` après une suppression totale : l'encart disparaît à
    chaque fois. Supprimer la dernière aura : il revient.
12. [ ] Avec des auras, recherche sans résultat : l'encart ne s'affiche pas.

### 16.3 Commandes et mute
13. [ ] `/wa toggle` deux fois : les auras disparaissent puis reviennent. Fenêtre `/wa` ouverte : ligne dans le
    chat qui demande de la fermer, les auras ne changent pas. Même ligne sous `/wa unlock`.
14. [ ] 🔴 `/wa mute` : ligne dans le chat. Une aura à son (fichier), une à Sound Kit, une à Text-to-Speech et une
    Aura (Modern) à son, déclenchées hors combat puis en combat : aucun son. `/wa mute` : les sons reviennent, en
    combat aussi pour l'Aura (Modern), sinon une ligne du chat annonce le changement à la fin du combat.
14b. [ ] Aura à son long (fichier) en cours de lecture, `/wa mute` : le son se coupe aussitôt.
15. [ ] Mute actif, `/reload` : rappel dans le chat, toujours aucun son.
16. [ ] Case « Mute » de la barre d'outils de `/wa` : suit `/wa mute` dans les deux sens, infobulle au survol, la
    barre d'outils ne déborde pas.
17. [ ] `/wa help` : les lignes toggle, mute et welcome.

### 16.4 Non-régression
18. [ ] 🔴 Étape 2 (combat de base) rejouée sur un mob : aucune erreur.

## Étape 17 : tests de la 1.21, fiabilité et diagnostic (2026-11-23, 30 min)

Entrée du 2026-11-23 de `CHANGES.md`. Banc headless du 2026-11-23 : 137 scénarios, 0 échec. Rien n'est testé en
jeu. Erreurs Lua affichées (`/console scriptErrors 1`). Un seul 🔴 en échec bloque la mise en production.

### 17.1 Safe mode
1. [ ] 🔴 `/wa safemode` : l'interface se recharge, aucune aura ne s'affiche, ligne « Safe mode: ... » dans le chat,
   aucune erreur Lua, y compris avec une aura à code personnalisé.
2. [ ] `/wa` s'ouvre, une aura se modifie et se supprime sans erreur.
3. [ ] 🔴 `/wa safemode` à nouveau : rechargement, les auras reviennent et leur code tourne. Même chose avec un
   simple `/reload` depuis le safe mode.

### 17.2 Médias et chargement
4. [ ] Importer une aura qui nomme une police ou une texture d'un addon absent (SharedMedia désactivé) : ligne dorée
   « Media missing from your addons... » avec le type et le nom ; l'aura s'affiche avec la police par défaut.
   Une aura aux médias du jeu : aucune ligne.
5. [ ] 🔴 Option de chargement « AddOn Loaded » à `Details` (ou un addon installé) : l'aura se charge ; nom d'un
   addon absent : elle ne se charge pas ; `Details, Absent` : elle ne se charge pas.
6. [ ] Addon chargé à la demande (`/run C_AddOns.LoadAddOn("Blizzard_...")`, dossier mis dans l'option) : l'aura se
   charge sans `/reload`.

### 17.3 Commandes
7. [ ] 🔴 `/wa report` hors combat : fenêtre titrée « Musca Auras Diagnostic Report », versions, nombre d'auras,
   addons chargés, auras à avertissement ; aucun nom de personnage, de royaume ni de guilde. Ctrl+A, Ctrl+C :
   le texte se colle.
8. [ ] `/wa pstart`, `/wa pstop`, `/wa pprint` après `/wa report` : titre « Musca Auras Profiling Report ».
9. [ ] `/wa report` et `/wa packcheck` en combat : ligne « Type this command again after combat. ».
10. [ ] 🔴 HUD de classe installé, `/wa packcheck` : ligne de bilan, puis les sorts non appris (talents non pris,
    rangs au-dessus du niveau). Sans aura de pack : « No class pack aura is installed. ».
11. [ ] `/wa help` : lignes safemode, report, packcheck, pcancel, pshow, ff.
Libellés : la fiche cite l'anglais. Client français : « Mode sans échec », « Rapport de diagnostic Musca Auras »,
« Retapez cette commande après le combat. ».

### 17.4 Non-régression
12. [ ] 🔴 Étape 2 (combat de base) rejouée sur un mob : aucune erreur.

## Étape 18 : tests de la 1.22, édition d'auras et design classique (2026-11-25, 35 min)

Entrée du 2026-11-25 de `CHANGES.md`. Banc headless du 2026-11-25 : 138 scénarios, 0 échec. Rien n'est testé en
jeu. Fiche détaillée : `TESTS-1.22.md`. Un seul 🔴 en échec bloque la mise en production.

### 18.1 Édition d'auras
1. [ ] 🔴 « Trigger Name » rempli sur le trigger 2 : le titre du trigger et les conditions montrent le nom ; champ
   vidé, « Trigger 2 » revient.
2. [ ] 🔴 Option custom avec « Visible If » sur un Toggle : en mode utilisateur, elle n'apparaît que si la case est
   cochée. Option cible supprimée : l'option reste visible, aucune erreur.

### 18.2 Ancrage par Alt
3. [ ] 🔴 `/wa` : aura lâchée contre le bord d'une autre, Alt tenu : elle est ancrée et suit l'autre. Sans Alt :
   alignement seul.
4. [ ] `/wa unlock` : même chose, Alt pressé pendant le glissement.

### 18.3 Design classique
5. [ ] 🔴 `/wa design`, `/reload` : options en or et noir, polices du jeu, logo WeakAuras, case « Classic design » cochée ;
   les auras ne changent pas. `/wa design` puis `/reload` : retour au design Musca.

### 18.4 Non-régression
6. [ ] 🔴 Étape 2 (combat de base) rejouée sur un mob : aucune erreur.

## Étape 19 : tests de la 1.23, sauvegardes (2026-11-28, 25 min)

Entrée du 2026-11-28 (1.23.0) de `CHANGES.md`. Banc headless du 2026-11-28 : 140 scénarios, 0 échec. Rien n'est
testé en jeu. Fiche détaillée : `TESTS-1.23.md`. Un seul 🔴 en échec bloque la mise en production.

### 19.1 Page Backups
1. [ ] 🔴 `/wa`, bouton « Backups » de la barre du haut : copies quotidiennes (date, nombre d'auras) et auras
   supprimées (nom, date). Barre du haut entière visible à la largeur minimale.
2. [ ] 🔴 Clic sur une aura supprimée : la fenêtre d'import s'ouvre sur elle. Clic sur une copie : confirmation, puis
   rechargement de l'UI avec les auras de la copie.
3. [ ] Confirmation d'une copie acceptée en combat : « The copy can't be restored in combat. Try again after the
   fight. », pas de rechargement.

### 19.2 Revenir à la version importée
4. [ ] 🔴 Groupe importé puis modifié, clic droit, « Revert to imported version », accepter : la version importée
   revient, nom et tags gardés. Bouton annuler de `/wa` : les modifications reviennent.
5. [ ] Aura jamais importée : pas d'entrée dans le menu.

### 19.3 Non-régression
6. [ ] 🔴 Étape 2 (combat de base) rejouée sur un mob : aucune erreur.

---

# 4. Résultats reçus et prompt de fin

## Profilage reçu (`/wa pprint`, démoniste, auras du pack Forever)

```
Total time: 39092.01ms ()
Time inside WA: 27.32ms (0.88ms)
Time spent inside WA: 0.07%

Auras:
Pre-pull checklist (Forever) 1.38ms, 64.82% (0.19ms)
Immolate timer (Forever) 0.57ms, 26.87% (0.28ms)
Low: Soul Shards 0.09ms, 4.35% (0.09ms)
Missing: Demon Skin / Armor 0.08ms, 3.95% (0.02ms)

Systems (les 5 plus chers):
bufftrigger2 - OnUpdate 21.35ms, 78.16% (0.03ms)
load 2.36ms, 8.64% (0.88ms)
dynamicgroup 1.38ms, 5.06% (0.19ms)
generictrigger UNIT_SPELLCAST_SUCCEEDED player 0.53ms, 1.95% (0.30ms)
generictrigger PLAYER_TARGET_DIED 0.14ms, 0.52% (0.14ms)
```

Lecture : 0,07 % du temps dans l'addon, pas de problème de performance. `bufftrigger2 - OnUpdate` fait l'essentiel du
temps de l'addon (21 ms sur 39 s).

## Prompt à donner à Claude à la fin

Copie ce bloc, remplis les résultats, colle le tout dans une nouvelle conversation dans ce dossier :

```
Voici les résultats des tests en jeu de Musca Auras, dans l'ordre de SUIVI-BUGS-ET-TESTS.md.
Lis SUIVI-BUGS-ET-TESTS.md et CHANGES.md pour le contexte.

Étape 1 (valeurs encore à noter) :
1.6 = ...   1.8 = ...   1.12 = ...  1.13 = ...  1.14 = ...

Étape 6.5 (lien Cooldown Manager, lignes affichées) :
hors combat = ...
en combat = ...
commande 4 = ...

Étape 10 (1.9 et 1.10 pendant un boss) = ...
Étape 10 (profilage boss, /wa pprint, 3 lignes les plus chères) :
- ...

Étape 12 (valeurs) :
12.1 = ...   12.2 = ...   12.3 = ...   12.4 (délai) = ...

Tests KO (numéro d'étape, ce que j'ai fait, ce que j'ai vu, erreur BugSack complète) :
- ...

Tests non faits :
- ...

Ce que je veux :
1. Corrige les tests KO et les bugs de la section 1, du plus grave au moins grave (🔴 d'abord), sans rien ajouter
   d'autre.
2. Si 1.9 et 1.10 sont true pendant un boss, code le trigger natif « Encounter Timeline » de la phase E, sinon ferme
   la phase E.
2b. Si l'étape 6.5 montre en combat un ID d'instance lisible, relie les auras secrètes du trigger Aura aux entrées du
    Cooldown Manager pour les reconnaître par ID de sort, avec une aide hors combat qui range les buffs voulus dans
    Tracked Buffs. Sinon, note la limite dans TUTORIAL.md.
2c. Pour chaque constat de l'audit (section 2) que l'étape 12 confirme, corrige-le ; sinon, note-le comme écarté.
3. Utilise wow-api pour toute API non vérifiée et relecteur avant de dire terminé.
4. Mets à jour CHANGES.md et coche dans SUIVI-BUGS-ET-TESTS.md ce qui est corrigé.
5. Donne-moi à la fin la liste des tests à refaire en jeu.
```
