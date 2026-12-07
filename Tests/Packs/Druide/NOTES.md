# Pack Druide (Musca) - notes

Source des IDs : `Classes/Druid.md` (DB2 1.60.1.70245). Préfixe d'uid `mcDruiV1`. Fichier généré : `PackDruide.txt` (encode de `PackDruide.lua`).

## Contenu
- Rotation : Bash, Growl (forme ours), Swiftmend (mana).
- Cooldowns : Cower, Dash (félin) ; Enrage, Frenzied Regeneration, Challenging Roar, Feral Charge (ours) ; Hurricane, Nature's Swiftness, Innervate, Rebirth, Barkskin, Tranquility, Wild Growth 408120 (talent), Nature's Grasp 16689 (lanceur).
- Procs : Maul (action en file, ours).
- Buffs : Clearcasting, Nature's Grace, Enrage, Frenzied Regeneration, Barkskin, Innervate, Nature's Swiftness, Dash, Nature's Grasp (6 rangs), Prowl (5215, 6783, 9913 ; félin), Rejuvenation, Regrowth. Les six premiers doublons de nom avec un cooldown portent le suffixe « (actif) ».
- Debuffs cible : Moonfire, Insect Swarm, Rake, Rip, Pounce (saignement), Lacerate (414644, 1235826, 1235827 ; stacks, ours), Faerie Fire, Demoralizing Roar, Entangling Roots, Hibernate.
- Barres : Énergie et Points de combo (félin), Rage (ours), Mana (toutes formes), règle des 5 s (Wrath, Starfire, Moonfire, Insect Swarm, Healing Touch, Regrowth, Rejuvenation).
- Rappels : Mark of the Wild, Thorns, Moonkin Form (24858, si le talent est appris, formes à mana seulement : reste visible en forme normale, voyage et aquatique), MANA BAS. Pas de rappel Omen of Clarity : passif dans Forever, sans buff (retour joueur, 2026-12-06) ; son proc Clearcasting reste suivi.

## IDs à confirmer en jeu
- Auras de HoT, DoT et buffs : seul l'ID du sort lancé est connu, pas l'aura (Rejuvenation, Regrowth, Moonfire, Insect Swarm, Rake, Rip, Faerie Fire, Demoralizing Roar, Entangling Roots, Hibernate, Mark of the Wild, Thorns, Enrage, Frenzied Regeneration, Barkskin, Innervate, Nature's Swiftness, Dash).
- Lacerate, Prowl, Nature's Grasp : auras confirmées dans le DB2 70532 (Lacerate 414644, 1235826, 1235827 ; Prowl 5215, 6783, 9913 ; Nature's Grasp, Entangling Roots déclenché 19970 et suivants) ; stacks de Lacerate peut être secret en combat.
- Wild Growth 408120 : talent SoD du DB2 (rang 1), à confirmer appris sur Forever.
- Pounce : 9007, 9824, 9826 (Pounce Bleed, auras confirmées dans le DB2 70532 ; étourdissement 9005, 9823, 9827).
- Clearcasting 16870 et Nature's Grace 16886 : déclenchés par les talents 16864 et 16880 dans le DB2.
- Omen of Clarity (16864) : présent en jeu comme passif (retour joueur du 2026-12-06 : le rappel s'affichait, donc le sort est connu), sans buff. Conditionne le chargement de Clearcasting.
- Feral Charge : sort 1238122 (talent Farouche), aura d'immobilisation 19675 non utilisée.
- Entangling Roots cible : l'aura peut avoir un autre ID (Nature's Grasp déclenche 19970 à 19975).

## Sorts écartés
- Tiger's Fury : absent en jeu sur Forever (5217 et 417045 jamais appris).
- Faerie Fire (Feral) : absent du DB2.
- Starfall, Force of Nature : absents du fichier.
- Pounce et Ravage (recharge nulle), Swipe, Moonfire (pas de recharge), Claw, Shred, Ferocious Bite : pas de recharge, non suivis en cooldown.
- Compteur de powershift : volontairement non fait.

## Écarts Quazii écartés
- Mangle, Starsurge, Sunfire, Savage Roar, Skull Bash, Survival Instincts, Lifebloom, Berserk, Éclipse : absents de Classes/Druid.md ou IDs non départagés.
- Faerie Fire manquant sur la cible : trigger que le générateur ne gère pas.
- Mini-barre de mana en félin : la barre de mana Musca est déjà visible dans toutes les formes.

## À tester en jeu
- Lacerate (stacks en ours), Prowl (félin), Nature's Grasp (buff et recharge), rappel Moonkin Form avec le talent.
- Filtre de forme par type de puissance primaire : énergie = félin, rage = ours, mana = lanceur, Moonkin, Restauration. Vérifier qu'une icône n'apparaît que dans sa forme, y compris en combat (puissance secrète).
- Maul : déclencheur « Queued Action » (prochaine attaque), visible seulement en ours.
- Barre de mana visible en forme de félin et d'ours (déclencheur sans filtre de forme).
- Barre de points de combo en félin hors combat et en combat.
- Règle des 5 s : se relance sur les lancers listés.

## Pack 1.11.0 (2026-10-18), à tester en jeu
- Barre de mana rouge sous 30 % par une condition sur le pourcentage secret, en combat aussi ; plus de copie rouge superposée (la variante ForeverAuras la garde).
- Texte « Not in melee range » (Claw 1082 en félin, Maul 6807 en ours) : chargé en combat, caché à portée, affiché hors de portée (condition `spellInRange` sur l'alpha). Absent de la variante ForeverAuras.

## Pack 1.12.0 (2026-10-18), à tester en jeu
- Dash (félin), Enrage et Frenzied Regeneration (ours) : une seule icône, le buff puis la recharge, limitée à la forme (expression `(1 or 2) and 3` : le trigger 1 du joueur est toujours vrai, la forme décide seule ; repli sur le trigger 2). Les icônes « (active) » de ces trois sorts sont retirées ; la variante ForeverAuras les garde. À la mise à jour du pack, la case « Remove Obsolete Auras » (cochée par défaut) les supprime.

## Comparaison avec les packs Fojji (2026-10-26), à tester en jeu
- Buffs sur le joueur : plus de filtre « lancé par le joueur », un buff reçu d'un autre joueur s'affiche.
- Nouvelle icône Defensives (toutes classes, reprise des packs Fojji, GPL-2) : Blessing of Protection, Freedom, Sacrifice, Power Word: Shield, Pain Suppression et potions défensives, de tout lanceur.
- Gift of the Wild (21849, 21850) compte pour le rappel Mark of the Wild. Rappel Thorns : alerte d'expiration à 60 s.
- Feral Charge (Cat) 414924 et Berserk 417141 (actif ou recharge) ajoutés ; Eclipse 408255 (cumuls), IDs Fojji ; Feral Charge (Cat) 414924 présent dans le DB2 70245.
- Rejuvenation et Regrowth aussi sur la cible.
- Debuffs cible ajoutés : Bash, étourdissement de Pounce, immobilisation de Feral Charge 19675, Entangling Roots de Nature's Grasp (19970 à 19975).

## Pack 1.15.0 (2026-10-29), à tester en jeu
- Barkskin 22812 actif dans l'icône Defensives ; icône « Barkskin (active) » retirée, la recharge reste.
