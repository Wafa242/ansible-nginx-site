# Déploiement d’un site statique avec Ansible et Nginx

Projet pédagogique : Ansible configure un hôte Ubuntu dans Docker, installe Nginx et publie le site statique. Le même déploiement est exécuté deux fois dans GitHub Actions afin de vérifier son idempotence.

## Infrastructure cible

Le périmètre actuel est **un seul serveur web** : un conteneur Ubuntu 24.04 qui représente la VM cible. Nginx et le site tournent dans ce conteneur. Le contrôleur Ansible est un conteneur séparé, utilisé uniquement pour exécuter les playbooks.

```text
Navigateur ── HTTP :8080 ──> cible Ubuntu / Nginx :80
                                  ▲
                         SSH :22  │
                                  │
                         contrôleur Ansible
```

| Hôte | Rôle | Accès |
|---|---|---|
| `target` | Ubuntu 24.04, Nginx, fichiers du site | SSH interne, HTTP publié sur `localhost:8080` |
| `controller` | Ansible et client SSH, sans service applicatif | Lancé ponctuellement par Docker Compose |

L’inventaire est `ansible/inventory/docker.yml`. Le playbook `ansible/playbook.yml` cible le groupe `web` et appelle le rôle `nginx_site`.

## Plan des playbooks

1. Vérifier la connexion SSH à l’hôte `web`.
2. Installer Nginx via le gestionnaire de paquets, avec une mise à jour de cache limitée dans le temps.
3. Copier `site/index.html` vers `/var/www/html/index.html` avec des permissions explicites.
4. S’assurer que le service Nginx est démarré et activé au démarrage.
5. Rejouer le playbook et vérifier qu’aucune tâche ne rapporte de changement.

Les tâches sont idempotentes : elles décrivent l’état souhaité et ne modifient pas un hôte déjà conforme.

## Lancer localement avec Docker

Prérequis : Docker Desktop avec le moteur Linux et PowerShell.

```powershell
.\docker\setup.ps1
docker compose -f docker/compose.yml up -d --build target
docker compose -f docker/compose.yml run --rm controller ansible-playbook ansible/playbook.yml
docker compose -f docker/compose.yml run --rm controller ansible-playbook ansible/playbook.yml
```

La deuxième exécution doit afficher `changed=0` pour `nginx_target`. Ouvrir ensuite <http://localhost:8080>.

Arrêter la cible :

```powershell
docker compose -f docker/compose.yml down
```

Les clés SSH de développement sont générées dans `docker/.ssh/`, un dossier ignoré par Git. L’image cible donne à l’utilisateur `deploy` des droits sudo sans mot de passe : **configuration réservée à ce laboratoire local**, pas à un serveur de production.

## Variables et secrets

Les variables configurables du rôle sont définies dans `ansible/roles/nginx_site/defaults/main.yml`. Le site de démonstration n’a pas besoin de mot de passe ni de clé de déploiement persistante : sa clé SSH est générée localement et n’est pas committée.

Pour ajouter un secret, créer le fichier chiffré sans enregistrer le secret en clair :

```powershell
docker compose -f docker/compose.yml run --rm controller ansible-vault create ansible/group_vars/all/vault.yml
```

Ansible demande un mot de passe Vault et ouvre un éditeur. Garder ce mot de passe dans un gestionnaire de secrets, jamais dans Git. Pour exécuter le playbook, le saisir à l’invite :

```powershell
docker compose -f docker/compose.yml run --rm controller ansible-playbook --ask-vault-pass ansible/playbook.yml
```

Pour GitHub Actions, enregistrer le même mot de passe comme secret de dépôt `ANSIBLE_VAULT_PASSWORD`. Le workflow sait l’utiliser sans l’imprimer dans les journaux. Ne committer que le fichier `vault.yml` chiffré, jamais son mot de passe.

## GitHub Actions

`.github/workflows/deploy.yml` s’exécute sur les `push`, les pull requests et manuellement (`workflow_dispatch`). Il construit les images, crée une paire de clés éphémère, applique le playbook deux fois, vérifie `changed=0` à la seconde exécution et contrôle la réponse HTTP. La clé privée est supprimée à la fin du workflow.

## Structure

```text
.
├── .github/workflows/deploy.yml
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/docker.yml
│   ├── playbook.yml
│   └── roles/nginx_site/
│       ├── defaults/main.yml
│       └── tasks/main.yml
├── docker/
│   ├── compose.yml
│   ├── Dockerfile
│   ├── Controller.Dockerfile
│   ├── controller-entrypoint.sh
│   ├── target-entrypoint.sh
│   └── setup.ps1
└── site/index.html
```
