# Tests en jeu de la 1.23.0 : sauvegardes

Version 1.23.0 du 2026-11-28, entrée du même jour de `CHANGES.md`. Banc headless : 140 scénarios, 0 échec. Rien
n'est testé en jeu. Reprend l'étape 19 de `SUIVI-BUGS-ET-TESTS.md`.

Un seul 🔴 en échec bloque la mise en production. Noter pour chaque échec : la ligne du test, ce qui s'affiche, et
le texte de l'erreur Lua s'il y en a une.

Durée : 20 à 30 min. Les libellés cités sont en anglais ; client français entre parenthèses.

## 0. Préparation

1. [ ] Copier l'addon dans `Interface\AddOns\` (copie, pas de lien), lancer le jeu. WeakAurasArchive activé.
2. [ ] `/console scriptErrors 1`, puis `/reload`.
3. [ ] Avoir sous la main :
   - une chaîne d'import d'un groupe de deux auras ou plus ;
   - une aura de test à supprimer ;
   - un mob pour entrer en combat.

## 1. Page « Backups » (« Sauvegardes »)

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

## 2. « Revert to imported version » (« Revenir à la version importée »)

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

## 3. Non-régression

1. [ ] 🔴 Étape 2 de `SUIVI-BUGS-ET-TESTS.md` (combat de base) rejouée sur un mob : aucune erreur.
2. [ ] `/wa undelete` marche comme en 1.22.
3. [ ] Menu clic droit d'une aura : Copy settings, paste, Duplicate, Export, Delete inchangés.

## Résultat

- Date du test :
- Client et build (`/dump GetBuildInfo()`) :
- Classe et niveau :
- Design testé (Musca, classique, les deux) :
- Échecs (numéro, constat, erreur Lua) :
