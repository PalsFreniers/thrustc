# Préférences de l'utilisateur

## Commandes longues : timeout obligatoire (2026-12-10)
L'utilisateur a dû tuer une commande de tests qui tournait depuis plus de 6 minutes.
**Pourquoi :** il ne veut pas surveiller ni arrêter lui-même des commandes bloquées.
**Comment l'appliquer :** `timeout` sur toute commande qui peut durer ; si une durée sort de l'ordinaire,
chercher la cause sur un petit cas (un seul test) avant de relancer le tout.

## Poser toutes les questions nécessaires (demandé le 2026-12-10)
Avant d'agir, poser toutes les questions dont la réponse change ce que je vais faire :
comportement attendu, syntaxe, messages d'erreur, cas limites, portée (doc en/fr, tests, exemples).
Ne pas deviner sur un choix de conception du langage.
**Pourquoi :** l'utilisateur veut garder la main sur les décisions plutôt que de découvrir mes suppositions après coup.
**Comment l'appliquer :** regrouper les questions dans une seule série (outil AskUserQuestion, en français),
chacune compréhensible seule. Pour les détails sans impact (nom d'une variable locale), suivre le style
existant sans demander. En cas de doute sur ce qui compte comme un détail, demander.
- Suppression récursive (fs::remove_all et semblables) : ne JAMAIS la lancer sur la machine de l utilisateur, seulement dans un conteneur Docker sans aucun dossier monté (demandé le 2026-12-20).
- Les points « non vérifié » ne restent pas en liste : l'utilisateur veut qu'on les vérifie (test, essai). Les inclure dans le plan de l'étape suivante, ou les vérifier avant de demander le commit. (2026-12-21)
