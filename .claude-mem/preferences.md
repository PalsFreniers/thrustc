# Préférences de l'utilisateur

## Poser toutes les questions nécessaires (demandé le 2026-12-10)
Avant d'agir, poser toutes les questions dont la réponse change ce que je vais faire :
comportement attendu, syntaxe, messages d'erreur, cas limites, portée (doc en/fr, tests, exemples).
Ne pas deviner sur un choix de conception du langage.
**Pourquoi :** l'utilisateur veut garder la main sur les décisions plutôt que de découvrir mes suppositions après coup.
**Comment l'appliquer :** regrouper les questions dans une seule série (outil AskUserQuestion, en français),
chacune compréhensible seule. Pour les détails sans impact (nom d'une variable locale), suivre le style
existant sans demander. En cas de doute sur ce qui compte comme un détail, demander.
