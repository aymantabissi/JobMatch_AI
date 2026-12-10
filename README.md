# JobMatch AI

Plateforme de recrutement (type Indeed) avec **matching par intelligence artificielle** entre candidats et offres d'emploi.
Le candidat dépose son CV, l'IA en extrait le profil et lui propose les offres qui lui correspondent le mieux, avec une explication du score.
Le recruteur publie ses offres et suit les candidatures.

Application **web et Android** (Flutter), API **Node.js / Express**, service IA en **Python / FastAPI**, base **MongoDB**.

---

## Fonctionnalités

### Candidat
- Recherche d'offres par mot-clé et ville, **sans compte** (offres internes + offres importées de Remotive / Jooble)
- Dépôt du CV (PDF) → **remplissage automatique du profil** (compétences, expériences, formation)
- **Score de matching** sur chaque offre (0–100) avec explication : « Vous avez 3 compétences sur 4 (Python, NLP) · Remote »
- Section **« Recommandé pour vous »**
- Candidature en un clic, suivi du statut de chaque candidature
- Offres sauvegardées, notifications

### Recruteur
- Tableau de bord (offres actives, candidatures, entretiens…)
- Publication, modification, duplication et clôture d'offres
- Liste des candidats par offre, **classés par score de matching**, consultation du CV
- Changement de statut : reçue → en revue → présélectionnée → entretien → offre → embauché, ou refusée (le candidat est notifié)

### Administrateur
- Tableau de bord : utilisateurs par rôle, offres, candidatures, score de matching moyen, inscriptions des 14 derniers jours
- Gestion des comptes : recherche, filtres, **suspension** (déconnexion immédiate, offres du recruteur fermées), réactivation, suppression avec toutes les données
- **Validation des offres (anti-spam)** : chaque nouvelle offre d'un recruteur reste *en attente* (invisible pour les candidats) jusqu'à ce qu'un admin l'approuve ou la refuse avec un motif. Une offre approuvée dont le contenu est modifié repasse en vérification. Les offres importées (Remotive, Jooble) sont publiées directement.
- **Modération des offres** : fermeture (le recruteur est notifié et ne peut pas la rouvrir ; l'import ne la rouvre pas), suppression des offres internes

### Sécurité
- Mots de passe hachés (bcrypt), sessions JWT invalidées après un changement de mot de passe
- **Vérification de l'email** à l'inscription (code à 6 chiffres)
- **Double authentification (2FA)** avec Google Authenticator / Authy (TOTP, QR code) + codes de secours
- Mot de passe oublié par code email (codes hachés, à usage unique, avec expiration)
- Limitation du nombre de tentatives (rate limiting), CORS restreint, en-têtes `helmet`
- CV stockés dans MongoDB (GridFS), accessibles uniquement par des liens temporaires
- Service IA protégé par une clé partagée (`X-Api-Key`)

---

## Architecture

```
 Flutter (web / Android)
          │  HTTPS (JWT)
          ▼
 Backend Node.js / Express ──HTTPS + X-Api-Key──► AI service Python / FastAPI
          │                                         (lecture CV, matching, recommandations)
          ▼
 MongoDB (données + CV en GridFS)
```

| Dossier | Rôle | Technologies |
|---|---|---|
| [`mobile/`](mobile) | Application web et Android | Flutter, Riverpod, go_router, Dio |
| [`backend/`](backend) | API REST, authentification, offres, candidatures | Node.js ≥ 20, Express 5, Mongoose, JWT |
| [`ai-service/`](ai-service) | Lecture du CV, extraction du profil, score de matching | Python ≥ 3.12, FastAPI, pdfplumber |

### Calcul du score de matching
```
score = 60 % compétences + 30 % similarité du texte (TF-IDF) + 10 % localisation
```
- **compétences** : part des compétences demandées par l'offre que le candidat possède
- **texte** : similarité entre le profil du candidat et la description de l'offre
- **localisation** : offre en télétravail ou dans la même ville

---

## Lancer le projet en local

### Prérequis
- [Flutter](https://docs.flutter.dev/get-started/install) (SDK Dart ≥ 3.13)
- [Node.js](https://nodejs.org) ≥ 20
- [Python](https://www.python.org) ≥ 3.12
- MongoDB : local (`mongodb://127.0.0.1:27017/jobmatch`) ou un cluster gratuit [MongoDB Atlas](https://www.mongodb.com/cloud/atlas)

> **Windows** : activez le *Mode développeur* (`start ms-settings:developers`), sinon Flutter ne peut pas installer les plugins.

```bash
git clone https://github.com/aymantabissi/JobMatch_AI.git
cd JobMatch_AI
```

Il faut **3 terminaux**, à lancer dans cet ordre.

### 1. Service IA (port 8000)
```bash
cd ai-service
python -m venv .venv
# Windows : .\.venv\Scripts\Activate.ps1    |   macOS / Linux : source .venv/bin/activate
pip install -r requirements.txt
python -m uvicorn app.main:app --reload --port 8000
```
Vérification : <http://127.0.0.1:8000/health>. Documentation interactive : <http://127.0.0.1:8000/docs>.

### 2. Backend (port 5000)
```bash
cd backend
cp .env.example .env      # puis remplir MONGO_URI et JWT_SECRET
npm install
npm run seed              # optionnel : comptes et offres de démonstration
npm run dev
```
Sans fournisseur d'email configuré, les codes (vérification, mot de passe oublié) s'affichent **dans la console du backend**.

### 3. Application Flutter
```bash
cd mobile
flutter pub get
flutter run -d chrome     # ou un émulateur / téléphone Android
```
Pour utiliser une autre API : `flutter run --dart-define=API_URL=https://mon-backend.example.com`

### Comptes de démonstration
Après `npm run seed`, tous les comptes ont le mot de passe **`Demo1234`** :

| Rôle | Email |
|---|---|
| Recruteur | `recruiter@demo.jobmatch.ma` |
| Recruteur | `hr.souktech@demo.jobmatch.ma` |
| Candidat | `sara@demo.jobmatch.ma` |
| Candidat | `omar@demo.jobmatch.ma` |
| Candidat | `lina@demo.jobmatch.ma` |

**Compte administrateur** : il n'y en a pas dans les données de démo (son mot de passe serait public).
Créez un compte normal dans l'application, puis :
```bash
cd backend
npm run make-admin -- votre@email.com
```

---

## Variables d'environnement

Les fichiers `.env` ne sont **jamais** envoyés sur GitHub. Copiez les fichiers `.env.example`.

**`backend/.env`**

| Variable | Description |
|---|---|
| `MONGO_URI` | URL de connexion MongoDB |
| `JWT_SECRET` | Longue chaîne aléatoire qui sert à signer les sessions |
| `JWT_EXPIRES_IN` | Durée d'une session (ex. `7d`) |
| `AI_SERVICE_URL` | URL du service IA (`http://127.0.0.1:8000` en local) |
| `AI_SERVICE_KEY` | Clé partagée avec le service IA (facultative en local) |
| `CORS_ORIGINS` | En production : sites autorisés, séparés par des virgules |
| `BREVO_API_KEY` / `RESEND_API_KEY` / `SMTP_*` | Envoi des emails (un seul fournisseur suffit) |
| `MAIL_FROM` | Expéditeur des emails, ex. `"JobMatch AI <contact@exemple.com>"` |
| `TWO_FACTOR_KEY` | Facultatif : clé de chiffrement des secrets 2FA (sinon dérivée de `JWT_SECRET`) |
| `JOOBLE_API_KEY`, `REMOTIVE_*`, `JOB_SYNC_ENABLED` | Import des offres externes |

**`ai-service/.env`** : `AI_SERVICE_KEY` (même valeur que dans le backend, ou vide en local).

**Flutter** : `API_URL` est passée au moment du build (`--dart-define=API_URL=...`).

---

## Tests

```bash
cd mobile
flutter analyze
flutter test        # parcours candidat, recruteur, 2FA… sur mobile, tablette et desktop
```

---

## Déploiement

| Partie | Hébergement |
|---|---|
| Application web Flutter | Vercel (`mobile/vercel.json`, variable `API_URL`) |
| Backend | Railway (dossier racine `/backend`, healthcheck `/api/health`) |
| Service IA | Railway (dossier racine `/ai-service`, `Dockerfile`) |
| Base de données + CV | MongoDB Atlas |
| Emails | Brevo (API HTTPS, car Railway bloque le SMTP) |

Le guide détaillé, étape par étape, est dans [`DEPLOYMENT.md`](DEPLOYMENT.md).

---

## Structure du code

```
JobMatch_AI/
├── mobile/              # Flutter
│   └── lib/
│       ├── core/        # thème, client HTTP, validations, responsive
│       ├── data/        # appels à l'API (repositories)
│       ├── models/      # objets métier (User, Job, Application…)
│       ├── providers/   # état de l'application (Riverpod)
│       ├── router/      # navigation et redirections (connexion, rôles, 2FA)
│       ├── features/    # écrans : auth, candidate, recruiter, account…
│       └── widgets/     # composants réutilisables
├── backend/             # Node.js / Express
│   └── src/
│       ├── routes/      # endpoints /api/...
│       ├── controllers/ # logique de chaque endpoint
│       ├── models/      # schémas Mongoose
│       ├── middleware/  # authentification, upload du CV, erreurs
│       ├── services/    # import des offres externes
│       └── utils/       # emails, 2FA (TOTP), appels au service IA…
└── ai-service/          # Python / FastAPI
    └── app/services/    # lecture du CV, compétences, similarité, matching, recommandations
```
