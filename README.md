# Site statique Nginx avec Ansible, Kubernetes et K9s

Ansible configure un conteneur Ubuntu qui représente le serveur web. Kubernetes l’exécute comme un Pod; K9s permet d’observer le déploiement, le Pod et le Job Ansible. Docker sert à construire les images. Il ne s’agit pas d’une VM complète.

## Infrastructure cible

Le cluster local Minikube exécute un serveur web Ubuntu/Nginx et un Job temporaire qui contient le contrôleur Ansible.

```text
Navigateur ── localhost:8080 ──> Service Kubernetes nginx-target :80
                                         │
                                  Pod Ubuntu :80 / SSH :22
                                         ▲
                              Job Ansible ┘
```

| Ressource | Rôle |
|---|---|
| Deployment `nginx-target` | Maintient le conteneur Ubuntu cible |
| Service `nginx-target` | Expose HTTP sur le port 80 et SSH sur le port 22 dans le cluster |
| Job `ansible-deploy` | Exécute le playbook deux fois et valide l’idempotence |
| Secret `ansible-ssh-key` | Contient la paire de clés SSH locale générée pour ce déploiement |

L’inventaire Kubernetes est `ansible/inventory/kubernetes.yml`. Le playbook `ansible/playbook.yml` cible le groupe `web` et appelle le rôle `nginx_site`.

## Prérequis

- Docker Desktop avec le moteur Linux
- Minikube, `kubectl`, K9s et le client Windows OpenSSH (`ssh-keygen`)
- PowerShell

Vérifier que Minikube est démarré et que le contexte Kubernetes courant est `minikube` :

```powershell
minikube start
kubectl config current-context
kubectl get nodes
```

## Déployer et inspecter avec K9s

Depuis la racine du dépôt :

```powershell
.\k8s\deploy.ps1
k9s
```

Le script construit les images Docker, les charge dans Minikube, crée le Secret SSH et applique les manifestes Kubernetes. Le Job exécute le playbook deux fois; sa seconde exécution doit afficher `changed=0`. Il vérifie également que la page est servie par Nginx.

Dans K9s, inspecter `:deploy`, `:svc`, `:jobs` et `:pods`. Sélectionner le Pod `nginx-target` pour afficher ses événements ou ses logs. Le Job terminé `ansible-deploy` reste visible jusqu’au prochain déploiement.

Dans un autre terminal PowerShell, publier le site en local et l’ouvrir dans le navigateur :

```powershell
kubectl port-forward service/nginx-target 8080:80
```

Ouvrir <http://localhost:8080>. `Ctrl+C` arrête le port-forward, sans arrêter le Pod.

Déployer de nouveau pour rejouer l’Ansible et remplacer le Job précédent :

```powershell
.\k8s\deploy.ps1
```

Arrêter et supprimer les ressources du projet :

```powershell
kubectl delete -f k8s/target.yaml
kubectl delete job ansible-deploy --ignore-not-found
kubectl delete secret ansible-ssh-key --ignore-not-found
```

La clé SSH privée de développement se trouve dans `docker/.ssh/`, qui est ignoré par Git. Elle est copiée dans un Secret Kubernetes local pour permettre la connexion SSH entre le Job et le Pod. L’utilisateur `deploy` dispose de sudo sans mot de passe dans l’image de laboratoire : **ne pas réutiliser cette configuration en production**.

## Ansible Vault

Le site ne requiert actuellement aucun secret applicatif; aucun secret `ANSIBLE_VAULT_PASSWORD` n’est donc nécessaire pour ce workflow. Si des secrets deviennent nécessaires, les chiffrer avec Ansible Vault et adapter le Job pour monter le mot de passe depuis un Secret Kubernetes. Ne jamais committer un mot de passe en clair.

## GitHub Actions

`.github/workflows/deploy.yml` s’exécute sur les `push`, les pull requests et manuellement. Il crée un cluster Kubernetes éphémère avec Kind, construit et charge les images, exécute le Job, vérifie `changed=0` et contrôle la réponse HTTP. La clé privée est supprimée en fin de job. Aucun secret GitHub Vault n’est requis pour l’application actuelle.

## Playbook

1. Installer Nginx sur le serveur Ubuntu avec le gestionnaire de paquets.
2. Déployer `site/index.html` vers `/var/www/html/index.html`.
3. S’assurer que le service Nginx est démarré et activé.
4. Rejouer le playbook et vérifier qu’il n’entraîne aucun changement.

Les tâches Ansible décrivent l’état souhaité et sont idempotentes.

## Structure

```text
.
├── .github/workflows/deploy.yml
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/kubernetes.yml
│   ├── playbook.yml
│   └── roles/nginx_site/
│       ├── defaults/main.yml
│       └── tasks/main.yml
├── docker/
│   ├── Dockerfile
│   ├── Controller.Dockerfile
│   ├── controller-entrypoint.sh
│   └── target-entrypoint.sh
├── k8s/
│   ├── target.yaml
│   ├── ansible-job.yaml
│   └── deploy.ps1
└── site/index.html
```
