# Déploiement de JobMatch AI

Tout est déployé sur des offres **gratuites** :

| Partie | Hébergement | URL (exemple) |
|---|---|---|
| Base de données (+ CV via GridFS) | MongoDB Atlas (M0, 512 Mo) | `mongodb+srv://...` |
| API Node.js (`backend/`) | Render (web service free) | `https://jobmatch-backend.onrender.com` |
| Service IA Python (`ai-service/`) | Render (web service free) | `https://jobmatch-ai.onrender.com` |
| Application web Flutter (`mobile/`) | Netlify | `https://jobmatch-ai.netlify.app` |
| Application Android | Fichier APK | `app-release.apk` |

```
Navigateur / Android ──HTTPS──► Backend (Render) ──HTTPS + X-Api-Key──► AI service (Render)
                                      │
                                      └──────► MongoDB Atlas (données + CV en GridFS)
```

> Render donne une URL selon le nom du service. Si `jobmatch-backend` est déjà pris,
> Render ajoute un suffixe : utilisez **vos** URLs partout dans ce guide.

---

## 1. MongoDB Atlas

1. Créer un compte sur <https://www.mongodb.com/cloud/atlas> → **Create** → cluster **M0 (Free)**.
2. **Database Access** → *Add New Database User* : un utilisateur + un mot de passe (sans caractères spéciaux, c'est plus simple dans l'URL).
3. **Network Access** → *Add IP Address* → **Allow access from anywhere** (`0.0.0.0/0`).
   Render n'a pas d'IP fixe sur l'offre gratuite.
4. **Connect** → *Drivers* → copier l'URL et ajouter le nom de la base `jobmatch` :
   ```
   mongodb+srv://USER:PASSWORD@cluster0.xxxxx.mongodb.net/jobmatch?retryWrites=true&w=majority
   ```

## 2. Render : backend + service IA

Le fichier [`render.yaml`](render.yaml) crée les deux services d'un coup.

1. Le code doit être sur GitHub (branche `main`).
2. <https://dashboard.render.com> → **New** → **Blueprint** → choisir le dépôt `JobMatch_AI`.
3. Render demande les valeurs secrètes :

   | Variable | Service | Valeur |
   |---|---|---|
   | `AI_SERVICE_KEY` | les **deux** | Le même texte long et aléatoire (ex. généré avec `node -e "console.log(require('crypto').randomBytes(24).toString('hex'))"`) |
   | `MONGO_URI` | backend | L'URL Atlas de l'étape 1 |
   | `AI_SERVICE_URL` | backend | `https://jobmatch-ai.onrender.com` (URL du service IA) |
   | `CORS_ORIGINS` | backend | L'URL Netlify (étape 4). Mettre une valeur provisoire puis la corriger. |

   `JWT_SECRET` est généré automatiquement par Render.
4. Attendre la fin du déploiement puis vérifier :
   - `https://jobmatch-ai.onrender.com/health` → `{"status":"ok"}`
   - `https://jobmatch-backend.onrender.com/api/health` → réponse JSON

## 3. Données de démonstration

Render gratuit n'a pas de terminal : le script se lance **depuis votre PC**, connecté à Atlas.

PowerShell, dans `backend/` :

```powershell
$env:MONGO_URI="mongodb+srv://...atlas.../jobmatch?retryWrites=true&w=majority"
$env:AI_SERVICE_URL="https://jobmatch-ai.onrender.com"
$env:AI_SERVICE_KEY="la-meme-cle-que-sur-render"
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
flutter build web --release --dart-define=API_URL=https://jobmatch-backend.onrender.com/api
```

1. Ouvrir <https://app.netlify.com/drop> et glisser le dossier **`mobile/build/web`**.
2. Netlify donne une URL (renommable dans *Site configuration → Change site name*).
3. Sur Render, mettre cette URL dans **`CORS_ORIGINS`** du backend (sans `/` à la fin), puis
   *Manual Deploy → Deploy latest commit*.

L'application utilise des URLs avec `#` (`/#/jobs`) : aucune règle de redirection n'est nécessaire.

## 5. Application Android (APK)

Dans `mobile/` (Windows : activer le **Mode développeur**, nécessaire aux plugins) :

```powershell
flutter build apk --release --dart-define=API_URL=https://jobmatch-backend.onrender.com/api
```

Fichier : `mobile/build/app/outputs/flutter-apk/app-release.apk` (à copier sur le téléphone).
L'APK est signé avec la clé de debug : suffisant pour une démo, pas pour le Play Store.

## 6. E-mails (optionnel)

Sans configuration, le code « mot de passe oublié » est écrit dans les **logs Render** du backend.
Pour de vrais e-mails, ajouter sur le backend : `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`,
`MAIL_FROM` (Gmail : utiliser un *mot de passe d'application*).

---

## Avant la démo

- **Réveiller les services 5 minutes avant** : l'offre gratuite de Render met les services en veille
  après 15 min sans requête ; le premier appel prend ~1 minute. Ouvrir :
  `…/health` (IA) puis `…/api/health` (backend), puis l'application.
- Les offres Remotive sont importées automatiquement (au maximum 4 fois par jour).

## Problèmes fréquents

| Symptôme | Cause / solution |
|---|---|
| L'app web affiche « Impossible de joindre le serveur » | `CORS_ORIGINS` ne contient pas l'URL exacte de Netlify, ou le backend dort (attendre 1 min) |
| Pas de score « % match » | `AI_SERVICE_URL` ou `AI_SERVICE_KEY` différents entre les deux services |
| Le backend ne démarre pas (logs : `MongoDB connection error`) | `MONGO_URI` incorrect, ou IP non autorisée dans Atlas (*Network Access*) |
| L'APK ne charge rien | APK construit sans `--dart-define=API_URL=...` |
| « Trop de tentatives » | Limite anti brute-force (10 échecs / 15 min / IP) : attendre |
