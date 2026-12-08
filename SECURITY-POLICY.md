## 1. Ce qui bloque le pipeline
Tout `push` sur `main` ou `pull_request` échoue automatiquement (`exit-code: "1"` / `--error`) dès qu'au moins un des critères suivants est déclenché :

- **Vulnérabilités corrigibles (`CRITICAL` et `HIGH`)** :
  - Détectées sur le système de fichiers et les dépendances (`sca` — Trivy `scan-type: fs`, `scanners: vuln`, `severity: CRITICAL,HIGH`, `ignore-unfixed: true`, `exit-code: "1"`).
  - Détectées sur l'image conteneur (`image-scan` — Trivy `scan-type: image`, `scanners: vuln`, `severity: CRITICAL,HIGH`, `ignore-unfixed: true`, `exit-code: "1"`).
- **Mauvaises configurations d'image (`CRITICAL` et `HIGH`)** :
  - Détectées par Trivy sur l'image (`image-scan` — `scanners: misconfig`, `severity: CRITICAL,HIGH`, `exit-code: "1"`), notamment les configurations conteneur ou IaC non conformes (par exemple l'absence d'utilisateur non-root).
- **Secrets exposés** :
  - Détectés dans l'historique Git complet par Gitleaks (`secrets` — `fetch-depth: 0`, `--redact`) ou dans l'image par Trivy (`image-scan` — `scanners: secret`, `severity: CRITICAL,HIGH`, `exit-code: "1"`).
- **Règles SAST de niveau `ERROR`** :
  - Détectées par Semgrep (`sast` — `--config p/python --config rules/ --severity ERROR --error`), avec publication du rapport `semgrep.sarif` vers l'onglet Security.

**Précision sur les options actives :**
- Grâce à `ignore-unfixed: true`, les vulnérabilités `CRITICAL` ou `HIGH` **sans correctif disponible** ne bloquent pas le job, mais restent suivies.
- Les niveaux inférieurs (`MEDIUM`, `LOW`, `INFO` ou alertes Semgrep hors `ERROR`) ne bloquent pas le pipeline, mais doivent être traités selon les délais ci-dessous.

---

## 2. Délais de correction par gravité

| Gravité / Catégorie | Délai maximum de correction | Traitement attendu |
| :--- | :--- | :--- |
| **Secret exposé** | **Immédiat (moins de 24 heures)** | Révocation ou rotation du secret, nettoyage et blocage de la fusion. |
| **CRITICAL** (corrigible) | **48 heures** | Priorité maximale ; bloque la PR et la mise en production jusqu'à correction ou exception approuvée. |
| **HIGH** (corrigible) | **7 jours** | Correction obligatoire à court terme (par exemple mise à jour de `flask`, `gunicorn`, `werkzeug`, paquets Debian ou règles IaC) ; bloque la PR tant que non traité ou excepté. |
| **Vulnérabilité sans correctif** (`unfixed`) | **Réévaluation à chaque mise à jour** | Non bloquant en CI (`ignore-unfixed: true`) ; corrigé dès la publication d'un patch par l'éditeur ou la distribution. |
| **MEDIUM** / Semgrep `WARNING` | **30 jours** | Planification dans le backlog et résolution dans les sprints suivants. |
| **LOW** / Semgrep `INFO` | **90 jours** | Traitement lors des opérations de maintenance courante. |

---

## 3. Format et validation des exceptions

### Format obligatoire d'une exception
Toute demande d'exception (faux positif, risque non applicable ou blocage temporaire justifié) doit être enregistrée dans une PR ou une Issue dédiée (et accompagnée de la configuration d'ignorance si nécessaire, par exemple `.trivyignore` ou règle Semgrep) en renseignant :
- **Identifiant** : CVE, ID de règle Trivy (`misconfig` ou `secret`) ou ID de règle Semgrep.
- **Cible / Job** : `sca`, `image-scan`, `sast` ou `secrets`, ainsi que le fichier, le paquet ou l'image (`nexanote:ci` / `nexanotes`).
- **Gravité** : `CRITICAL`, `HIGH`, `MEDIUM`, `LOW` (ou sévérité de la règle).
- **Justification technique** : explication factuelle de l'absence d'exploitabilité ou de la contrainte empêchant la correction immédiate.
- **Mesures compensatoires** : contrôles de sécurité mis en place pour atténuer l'exposition.
- **Date d'expiration** : date limite obligatoire (**30 jours maximum** pour `CRITICAL` et `HIGH`, renouvelable une fois après revue).
- **Responsable** : personne demandant l'exception et chargée du suivi jusqu'à la résolution.

### Validation des exceptions
- **Gravité `CRITICAL` ou `HIGH` / Semgrep `ERROR`** : validation explicite par le **référent sécurité (Security Champion / RSSI)** et un **Lead / Maintainer** avant la fusion.
- **Gravité `MEDIUM` ou `LOW`** : validation par le **Lead technique / Maintainer**.
- **Secrets** : aucun maintien durable d'un secret actif n'est autorisé ; la rotation ou la révocation reste obligatoire.

---

## 4. Ce qui est interdit
- **Affaiblir ou contourner les contrôles CI** : modifier `severity`, retirer `exit-code: "1"`, supprimer `--error` sur Semgrep ou désactiver un job de sécurité sans validation formelle.
- **Réduire la portée du scan de secrets** : supprimer `fetch-depth: 0` dans le job `secrets` ou retirer `secret` de `scanners` dans `image-scan`.
- **Poser des exceptions sans cadre** : ajouter une entrée dans `.trivyignore` ou ignorer une règle sans justification, date d'expiration ou validation requise.
- **Commiter des secrets en clair** : laisser des mots de passe, clés API, jetons ou clés privées dans le code, la configuration ou l'historique Git (même si `--redact` masque leur affichage dans les logs).
- **Ignorer les alertes `misconfig` critiques ou élevées** : laisser tourner le conteneur en `root` ou conserver des configurations exposées sans justification validée.