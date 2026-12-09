# Déploiement de JobMatch AI (Railway)

| Partie | Hébergement | URL (exemple) |
|---|---|---|
| Base de données (+ CV via GridFS) | MongoDB Atlas (M0 gratuit, 512 Mo) | `mongodb+srv://...` |
| API Node.js (`backend/`) | Railway, service `jobmatch-backend` | `https://jobmatch-backend.up.railway.app` |
| Service IA Python (`ai-service/`) | Railway, service `jobmatch-ai` | `https://jobmatch-ai.up.railway.app` |
| Application web Flutter (`mobile/`) | Netlify | `https://jobmatch-ai.netlify.app` |
| Application Android | Fichier APK | `app-release.apk` |

```
Navigateur / Android ──HTTPS──► Backend (Railway) ──HTTPS + X-Api-Key──► AI service (Railway)
                                      │
                                      └──────► MongoDB Atlas (données + CV en GridFS)
```

**Offre Railway** : le plan *Free* (0 $, 5 $ de crédit d'usage par mois, 3 services maximum)
suffit pour les 2 services, mais ils **se mettent en veille** après quelques minutes sans trafic
et se réveillent à la requête suivante. Le plan *Hobby* (5 $/mois) les garde toujours actifs.

> Remplacez les URLs d'exemple par **les vôtres** partout dans ce guide.

---

## 1. MongoDB Atlas

1. <https://www.mongodb.com/cloud/atlas> → **Create** → cluster **M0 (Free)**.
2. **Database Access** → *Add New Database User* (mot de passe sans caractères spéciaux).
3. **Network Access** → *Add IP Address* → **Allow access from anywhere** (`0.0.0.0/0`).
4. **Connect** → *Drivers* → copier l'URL et ajouter le nom de la base `jobmatch` :
   ```
   mongodb+srv://USER:PASSWORD@cluster0.xxxxx.mongodb.net/jobmatch?retryWrites=true&w=majority
   ```

## 2. Railway

Prérequis : le code est sur GitHub (branche `main`).

Générer une clé partagée entre les deux services (à garder) :
```powershell
node -e "console.log(require('crypto').randomBytes(24).toString('hex'))"
```

### 2.1 Projet et service IA

1. <https://railway.com> → **New Project** → **Deploy from GitHub repo** → `JobMatch_AI`.
2. Ouvrir le service créé → **Settings** :
   - *Service name* : `jobmatch-ai`
   - **Root Directory** : `/ai-service`
   - **Custom Start Command** :
     ```
     uvicorn app.main:app --host 0.0.0.0 --port $PORT
     ```
   - **Healthcheck Path** : `/health`
   - **Networking → Public Networking → Generate Domain**
3. **Variables** :
   | Variable | Valeur |
   |---|---|
   | `AI_SERVICE_KEY` | la clé générée |
4. Vérifier : `https://<domaine-ia>/health` → `{"status":"ok","service":"JobMatch AI"}`

La version de Python est indiquée dans `ai-service/.python-version` (3.12).

### 2.2 Service backend

1. Dans le même projet : **+ New** → **GitHub Repo** → `JobMatch_AI` (même dépôt).
2. **Settings** :
   - *Service name* : `jobmatch-backend`
   - **Root Directory** : `/backend`
   - Start command : rien à mettre (`npm start` est détecté via `package.json`)
   - **Healthcheck Path** : `/api/health`
   - **Networking → Generate Domain**
3. **Variables** :
   | Variable | Valeur |
   |---|---|
   | `NODE_ENV` | `production` |
   | `MONGO_URI` | l'URL Atlas (étape 1) |
   | `JWT_SECRET` | un long texte aléatoire (même commande que pour la clé) |
   | `JWT_EXPIRES_IN` | `7d` |
   | `AI_SERVICE_URL` | `https://<domaine-ia>` (sans `/` à la fin) |
   | `AI_SERVICE_KEY` | **la même** clé que le service IA |
   | `TRUST_PROXY` | `1` (vraie IP des clients pour la limite anti brute-force) |
   | `CORS_ORIGINS` | l'URL Netlify (étape 4) ; mettre une valeur provisoire puis la corriger |
4. Vérifier : `https://<domaine-backend>/api/health`

Railway redéploie automatiquement à chaque `git push` sur `main`.

## 3. Données de démonstration

Depuis votre PC, dans `backend/` (PowerShell) :

```powershell
$env:MONGO_URI="mongodb+srv://...atlas.../jobmatch?retryWrites=true&w=majority"
$env:AI_SERVICE_URL="https://<domaine-ia>"
$env:AI_SERVICE_KEY="la-meme-cle"
npm run seed
```

Comptes créés (mot de passe **`Demo1234`**) :

| Email | Rôle |
|---|---|
| `recruiter@demo.jobmatch.ma` | Recruteur (Atlas Digital) |
| `hr.souktech@demo.jobmatch.ma` | Recruteur (Souk Tech) |
| `sara@demo.jobmatch.ma` | Candidate (Full-Stack) |
| `omar@demo.jobmatch.ma` | Candidat (Data / ML) |
| `lina@demo.jobmatch.ma` | Candidate (UI/UX) |

Pour tout recréer : `npm run seed -- --reset` (ne touche que les comptes `@demo.jobmatch.ma`).

## 4. Application web (Netlify)

Dans `mobile/` :

```powershell
flutter build web --release --dart-define=API_URL=https://<domaine-backend>/api
```

1. <https://app.netlify.com/drop> → glisser le dossier **`mobile/build/web`**.
2. Netlify donne une URL (renommable dans *Site configuration → Change site name*).
3. Sur Railway, mettre cette URL dans **`CORS_ORIGINS`** du backend (sans `/` final).
   Railway redéploie le service après une modification de variable.

L'application utilise des URLs avec `#` (`/#/jobs`) : aucune règle de redirection n'est nécessaire.

## 5. Application Android (APK)

Dans `mobile/` (Windows : activer le **Mode développeur**) :

```powershell
flutter build apk --release --dart-define=API_URL=https://<domaine-backend>/api
```

Fichier : `mobile/build/app/outputs/flutter-apk/app-release.apk`.
Signé avec la clé de debug : suffisant pour une démo, pas pour le Play Store.

## 6. E-mails (optionnel)

Sans configuration, le code « mot de passe oublié » est écrit dans les **logs** du backend
(Railway → service → *Deployments* → *View logs*).

**Railway bloque le SMTP sur les plans Free, Trial et Hobby** (« SMTP is only available on the
Pro plan and above »). Il faut un service d'e-mail par **API HTTPS** :

| Service | Variables (backend) | Expéditeur |
|---|---|---|
| **Brevo** | `BREVO_API_KEY`, `MAIL_FROM` | Une adresse vérifiée dans *Senders* |
| **Resend** | `RESEND_API_KEY`, `MAIL_FROM` | Une adresse d'un domaine vérifié |

Exemple : `MAIL_FROM=JobMatch AI <votre.email@gmail.com>`.
Le SMTP (`SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`) reste utilisable en local.

---

## Avant la démo

- Plan *Free* : **réveiller les services quelques minutes avant** en ouvrant
  `https://<domaine-ia>/health` puis `https://<domaine-backend>/api/health`.
- Les offres Remotive sont importées automatiquement (au maximum 4 fois par jour).

## Problèmes fréquents

| Symptôme | Cause / solution |
|---|---|
| Build Python échoue | Vérifier *Root Directory* = `/ai-service` (le dossier contient `requirements.txt`) |
| Le service IA ne répond pas (healthcheck) | Start command absente : `uvicorn app.main:app --host 0.0.0.0 --port $PORT` |
| L'app web affiche « Impossible de joindre le serveur » | `CORS_ORIGINS` ne contient pas l'URL exacte de Netlify, ou le service dort (réessayer) |
| Pas de score « % match » | `AI_SERVICE_URL` ou `AI_SERVICE_KEY` différents entre les deux services |
| Logs : `MongoDB connection error` | `MONGO_URI` incorrect, ou IP non autorisée dans Atlas (*Network Access*) |
| L'APK ne charge rien | APK construit sans `--dart-define=API_URL=...` |
| « Trop de tentatives » | Limite anti brute-force (10 échecs / 15 min / IP) : attendre |
