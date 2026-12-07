# Tests en jeu à faire, toutes versions (état du 2026-12-06)

Assemblé depuis `TESTS-1.23.md`, `TESTS-1.22.md`, `TESTS-1.21.md` et les cases non cochées de
`SUIVI-BUGS-ET-TESTS.md`. Les résultats se notent dans ces fichiers sources. Un seul 🔴 en échec bloque la mise en
production. Noter pour chaque échec : la ligne du test, ce qui s'affiche, et le texte de l'erreur Lua.

Ordre conseillé : 1.23 (version à sortir), puis 1.22, 1.21, puis l'arriéré.
Étapes déjà validées, non reprises : 1, 2, 3, 5, 6, 8, 9, 14 (1.18), 16 (1.20).

## Correctifs du 2026-12-06 (retours joueurs)

Entrée du même jour de `CHANGES.md`. Banc headless : 140 scénarios, 0 échec.

1. [ ] Mage, barre de lancer du pack, « Overlay Latency » activé : Conjure Water hors combat, la zone de latence
   s'affiche en bout de barre. Arcane Missiles (canalisé) : toujours affichée. Même test sur une barre en sens
   inverse (HORIZONTAL_INVERSE) puis verticale : zone en miroir, au bon bout.
2. [ ] Druide avec Omen of Clarity, pack réimporté : aucun rappel « Omen of Clarity » ; Clearcasting s'affiche au
   proc.
3. [ ] Mage, pack réimporté : icône Arcane Wrath avec sa recharge de 6 s, plus d'icône Arcane Blast, segments
   Arcane Blast inchangés. Popup « Update HUD » proposé à la première connexion.

## 1.23.0 : sauvegardes

Version 1.23.0 du 2026-11-28, entrée du même jour de `CHANGES.md`. Banc headless : 140 scénarios, 0 échec. Rien
n'est testé en jeu. Reprend l'étape 19 de `SUIVI-BUGS-ET-TESTS.md`.

Un seul 🔴 en échec bloque la mise en production. Noter pour chaque échec : la ligne du test, ce qui s'affiche, et
le texte de l'erreur Lua s'il y en a une.

Durée : 20 à 30 min. Les libellés cités sont en anglais ; client français entre parenthèses.

### 0. Préparation

1. [ ] Copier l'addon dans `Interface\AddOns\` (copie, pas de lien), lancer le jeu. WeakAurasArchive activé.
2. [ ] `/console scriptErrors 1`, puis `/reload`.
3. [ ] Avoir sous la main :
   - une chaîne d'import d'un groupe de deux auras ou plus ;
   - une aura de test à supprimer ;
   - un mob pour entrer en combat.

### 1. Page « Backups » (« Sauvegardes »)

1. [ ] 🔴 `/wa` : bouton à l'icône de flèche circulaire dans la barre du haut, après Aura Set, avant Mute. Infobulle
   « Backups » et sa phrase. Barre du haut entière visible à la largeur minimale de la fenêtre, dans les deux designs.
2. [ ] 🔴 Clic : page avec deux sections, « Daily copies » (« Copies quotidiennes ») et « Deleted Auras » (« Auras
   supprimées »). Chaque copie montre sa date et son nombre d'auras (« 1 aura » au singulier).
3. [ ] Personnage neuf ou SavedVariables vides : « No daily copy of your auras yet... ». Aucune aura supprimée :
   « No aura deleted in the last 30 days. ».
4. [ ] Supprimer l'aura de test, rouvrir la page : elle apparaît dans « Deleted Auras » avec « Deleted on <date> ».
5. [ ] 🔴 Clic sur l'aura supprimée : la fenêtre d'import s'ouvre sur elle, comme `/wa undelete`. Importer : l'aura
   revient avec ses tags.
6. [ ] 🔴 Clic sur une copie : confirmation avec la date et le nombre d'auras. Annuler : rien ne change. Accepter :
   l'interface se recharge et les auras sont celles de la copie.
7. [ ] Ouvrir la confirmation d'une copie, entrer en combat (la fenêtre `/wa` se ferme, la confirmation peut rester),
   accepter : ligne « The copy can't be restored in combat. Try again after the fight. », pas de rechargement.
8. [ ] WeakAurasArchive désactivé dans la liste des addons, `/reload` : la page montre la raison dans les deux
   sections, aucune erreur Lua.

### 2. « Revert to imported version » (« Revenir à la version importée »)

1. [ ] 🔴 Importer le groupe. Clic droit sur le groupe dans `/wa` : entrée « Revert to imported version » après
   « Export debug table... ». Clic droit sur une aura créée à la main, jamais importée : pas d'entrée.
2. [ ] 🔴 Changer la taille d'une aura du groupe et le sort de son trigger. Clic droit sur le groupe, l'entrée :
   confirmation avec le nom du groupe. Accepter : les deux auras reprennent la version importée ; nom, groupe et
   tags gardés ; vignettes à jour.
3. [ ] 🔴 Bouton annuler de la fenêtre `/wa` : les modifications reviennent. Rétablir : la version importée revient.
4. [ ] Revert sur une seule aura du groupe (clic droit sur elle) : seule elle change.
5. [ ] Revert sur une aura non sélectionnée dans la liste : l'annulation marche aussi.
6. [ ] Ajouter au groupe une aura créée à la main, puis revert du groupe : ligne « Kept as they are, without a
   readable imported version: <nom> » ; cette aura ne change pas.
7. [ ] Mettre à jour le groupe par un nouvel import : le revert ramène cette nouvelle version.
8. [ ] Aucune marque « modifiée » n'apparaît sur les auras.
9. [ ] Ouvrir la confirmation du revert, entrer en combat (la fenêtre `/wa` se ferme), accepter : ligne « The aura
   can't be reverted in combat or with the /wa window closed. », l'aura ne change pas.
10. [ ] Aura à code custom qui garde des données (`aura_env.saved`) : après le revert, ses données sont toujours là.

### 3. Non-régression

1. [ ] 🔴 Étape 2 de `SUIVI-BUGS-ET-TESTS.md` (combat de base) rejouée sur un mob : aucune erreur.
2. [ ] `/wa undelete` marche comme en 1.22.
3. [ ] Menu clic droit d'une aura : Copy settings, paste, Duplicate, Export, Delete inchangés.
4. [ ] 🔴 Engager un boss de donjon ou de raid (event `ENCOUNTER_START`), rester en combat au moins 5 s :
   aucune erreur « cannot be indexed with secret keys » (corrigée après le relevé BugGrabber du 2026-11-28).
5. [ ] Pendant ce même combat de boss, `/reload` : aucune erreur au chargement.

### Résultat

- Date du test :
- Client et build (`/dump GetBuildInfo()`) :
- Classe et niveau :
- Design testé (Musca, classique, les deux) :
- Échecs (numéro, constat, erreur Lua) :

## 1.22 : édition d'auras et design classique

Version 1.22.0 du 2026-11-25, entrée du même jour de `CHANGES.md`. Banc headless : 138 scénarios, 0 échec. Rien
n'est testé en jeu. Reprend l'étape 18 de `SUIVI-BUGS-ET-TESTS.md`.

Un seul 🔴 en échec bloque la mise en production. Noter pour chaque échec : la ligne du test, ce qui s'affiche, et
le texte de l'erreur Lua s'il y en a une.

Durée : 30 à 40 min. Les libellés cités sont en anglais ; client français entre parenthèses.

### 0. Préparation

1. [ ] Copier l'addon dans `Interface\AddOns\` (copie, pas de lien), lancer le jeu.
2. [ ] `/console scriptErrors 1`, puis `/reload`.
3. [ ] Avoir sous la main :
   - une aura à deux triggers avec une condition sur le trigger 2 ;
   - deux auras simples (icônes) visibles, non groupées ;
   - une aura importée de WeakAuras qui a des options custom, si possible.

### 1. Nom de trigger

1. [ ] Onglet **Trigger** de l'aura à deux triggers : champ « Trigger Name » (« Nom du déclencheur ») dans l'en-tête
   du trigger, avec une infobulle.
2. [ ] 🔴 Taper « Interrupt » dans le trigger 2 : le titre du trigger devient « Interrupt ». Onglet **Conditions** :
   « If Interrupt » à la place de « If Trigger 2 ». La liste des propriétés de condition montre « Interrupt ».
3. [ ] Onglet **Display**, source de l'icône : « Interrupt » à la place de « Trigger 2 ». Onglet **Trigger**, liste
   « Dynamic information » : « Dynamic information from Interrupt ».
4. [ ] Vider le champ, ou n'y mettre que des espaces : « Trigger 2 » revient partout.
5. [ ] `/reload` : le nom est gardé. Exporter l'aura puis la réimporter : le nom est gardé.

### 2. Options custom conditionnelles « Visible If »

Dans `/wa`, onglet **Custom Options** d'une aura, bouton du mode auteur.

1. [ ] Ajouter une option Toggle « Show text » et une option Input « Text ». Sur « Text », liste « Visible If »
   (« Visible si ») : « Always » (« Toujours ») et « Show text ».
2. [ ] 🔴 Choisir « Show text », valeur « True » (« Vrai »). Quitter le mode auteur : « Text » n'apparaît que si
   « Show text » est coché. Cocher et décocher : l'option apparaît et disparaît.
3. [ ] Avec une option Select comme cible : la liste des valeurs reprend ses choix. Avec une option Number comme
   cible : un champ texte demande la valeur.
4. [ ] Un groupe d'options avec une règle : tout son contenu disparaît avec lui.
5. [ ] 🔴 Supprimer l'option cible « Show text » : « Text » reste visible en mode utilisateur, aucune erreur Lua.
6. [ ] Remettre « Always » : l'option est toujours visible.
7. [ ] Exporter l'aura et l'importer dans WeakAuras (ou une version antérieure de Musca) si disponible : l'option
   reste visible, aucune erreur.

### 3. Ancrage en calant une aura sur une autre (Alt)

1. [ ] 🔴 `/wa`, sélectionner l'aura A. La glisser contre le bord droit de l'aura B jusqu'au trait d'alignement,
   tenir Alt, lâcher : A est ancrée à B (onglet **Display**, « Anchored To » : B). A n'a pas bougé à l'écran.
2. [ ] 🔴 Déplacer B : A suit.
3. [ ] Même chose sous B (bord bas) : ancrage en dessous.
4. [ ] Lâcher sans Alt : alignement seul, pas d'ancrage.
5. [ ] Lâcher avec Alt loin de tout bord, ou sur deux bords alignés côte à côte (même bord droit) : pas d'ancrage.
6. [ ] Ancrer A à B, puis tenter d'ancrer B à A : pas de boucle, aucune erreur.
   Lien refusé (l'autre aura n'a pas de position à l'écran) : ligne « The aura was not linked… » dans le chat.
7. [ ] 🔴 `/wa unlock` : glisser la boîte de A contre la boîte de B, presser Alt pendant le glissement (pas avant le
   clic), lâcher : A est ancrée à B. Alt tenu dès le clic : le comportement d'avant (pas de nouvel ancrage).
8. [ ] Redimensionner une aura avec Alt tenu : pas d'ancrage.

### 3 bis. Couleur des cadres en mode placement

Avoir un groupe avec deux auras, une aura ancrée à une autre (test 3), une aura seule.

1. [ ] 🔴 `/wa unlock` : quatre pastilles dans la barre, « Group », « In group », « Anchored », « Alone »
   (« Groupe », « Dans un groupe », « Ancrée », « Seule »). Survol : infobulle. Aucune erreur Lua.
2. [ ] 🔴 Clic sur « Group » : le sélecteur de couleur du jeu s'ouvre au-dessus de la barre. Choisir un rouge : le
   cadre de la boîte du groupe devient rouge pendant le choix, les autres boîtes ne changent pas.
3. [ ] Même chose pour les trois autres pastilles : chaque boîte prend la couleur de son rôle. Une aura ancrée dans
   un groupe prend la couleur « Anchored ».
4. [ ] Réduire l'opacité dans le sélecteur : le cadre devient transparent. « Annuler » : la couleur d'avant revient.
5. [ ] Clic droit sur une pastille : cadre par défaut.
6. [ ] Sélectionner une boîte colorée : le cadre de sélection garde la priorité. Le désélectionner : sa couleur revient.
7. [ ] « Save and quit », `/reload`, `/wa unlock` : couleurs gardées. Autre personnage : mêmes couleurs.
8. [ ] Mode Édition du jeu (Échap > Mode Édition) : les boîtes Musca ont les mêmes couleurs.
9. [ ] En design classique : mêmes pastilles, mêmes couleurs ; sans choix, boîtes sans cadre comme avant.
10. [ ] Rôle à couleur choisie : cadre de 2 px au lieu de 1, trait de 3 px de la couleur pleine à gauche du nom de
    chaque boîte, même avec l'opacité baissée. Clic droit sur la pastille : cadre de 1 px, trait retiré.

### 4. Design classique `/wa design`

1. [ ] 🔴 `/wa design` : ligne « Classic WeakAuras design chosen. Type /reload to apply it. » (« Design classique de
   WeakAuras choisi. Tapez /reload pour l'appliquer. »). Rien ne change avant `/reload`.
2. [ ] 🔴 `/reload`, `/wa` : même rendu qu'en 1.16. Cadre à portrait du jeu avec le logo WeakAuras, boutons
   et cases du jeu, recherche et onglets du jeu, barres de défilement du jeu, liste d'auras aux icônes du jeu. La case
   « Classic design » de la barre du haut est cochée.
   Vérifier aussi : la fenêtre se déplace par sa barre de titre ; réduire/agrandir marche ; glisser une aura dans un
   groupe montre le trait de dépôt ; `/wa unlock` montre les boîtes bleues ; le guide s'ouvre dans un cadre du jeu.
3. [ ] Parcourir les onglets Display, Trigger, Conditions, Custom Options, Load : texte lisible, aucune zone illisible.
4. [ ] Les auras à l'écran sont identiques à celles du design Musca.
5. [ ] Décocher « Classic design » : ligne « Musca design chosen. Type /reload to apply it. ». `/reload` : le design Musca
   revient.
6. [ ] Le réglage vaut pour tout le compte : se connecter avec un autre personnage, même design.
7. [ ] `/wa help` : ligne `/wa design`.
8. [ ] Rejouer les tests 1 à 3 en design classique : aucune erreur.

### 5. Non-régression

1. [ ] 🔴 Étape 2 de `SUIVI-BUGS-ET-TESTS.md` (combat de base) rejouée sur un mob : aucune erreur.
2. [ ] Aura importée de WeakAuras avec options custom : ses options s'affichent comme en 1.21.
3. [ ] `/wa unlock`, glisser une boîte avec Alt tenu dès le clic : même comportement qu'en 1.21.

### Résultat

- Date du test :
- Client et build (`/dump GetBuildInfo()`) :
- Classe et niveau :
- Design testé (Musca, classique, les deux) :
- Échecs (numéro, constat, erreur Lua) :

## 1.21 : fiabilité et diagnostic

Version 1.21.0 du 2026-11-23, entrée du même jour de `CHANGES.md`. Banc headless : 137 scénarios, 0 échec. Rien
n'est testé en jeu. Reprend l'étape 17 de `SUIVI-BUGS-ET-TESTS.md`.

Un seul 🔴 en échec bloque la mise en production. Noter pour chaque échec : la ligne du test, ce qui s'affiche, et
le texte de l'erreur Lua s'il y en a une.

Durée : 30 à 40 min. Les libellés cités sont en anglais ; client français entre parenthèses.

### 0. Préparation

1. [ ] Copier l'addon dans `Interface\AddOns\` (copie, pas de lien), lancer le jeu.
2. [ ] `/console scriptErrors 1`, puis `/reload`.
3. [ ] Avoir sous la main :
   - le HUD de la classe installé (`/wa welcome`, « Install the full HUD ») ;
   - une aura à code personnalisé, par exemple un déclencheur Custom qui fait `print("custom")` ;
   - une aura avec une animation de début (Slide ou Fade) ;
   - un mob à frapper pour les tests en combat.

### 1. Safe mode `/wa safemode`

1. [ ] 🔴 `/wa safemode` : l'interface se recharge. Aucune aura ne s'affiche. Ligne dans le chat « Safe mode: every
   aura is paused and no custom code runs... » (« Mode sans échec : ... »). Aucune erreur Lua, aucun
   « custom » dans le chat.
2. [ ] `/wa` s'ouvre. Modifier une aura, puis en supprimer une : aucune erreur.
3. [ ] 🔴 Fermer `/wa` : les auras restent invisibles, aucun « custom » dans le chat.
4. [ ] `/wa toggle` : la ligne du safe mode revient dans le chat, les auras restent invisibles.
5. [ ] `/wa unlock`, puis « Save and quit » : aucune erreur, les auras restent invisibles.
6. [ ] 🔴 `/wa safemode` à nouveau : rechargement sans ligne du safe mode. Les auras reviennent, le code
   personnalisé tourne (« custom » dans le chat), l'animation de début joue.
7. [ ] `/wa safemode`, puis `/reload` simple : le jeu redémarre en mode normal.
8. [ ] `/wa help` : la ligne `/wa safemode` est présente.

### 2. Médias manquants à l'import

1. [ ] Sans addon de médias (SharedMedia désactivé), importer une aura qui utilise une police ou une texture de
   barre d'un tel addon. Dans la vue d'import, ligne dorée « Media missing from your addons, replaced by the default
   one: » (« Médias absents de vos addons, remplacés par celui par défaut : ») suivie du type et du nom, par
   exemple « Font: Expressway ».
2. [ ] Importer l'aura : elle s'affiche avec la police ou la texture par défaut, sans erreur.
3. [ ] Importer une aura qui n'utilise que les médias du jeu : aucune ligne dorée.
4. [ ] Si possible, réactiver l'addon de médias, `/reload`, réimporter : aucune ligne dorée.

### 3. Option de chargement « AddOn Loaded »

Dans `/wa`, onglet **Load** d'une aura simple toujours visible, cocher « AddOn Loaded » (« AddOn chargé »).

1. [ ] Infobulle : nom de dossier de l'addon, plusieurs noms séparés par des virgules.
2. [ ] 🔴 Nom d'un addon installé et activé (nom du dossier dans `Interface\AddOns\`) : l'aura se charge.
3. [ ] 🔴 Nom d'un addon absent : l'aura ne se charge pas.
4. [ ] `<addon installé>, <addon absent>` : l'aura ne se charge pas. Deux addons installés : elle se charge.
5. [ ] Champ vide, case cochée : l'aura se charge, aucune erreur.
6. [ ] Addon chargé à la demande : mettre `Blizzard_TimeManager` (ou un autre addon Blizzard pas encore chargé)
   dans le champ, vérifier que l'aura n'est pas chargée, puis `/run C_AddOns.LoadAddOn("Blizzard_TimeManager")` :
   l'aura se charge sans `/reload`.

### 4. Rapport de diagnostic `/wa report`

1. [ ] 🔴 `/wa report` hors combat : fenêtre titrée « Musca Auras Diagnostic Report » (« Rapport de diagnostic
   Musca Auras »). Elle contient : version de Musca, version du client, build, interface, langue, classe et
   niveau, nombre d'auras, addons chargés avec leur version, auras à avertissement.
2. [ ] 🔴 Aucun nom de personnage, de royaume ni de guilde dans le texte.
3. [ ] Ctrl+A puis Ctrl+C dans la fenêtre : le texte se colle dans un éditeur, une ligne par information.
4. [ ] `/wa toggle` (auras en pause), puis `/wa report` : le nombre d'auras porte « paused ». En safe mode : « safe
   mode ».
5. [ ] `/wa pstart`, `/wa pstop`, `/wa pprint` après `/wa report` : titre « Musca Auras Profiling Report ».
   `/wa report` ensuite : le titre du rapport de diagnostic revient.
6. [ ] En combat, `/wa report` : ligne « Type this command again after combat. » (« Retapez cette commande après le
   combat. »), aucune fenêtre.
7. [ ] Sur GitHub, « New issue » : le modèle « Bug report » demande de coller le rapport.

### 5. Sorts de pack `/wa packcheck`

1. [ ] 🔴 HUD de classe installé, hors combat, `/wa packcheck` : ligne « Class pack check: N spell(s) checked, M not
   known. » (« Vérification du pack de classe : ... »), puis une ligne par sort non connu : nom de l'aura, ID du
   sort, nom du sort, « not learned » (« non appris »).
2. [ ] Chaque sort n'apparaît qu'une fois par aura.
3. [ ] Un sort appris à un rang supérieur au rang 1 n'apparaît pas.
4. [ ] Les sorts listés sont des talents non pris ou des sorts au-dessus du niveau du personnage. Dernière ligne :
   « A talent spell you have not taken, or a rank above your level, shows as not learned. ».
5. [ ] Tout appris (ou aucun sort manquant) : seulement la ligne de bilan, avec 0 non connu.
6. [ ] Personnage sans aura de pack (supprimer le HUD ou autre classe sans HUD) : « No class pack aura is installed. »
   (« Aucune aura de pack de classe n'est installée. »).
7. [ ] En combat : ligne « Type this command again after combat. », rien d'autre.

### 6. Aide et traductions

1. [ ] `/wa help` : lignes safemode, report, packcheck, pcancel, pshow, ff, aucune clé brute en anglais sur un
   client français.
2. [ ] Si un client allemand ou russe est disponible : les lignes de `/wa help` et le message du safe mode ne
   débordent pas et restent lisibles.

### 7. Non-régression

1. [ ] 🔴 Étape 2 de `SUIVI-BUGS-ET-TESTS.md` (combat de base) rejouée sur un mob : aucune erreur.
2. [ ] Auras à code personnalisé hors safe mode : elles tournent comme en 1.20.
3. [ ] Une aura à avertissement (par exemple une fonction supprimée dans son code) garde son avertissement dans
   `/wa`.

### 8. Packs et `/wa unlock` (ajouts du 2026-11-24)

- [ ] Connexion : la popup « Update <Classe> HUD » s'affiche sur un perso qui a le HUD. Mise à jour faite.
- [ ] Gnome prêtre : icônes Eureka!, Confounding Flash et Contingency Plan présentes (recharges).
- [ ] Gnome d'une autre classe : Eureka! présente (ID propre à la classe, trouvé par le nom).
- [ ] Non-gnome : aucune de ces trois icônes.
- [ ] Ready Flash : Eureka! flashe dans l'icône « Racials ».
- [ ] `/wa unlock` : aucune boîte ni aperçu pour les auras d'une autre classe ; une aura « en combat » a sa boîte.
- [ ] `/wa unlock` : Disable puis Enable sur une boîte, la boîte reste ; Disable puis Revert, la boîte reste.

### Résultat

- Date du test :
- Client et build (`/dump GetBuildInfo()`) :
- Classe et niveau :
- Échecs (numéro, constat, erreur Lua) :

## Arriéré de `SUIVI-BUGS-ET-TESTS.md` (1.15, 1.19 et tests d'octobre)

### Étape 4 : dissipation (10 min, un mob ou un joueur qui pose des débuffs)
- [ ] Bordure avec **Color by Dispel Type** sur une aura de débuff : magie bleue, malédiction violette, poison verte, maladie marron.
- [ ] Même test **en combat** : les couleurs restent justes. Si une couleur est fausse, note le type et la couleur vue (les ID de type sont supposés).
- [ ] Sous-élément **Dispel Type Icon** : hors combat, l'icône Blizzard du type ; en combat, un rond de la couleur du type.
- [ ] Une condition qui change la couleur de la bordure gagne toujours sur la couleur de dissipation.

### Étape 7 : 🔴 filtres natifs et auras secrètes (10 min)
- [ ] Trigger Aura sur `target`, Debuff, **Game Categories** (ex-Native Filter) seul, Is = Crowd Control.
- [ ] Hors combat : un contrôle posé s'affiche, avec son nom.
- [ ] En combat : un contrôle posé s'affiche sans nom, avec icône, durée et stacks dessinés par le jeu.
- [ ] Même aura avec **Clones** et deux contrôles : pas d'erreur, deux icônes.
- [ ] Is = Cast by Me or my Pet : seulement tes débuffs.
- [ ] Une aura sans filtre natif se comporte exactement comme avant.

### Étape 10 : donjon ou raid (si possible, 30 min)
- [ ] Un vrai combat de boss avec 5 à 10 auras chargées : pas d'erreur, pas de chute de FPS.
- [ ] `/wa pstart encounter`, fais le boss, `/wa pprint` : note les 3 lignes les plus chères.
- [ ] Refais les commandes 1.9 et 1.10 pendant le combat.

### Étape 11 : tests du 2026-10-05 (chaman 16, 30 min)

#### 11.3 Remaining Time avec une texture en plus
6. [ ] Même aura, ajoute un texte `%s` : sous le seuil, il suit les stacks (pas figé).

#### 11.4 Power « Show at or above the value instead »
9. [ ] (voleur, si possible) Swing Timer « Remaining <= 0.2 » + Power sans comparaison, Show only below 80 + Show at or above coché, All Triggers : « NOW » s'affiche en fin de swing avec 80 d'énergie ou plus.

#### 11.6 Include Pets (Aura Modern)
13. [ ] En groupe avec un chasseur ou un démoniste : Aura (Modern), unité Party, Include Pets = Pets only, un buff du familier : seul le familier est suivi.
14. [ ] Players and Pets : joueurs et familiers. Le familier invoqué après coup est pris en compte sans `/reload`.

#### 11.7 Jamais testés (anciennes versions)
15. [ ] **Charges de sort en combat** : Cooldown Progress (Spell) avec `%s`, sur un sort à charges.
19. [ ] **Ignore out of checking range** (Unit Characteristics, en groupe) : un membre hors de portée est ignoré.

### Étape 12 : tests issus de l'audit du 2026-10-08 (20 min)

#### 12.2 Absorbs (A1)
5. [ ] Avec un bouclier d'absorption sur toi (prêtre : Power Word: Shield, ou un objet) : refaire la commande 4, noter.
   Puis une aura texte, trigger Health sur player, Show Absorb coché, texte `%absorb` : le montant du bouclier s'affiche.
   Deux nombres corrects = les absorbs peuvent être ouverts sur Forever.

#### 12.3 Rôle et portée en groupe, en combat (A3)
6. [ ] En groupe, rôle choisi, **en combat** : `/dump issecretvalue(UnitGroupRolesAssigned("party1"))`. Noter.
7. [ ] Même chose avec `/dump issecretvalue((UnitInRange("party1")))`. Noter.
8. [ ] Une aura Aura (Legacy) en mode groupe, filtrée par rôle : en combat, pas d'erreur Lua.

#### 12.5 Portée d'objet en combat (A5)
10. [ ] Trigger Cooldown Progress (Item) sur un objet utilisable à distance, condition **Item in Range** : sur une
    cible ennemie, **en combat**, pas d'erreur `ADDON_ACTION_BLOCKED` ni d'action bloquée dans BugSack.

#### 12.6 Masque (B2)
11. [ ] Masque installé, un skin appliqué. Aura Icon sur un buff posé en combat : l'icône garde la taille réglée.
12. [ ] `/reload` puis relog : les icônes skinnées gardent leur taille.

### Étape 13 : tests de la 1.15 (2026-10-29, 45 min)

#### 13.1 Code custom
1. [ ] Une aura custom qui appelle `WeakAuras.WatchSpellCooldown(id)` puis `WeakAuras.IsSpellReady(id)` : `true` sort prêt, `false` en recharge, `nil` pendant un cooldown secret en combat.
2. [ ] `WeakAuras.GetSpellCooldownDurationNoGCD(id)` : la recharge s'affiche sans le GCD.
3. [ ] Trigger custom qui appelle `WeakAuras.SetSpellCooldownState(state, id, true)` : barre de recharge, condition `onCooldown` utilisable.
4. [ ] `/run WeakAuras.SetLoadFlag("<id d'aura>", false)` : l'aura se décharge ; `true` la rend à ses options de chargement.

#### 13.2 Page Packs
5. [ ] `/wa`, New Aura, bouton Packs au-dessus de Premade Auras : HUD de ta classe en tête, puis les packs utilitaires par catégorie.
6. [ ] Whole HUD sur un HUD installé : la boîte propose « Update », le HUD se met à jour.
7. [ ] Un bloc seul (Procs par exemple) sur un HUD installé et déplacé : seul ce bloc change, positions du reste gardées.
8. [ ] Les 24 packs utilitaires : chacun s'importe sans erreur Lua et s'affiche dans sa situation (combat, groupe, hors combat).

#### 13.3 Son de voix retiré
9. [ ] Une aura 1.14.0 avec voix enregistrée : après chargement, plus de son de voix, pas d'erreur Lua.

#### 13.4 Valeurs secrètes
10. [ ] Trigger Threat Situation en combat : pas d'erreur Lua.
11. [ ] Texte custom avec un nombre secret, format précision 0 : nombre arrondi affiché, pas d'erreur Lua.

#### 13.5 Packs de classe
12. [ ] Son sur un proc (Overpower, Clearcasting...) ; rappel « Fading » avant la fin d'un buff ; barre Enemy Cast sur un mob qui incante ; swing timer à distance (chasseur, arme de jet).
13. [ ] Icône Defensives : Power Word: Shield reçu, potion défensive, et les défensifs de classe actifs (Shield Wall et Last Stand du guerrier, Barkskin du druide, Evasion du voleur, Deterrence du chasseur). Leur ancienne icône de buff a disparu, la recharge reste.
14. [ ] Prêtre : Power Word: Shield sur la cible en une seule icône (bouclier ou recharge). Paladin : proc Infusion of Light. Mage : 4 segments d'Arcane Blast, 18 s depuis le premier lancer, non relancés par les suivants.
15. [ ] Paladin : rappel « Fading » sur Righteous Fury à 60 s de la fin.
16. [ ] Chasseur : texte « In melee range » en combat quand la cible est au contact, caché à distance. Texte « Ammo: N » (aura Low Ammo) sous 200 munitions équipées, hors zone de repos.
17. [ ] Voleur : rappel de stock de poison sous 5 Instant Poison ou Deadly Poison du plus haut rang connu ; un seul rappel par poison.
18. [ ] Guerrier : plus d'icône Deep Wounds.
19. [ ] Debuff sur soi (Forbearance, Weakened Soul) : visible en combat après un premier passage hors combat.

#### 13.6 Notice des packs de classe
20. [ ] Premier `/reload` en 1.15.0 : la notice des packs de classe s'affiche. Second `/reload` : elle ne revient pas.

### Étape 15 : tests de la 1.19, auras cliquables (2026-11-19, 60 min)

#### 15.1 Mise à jour
1. [ ] 🔴 Connexion avec la sauvegarde 1.18.2 : aucune erreur Lua, toutes les auras présentes, pas de popup « Quoi de
   neuf » (il reste sur la 1.18).
2. [ ] Liste des addons : version 1.19.0 sur les cinq addons. `/wa`, bouton « Changelog » : entrée 1.19.0.

#### 15.2 Click Action, hors combat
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

#### 15.3 Click Action, en combat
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

#### 15.4 Aura (Modern)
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

#### 15.5 Load Switch et Spell Set
27. [ ] Aura avec l'option de chargement « Load Switch » nommée `test` : cachée. `/run
    WeakAuras.SetLoadSwitch("test", true)` : elle se charge. Avec `false` : elle se décharge.
28. [ ] Aura (Modern) avec le « Spell Set » `test` : `/run WeakAuras.SetAuraSpellSet("test", { spellIDs = { <id d'un
    buff actif> } })` : le buff s'affiche à la frame suivante. Autre id : il disparaît. Aura du pack : Bloodrage
    inactif, car elle garde aussi son propre id 29131.
29. [ ] `WeakAuras.CreateAuraSlot(frame, { helpful = { ... }, unit = "player" })` depuis un code personnalisé : le
    slot se dessine sur le cadre.

#### 15.6 Valeurs secrètes (donjon ou champ de bataille si possible)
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

#### 15.7 Vie et absorption
36. [ ] Trigger Health avec « Show Absorb » sur une Progress Bar, bouclier actif (Mot de pouvoir : Bouclier) :
    l'absorption se dessine après le remplissage de vie, hors combat et en combat.
37. [ ] Même trigger sur une Progress Texture en combat : l'overlay reste caché, pas d'erreur.

#### 15.8 Import, Cooldown Manager, commandes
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

#### 15.9 Non-régression
46. [ ] 🔴 Étape 2 (combat de base) rejouée sur un mob : aucune erreur.
47. [ ] 🔴 Dix minutes en donjon ou en groupe avec les auras habituelles : aucune erreur Lua, aucun
    `ADDON_ACTION_BLOCKED`.
48. [ ] Aura supprimée puis restaurée depuis l'archive : elle revient avec son groupe et l'ordre des enfants.
49. [ ] Export d'une aura avec Click Action, suppression, réimport : actions, touche et mode conservés.

## Hors fiche

1. [ ] Dette 13 de `TICKETS-PAR-VERSION.md` : mode compress de la texture linéaire, demandé en jeu par le ticket.
