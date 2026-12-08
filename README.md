# ForeverEpicQuests

Addon pour **World of Warcraft: Forever (1.60.1 / Interface `16001`)** permettant de créer et gérer des **campagnes de quêtes uniques** à déblocage séquentiel, avec système de progression interne et **pop-ups contextuels** à l'approche de PNJ ou de coordonnées.

## Structure du projet

```text
ForeverEpicQuests/
├── ForeverEpicQuests.toc        # Manifeste WoW (Interface: 16001)
├── Core/
│   ├── Init.lua                 # Namespace FEQ, SavedVariables, helpers (coords, GUID, callbacks)
│   ├── CampaignManager.lua      # Enregistrement, déblocage séquentiel et progression des quêtes/étapes
│   ├── ObjectiveTracker.lua     # Validation des objectifs (coords, npc, kill, custom)
│   ├── TriggerEngine.lua        # Détection d'approche PNJ, coordonnées et événements
│   └── SlashCommands.lua        # Commandes /feq
├── UI/
│   ├── PopupFrame.lua           # Fenêtre pop-up de quête (file d'attente, Accepter / Plus tard)
│   └── JournalFrame.lua         # Journal des campagnes et suivi de progression
└── Campaigns/
    └── Registry.lua             # Point d'enregistrement des futures campagnes + schéma commenté
```

## Installation en jeu

Copiez ou liez ce dossier dans le répertoire AddOns de votre client WoW Forever :

```text
World of Warcraft/_forever_/Interface/AddOns/ForeverEpicQuests
```

## Commandes en jeu

- `/feq` : ouvre/ferme le journal des campagnes.
- `/feq coords` : affiche votre `mapID` et vos coordonnées `(x, y)` actuelles pour configurer vos déclencheurs.
- `/feq npc` : affiche le `npcID` du PNJ ciblé et votre position.
- `/feq status` : affiche un résumé de la progression dans le chat.
- `/feq debug` : active/désactive les messages de debug.
- `/feq reset` : réinitialise la progression du personnage actuel.
