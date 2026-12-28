# Déployer HARMONY : base Neon + API Render

Ce guide s'adresse à la personne qui administre les comptes Neon, Render et GitHub du projet. Comptez une vingtaine de minutes la première fois.

| Élément | Hébergeur | Plan |
|---|---|---|
| Base PostgreSQL | Neon, région AWS Frankfurt (`eu-central-1`) | Selon le plan Neon |
| API Laravel (conteneur Docker) | Render, région Frankfurt | Gratuit |
| Ping quotidien de l'API | GitHub Actions | Gratuit |

Les deux hébergeurs sont dans la même région, la plus proche de Lomé, pour limiter la latence entre l'API et la base. L'app Flutter accède aux données uniquement via l'API Laravel.

## 1. Neon : créer la base

1. Créer un projet nommé `harmony`, avec **PostgreSQL 17** dans la région AWS **Frankfurt (`eu-central-1`)**.
2. Vérifier que la base `harmony` existe dans la branche choisie. Neon crée une base par défaut ; si elle porte un autre nom, créer `harmony` dans le tableau de bord Neon ou choisir ce nom de base pour la connexion et Render.
3. Créer ou choisir un rôle applicatif et enregistrer son mot de passe dans un gestionnaire de mots de passe. Ne jamais envoyer la chaîne de connexion en clair ni la commiter.
4. Cliquer sur **Connect**, sélectionner la branche, la base et le rôle, puis activer **Connection pooling**. Utiliser l'hôte qui contient le suffixe `-pooler`, le port `5432`, et activer TLS (`sslmode=require`).
5. L'extension `btree_gist` est disponible sur Neon PostgreSQL 17. La migration des réservations l'installe automatiquement avec `CREATE EXTENSION IF NOT EXISTS`.

Le pooler Neon fonctionne en mode transaction. Neon prend en charge les prepared statements au niveau protocole utilisés par les pilotes PostgreSQL ; éviter les fonctionnalités dépendantes d'une session persistante via le pooler (par exemple `SET`, `LISTEN/NOTIFY` et les prepared statements SQL). Pour les commandes de maintenance nécessitant une session dédiée, utiliser l'endpoint direct fourni par **Connect**.

## 2. Générer la clé de l'application

Depuis le dossier `harmony-api` du dépôt, sur un poste où PHP est installé :

```
php artisan key:generate --show
```

Copier la valeur affichée, qui commence par `base64:`. C'est un secret, à ranger au même endroit que le mot de passe de la base.

## 3. Render : créer l'API

Le Blueprint `harmony` configure l'API sans stocker les secrets de Neon dans le dépôt.

1. Ouvrir le Blueprint `harmony`, puis lancer **Manual sync** sur le dernier commit de `main`. Render crée ou met à jour le service `harmony-api`.
2. Renseigner les valeurs demandées :

   | Variable | Valeur |
   |---|---|
   | `APP_KEY` | La clé générée à l'étape 2 |
   | `DB_HOST` | L'hôte Neon avec le suffixe `-pooler` |
   | `DB_PORT` | `5432` |
   | `DB_DATABASE` | `harmony` |
   | `DB_USERNAME` | Le rôle Neon sélectionné dans **Connect** |
   | `DB_PASSWORD` | Le mot de passe de ce rôle |
   | `DB_SSLMODE` | `require` |
   | `APP_URL` | Laisser vide pour l'instant |

3. Valider. Render construit l'image puis démarre l'API ; les migrations Laravel, dont l'installation de `btree_gist`, s'exécutent automatiquement au démarrage du conteneur.
4. Copier l'URL publique du service (`https://harmony-api-xxxx.onrender.com`), la saisir dans **harmony-api → Environment → `APP_URL`**, puis enregistrer. Render redéploie.

## 4. GitHub : activer le contrôle quotidien

Sur le dépôt `ADIBOLOGottlieb/Harmony` : *Settings → Secrets and variables → Actions → onglet Variables → New repository variable*.

- Nom : `HARMONY_API_URL`
- Valeur : l'URL de l'API, sans `/` final.

Chaque jour, GitHub appelle alors l'API. Ce contrôle permet de détecter une panne de l'API ou de la base ; il n'empêche pas Neon de mettre son compute à l'échelle zéro, ni Render de mettre l'API en veille. On peut le lancer à la main depuis **Actions → Keepalive → Run workflow**.

## 5. Vérifier

- `https://<URL de l'API>/up` répond avec le code 200.
- `https://<URL de l'API>/api/v1/health` renvoie `"status":"ok"` et `"database":"ok"`.

Si `database` vaut `unavailable` (code 503), voir le tableau de dépannage ci-dessous.

## Déploiements suivants

Ils sont automatiques : chaque push sur `main` qui modifie `harmony-api/` redéploie l'API. Les nouvelles tables sont créées au démarrage.

## Limites des plans gratuits

À connaître avant de montrer l'application à de vrais clients :

- **Render** met l'API en veille après une période sans visite. La première requête suivante peut prendre près d'une minute.
- **Neon** met à l'échelle zéro un compute inactif ; la première requête suivante peut être plus lente. Consulter les limites et règles de sauvegarde du plan Neon utilisé.
- Avant l'ouverture au public, vérifier les quotas, sauvegardes et paramètres d'éveil des plans Neon et Render choisis.

## 6. Démonstration et espace de gestion

À saisir dans **Render → harmony-api → Environment**, puis **Save changes** : le service redémarre. Si le service a été créé à la main et non depuis le blueprint, chaque variable s'ajoute ici avec **Add Environment Variable**.

| Variable | Valeur | Rôle |
|---|---|---|
| `HARMONY_SEED_DEMO` | `true` | Charge les 5 zones et les 8 biens de démonstration au premier démarrage, uniquement si la base ne contient encore aucun bien. |
| `OTP_EXPOSE_CODE` | `true` | Aucun SMS n'est branché : l'app affiche le code de connexion. À passer à `false` dès qu'un prestataire SMS est configuré. |
| `PAYMENTS_SANDBOX` | `true` | Paiement simulé (aucun débit réel). À passer à `false` quand FedaPay est configuré. |
| `HARMONY_ADMIN_EMAIL` | votre e-mail | Identifiant du premier compte administrateur. |
| `HARMONY_ADMIN_PASSWORD` | 12 caractères minimum | Mot de passe de ce compte. **À supprimer de Render une fois connecté** : il ne sert qu'à la création du compte et n'écrase jamais un compte existant. |
| `HARMONY_BANK_TRANSFER_INSTRUCTIONS` | texte | Coordonnées bancaires affichées au client qui choisit le virement. |

L'espace de gestion est ensuite à l'adresse `https://<URL de l'API>/gestion`. On s'y connecte avec l'e-mail et le mot de passe ci-dessus. Les autres comptes (concierges, propriétaires) se créent depuis **Clients et comptes** : changer le rôle du compte et lui donner un mot de passe. Un client crée d'abord son compte dans l'app avec son numéro.

Ce que chaque rôle peut faire :

- **Administrateur** : tout, y compris les rôles et les mots de passe.
- **Concierge** : biens, zones, réservations, validation des virements et des remboursements, ménage et maintenance, avis. Il consulte les comptes sans pouvoir les modifier.
- **Propriétaire** : ses biens uniquement (fiche, photos, blocages de calendrier, prix saisonniers), les réservations et le ménage qui s'y rapportent, sans les coordonnées des clients.

## 7. Paiements réels (FedaPay)

Dans le tableau de bord FedaPay, créer un webhook vers `https://<URL de l'API>/api/v1/payments/webhooks/fedapay`, puis renseigner dans Render :

| Variable | Valeur |
|---|---|
| `FEDAPAY_ENVIRONMENT` | `sandbox` pour les essais, `live` en production |
| `FEDAPAY_SECRET_KEY` | clé secrète FedaPay |
| `FEDAPAY_WEBHOOK_SECRET` | secret de signature du webhook |
| `PAYMENTS_SANDBOX` | `false` |

## 8. Photos téléversées (stockage)

Le disque de Render est effacé à chaque déploiement : une photo téléversée depuis l'espace de gestion disparaîtrait. Avant d'en ajouter de vraies, utiliser un stockage compatible S3, par exemple Supabase Storage :

1. Supabase → **Storage** → **New bucket** `harmony-media`, en cochant **Public bucket**.
2. Supabase → **Project Settings → Storage → S3 access keys** → **New access key**.
3. Dans Render : `MEDIA_DISK=s3`, puis `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` (la clé créée), `AWS_DEFAULT_REGION=eu-central-1`, `AWS_BUCKET=harmony-media`, `AWS_ENDPOINT=https://<référence>.supabase.co/storage/v1/s3`, `AWS_URL=https://<référence>.supabase.co/storage/v1/object/public/harmony-media` et `AWS_USE_PATH_STYLE_ENDPOINT=true`.

Les photos de démonstration sont embarquées dans l'app et ne dépendent pas de ce stockage.

## Variables qui seront ajoutées plus tard

| Étape | Variables |
|---|---|
| SMS (codes de connexion) | Identifiants du prestataire SMS |
| Notifications | Identifiants Firebase (FCM) et jeton WhatsApp Cloud API |

Sur le plan gratuit, aucun processus planifié ne tourne. L'expiration des réservations impayées et le passage des séjours en « terminé » se font donc à la consultation des réservations. En plan payant, ajouter un *Background Worker* Render avec la commande `php artisan schedule:work`.

## Dépannage

| Symptôme | Cause probable |
|---|---|
| Le contrôle de santé de Render échoue dès le démarrage | `APP_KEY` absente ou mal copiée (elle doit commencer par `base64:`). |
| `database: unavailable`, ou erreur de connexion dans les logs Render | Vérifier le `DB_HOST` Neon, le rôle, le nom de base et le port `5432`. Pour l'API, utiliser l'endpoint pooler avec `-pooler` et `DB_SSLMODE=require`. |
| Erreur d'authentification à la base | Vérifier le rôle et son mot de passe dans Neon, puis mettre à jour `DB_PASSWORD` dans Render. |
| L'API répondait puis le premier appel est lent | Render ou Neon a pu mettre le service/compute à l'échelle zéro après inactivité ; vérifier les journaux et les limites du plan. |
| Les liens générés par l'API sont en `http://` | `APP_URL` n'est pas renseignée. |
