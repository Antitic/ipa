# Paperclip — ta société d'agents sur iPhone

Client iOS de [Paperclip](https://github.com/paperclipai/paperclip) (l'orchestrateur d'agents qui tourne
sur le homelab), en **Liquid Glass** : verre iOS 26 sur un fond coloré animé, avec repli sur les
matériaux flous pour iOS 17 à 25.

- **Accueil** : budget du mois, agents au travail, demandes d'approbation (Approuver / Refuser).
- **Agents** : organigramme, état et coût de chacun, discussion avec un agent.
- **Tâches** : tickets filtrables (en cours, à valider, finies), création et assignation.
- **Réglages** : serveur, mises à jour automatiques.

## Connexion

L'appli se connecte comme la CLI Paperclip : elle demande une autorisation (`/api/cli-auth/challenges`),
ouvre la page d'approbation dans Safari (où tu es déjà connecté), puis garde le jeton « board » dans le
trousseau. Rien à copier-coller. Le bouton « Essayer la démo » ouvre l'appli avec des données factices.

La discussion avec un agent passe par un ticket « Discussion avec … » assigné à l'agent : tes messages
sont des commentaires, la réponse arrive quand l'agent se réveille.

## Mises à jour automatiques (apps.dipherant.xyz)

L'appli lit `https://apps.dipherant.xyz/paperclip/update.json` (modifiable dans Réglages) :

```json
{"version":"1.0.0","build":1,"ipa":"https://apps.dipherant.xyz/paperclip/Paperclip.ipa","sha256":"…","notes":"…"}
```

Si le `build` est plus récent que celui installé, Réglages affiche « Version X disponible » (pastille sur
l'onglet) et propose d'installer : l'appli ouvre `livecontainer://install?url=…` (ou SideStore / AltStore,
au choix). iOS interdit à une appli de se remplacer elle-même : c'est l'outil d'installation qui le fait.
La vérification a lieu à chaque ouverture de l'appli.

Côté serveur (homelab, `/home/neo/apps`) :

- `server.js` : serveur statique Node sur le port 8650, publié par le tunnel Cloudflare (`apps.dipherant.xyz`),
  avec une page d'accueil qui liste les applis ;
- `sync.py` + `apps-sync.timer` : toutes les 5 minutes, recopie la dernière release GitHub `paperclip-v*`
  dans `public/paperclip/` et écrit `update.json` ;
- `apps-dipherant.service` : le serveur.

Sortir une mise à jour = augmenter `CURRENT_PROJECT_VERSION` dans `project.yml` et pousser : GitHub
compile, le serveur la récupère dans les cinq minutes, l'appli la propose.

## Fabrication

`.github/workflows/build-paperclip.yml` compile l'IPA non signée (release `paperclip-v<version>`), écrit
`update.json` et prend des captures sur le simulateur (branche `paperclip-screenshots`).
Pour sortir une nouvelle version : augmenter `CURRENT_PROJECT_VERSION` dans `project.yml`.
