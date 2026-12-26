# Super Installeur

Prototype personnel Windows — version 0.1.0.

## Démarrage
1. Extraire entièrement le dossier.
2. Double-cliquer sur `start.cmd`.
3. Réorganiser la file avec ↑ et ↓, puis sauvegarder l'ordre.
4. Utiliser Play sur un logiciel pour démarrer sa tâche.

## Prérequis
- Windows 10/11.
- Windows PowerShell 5.1 (intégré à Windows).
- WinGet / App Installer pour les éléments marqués `winget`.

## Statuts
- Orange : téléchargement / installation en cours.
- Vert : terminé.
- Rouge : arrêté, annulé ou en échec.
- Violet : action utilisateur ou connexion requise.

## Limites de ce prototype
- Les entrées `manual` ouvrent leur page officielle : l'installation doit être effectuée par l'utilisateur, puis confirmée avec « Terminé ».
- La pause réelle n'est pas prise en charge par tous les installateurs. Le bouton Pause arrête proprement le processus WinGet quand c'est possible ; il faudra relancer l'installation.
- Le mode parallèle est limité à deux tâches dans cette version.
- Certaines applications/identifiants WinGet peuvent changer ou ne pas être disponibles selon le PC. Vérifier les sources avant une installation.
- Fortnite, Apex Legends et Counter-Strike 2 sont lancés via leurs launchers ; ce prototype n'automatise pas la connexion ni l'installation des jeux.
- Le programme ne stocke aucun mot de passe.

## Sécurité
Ce prototype lance WinGet et des pages web officielles. Vérifie chaque source et chaque demande UAC. Ne lance pas un script distant sans l'avoir inspecté.
