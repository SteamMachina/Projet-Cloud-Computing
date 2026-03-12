# Projet Cloud Computing

L'objectif du projet est de mettre en place une infrastructure cloud complète en utilisant Terraform afin d’automatiser :
- la création d’une machine virtuelle
- la configuration d’un stockage cloud

Le projet peut être réalisé sur AWS, Azure ou Google Cloud Platform (GCP).

## Architecture

- **VM Linux** (Ubuntu 22.04) avec Flask démarré comme service systemd
- **Azure Blob Storage** pour stocker les fichiers
- **NSG** ouvrant les ports 22 (SSH) et 5000 (Flask)
- **Cloud-init** pour provisionner automatiquement la VM au boot

## Prérequis

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.0
- [Azure CLI](https://learn.microsoft.com/fr-fr/cli/azure/install-azure-cli) connecté (`az login`)
- Une clé SSH dans `~/.ssh/id_rsa.pub`

## Installation

### 1. Créer le fichier des variables sensibles

```bash
cat > terraform.tfvars <<EOF
subscription_id      = "<votre-subscription-id>"
admin_password       = "<mot-de-passe-vm>"
storage_account_name = "<nom-unique-storage>"
EOF
```

### 3. Initialiser et déployer

```bash
terraform init
terraform plan
terraform apply
```

À la fin du `apply`, les outputs affichent les URLs :

```
flask_url             = "http://<ip>:5000"
flask_files_url       = "http://<ip>:5000/files"
ssh_command           = "ssh testadmin@<ip>"
storage_blob_endpoint = "https://<storage>.blob.core.windows.net/"
```

> Le backend Flask démarre automatiquement via cloud-init (~2 minutes après la création de la VM).

## Utilisation de l'API

### Lister les fichiers

```bash
curl http://<ip>:5000/files
```

### Uploader un fichier

```bash
curl -X POST http://<ip>:5000/files/monFichier.txt -d "contenu du fichier"
```

### Télécharger un fichier

```bash
curl http://<ip>:5000/files/monFichier.txt
```

### Générer une URL SAS (accès temporaire 1h)

```bash
curl http://<ip>:5000/files/monFichier.txt/sas
# Retourne : {"sas_url": "https://..."}
```

## Vérifier le bon fonctionnement

```bash
# Statut du service Flask sur la VM
ssh testadmin@<ip> "sudo systemctl status flask"

# Logs Flask
ssh testadmin@<ip> "sudo journalctl -u flask -n 50"

# Vérifier les fichiers dans le storage via Azure CLI
az storage blob list \
  --account-name <storage_account_name> \
  --container-name content \
  --output table
```

## Suppression de l'infrastructure

```bash
terraform destroy
```

> Le disque OS (`myosdisk1`) n'est pas supprimé automatiquement. Supprimer manuellement si besoin :
> ```bash
> az disk delete --resource-group example-resources --name myosdisk1 --yes
> ```

## Variables

| Variable | Description | Sensible |
|---|---|---|
| `subscription_id` | ID de la subscription Azure | Oui |
| `admin_password` | Mot de passe admin de la VM | Oui |
| `storage_account_name` | Nom du compte de stockage (unique globalement) | Oui |
| `location` | Région Azure | Non (défaut: `francecentral`) |
| `resource_group_name` | Nom du resource group | Non (défaut: `example-resources`) |
| `vm_size` | Taille de la VM | Non (défaut: `Standard_B2s_v2`) |
| `admin_username` | Nom d'utilisateur admin | Non (défaut: `testadmin`) |
| `container_name` | Nom du container Blob | Non (défaut: `content`) |
