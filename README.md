# Terraform Azure AKS Laravel

Terraformを使用してMicrosoft Azure上にLaravelアプリケーションの実行環境を構築するInfrastructure as Code（IaC）プロジェクトです。

Azure Kubernetes Service（AKS）を中心に、Azure Container Registry（ACR）、Azure Database for MySQL、Azure Key Vaultを組み合わせたコンテナ実行環境を構築します。

KubernetesのWorkload IdentityとOpenID Connect（OIDC）を利用し、アプリケーションからAzure Key Vaultへ安全にアクセスする構成を実装しています。

## Architecture

```text
                    Microsoft Azure
                           |
                    Resource Group
                           |
          +----------------+----------------+
          |                |                |
         AKS               ACR          Key Vault
          |                |                |
     Kubernetes       Container         Secrets
      Cluster          Images          Management
          |                                 |
          |                          Workload Identity
          |                                 |
          +---------------+-----------------+
                          |
                    Laravel Application
                          |
                  MySQL Flexible Server
                          |
                    Laravel Database
```

## Technologies

| Technology | Description |
|---|---|
| Terraform | Infrastructure as Code |
| Microsoft Azure | Cloud Platform |
| Azure Kubernetes Service (AKS) | Kubernetes Container Orchestration |
| Azure Container Registry (ACR) | Container Image Registry |
| Azure Database for MySQL | Relational Database |
| Azure Key Vault | Secrets Management |
| Azure CNI Overlay | Kubernetes Networking |
| Managed Identity | Passwordless Authentication |
| Workload Identity | Kubernetes Workload Authentication |
| OpenID Connect (OIDC) | Federated Identity Authentication |
| Kubernetes | Container Orchestration |
| Laravel | PHP Application Framework |
| Docker | Containerization |

## Infrastructure Components

### 1. Azure Kubernetes Service (AKS)

- Kubernetes cluster provisioning
- System-assigned Managed Identity
- OIDC issuer enabled
- Workload Identity enabled
- Azure CNI Overlay networking
- Key Vault Secrets Store CSI Driver
- Kubernetes Deployment and Service

### 2. Azure Container Registry (ACR)

- Private container image registry
- Basic SKU
- Administrator account disabled
- AKS Kubelet Identity integration
- AcrPull role assignment

### 3. Azure Database for MySQL

- MySQL Flexible Server
- MySQL 8.0
- Laravel database creation
- Firewall rule configuration

### 4. Azure Key Vault

- MySQL administrator password management
- Laravel APP_KEY management
- Access policy configuration
- Secret retrieval through Workload Identity
- Secret rotation support through CSI Driver

### 5. Workload Identity

- User-assigned Managed Identity
- Federated Identity Credential
- AKS OIDC issuer integration
- Kubernetes ServiceAccount integration
- Microsoft Entra ID authentication
- Key Vault access without storing Azure credentials in application configuration

## Kubernetes Resources

The `k8s-manifest.yaml` file defines the following Kubernetes resources.

| Resource | Description |
|---|---|
| ServiceAccount | Workload Identity integration |
| SecretProviderClass | Azure Key Vault secret integration |
| ConfigMap | Laravel application configuration |
| Job | Laravel database migration |
| Deployment | Laravel application deployment |
| Service | Application access through LoadBalancer |

### Laravel Migration Job

A Kubernetes Job executes Laravel database migrations.

```bash
php artisan migrate --force
```

### Laravel Deployment

The Laravel application runs as a Kubernetes Deployment.

- Container image from Azure Container Registry
- Workload Identity integration
- Key Vault secret injection
- CPU and memory resource requests and limits
- Multiple application replicas

## Project Structure

```text
terraform-azure-aks-laravel/
├── main.tf
├── k8s-manifest.yaml
├── .gitignore
├── .terraform.lock.hcl
└── README.md
```

## Prerequisites

- Azure Subscription
- Azure CLI
- Terraform >= 1.5.0
- kubectl
- Docker
- Laravel application container image

## Deployment

### 1. Azure Login

```bash
az login
```

### 2. Initialize Terraform

```bash
terraform init
```

### 3. Format Terraform Files

```bash
terraform fmt
```

### 4. Validate Terraform Configuration

```bash
terraform validate
```

### 5. Review Infrastructure Changes

```bash
terraform plan
```

### 6. Deploy Azure Infrastructure

```bash
terraform apply
```

### 7. Retrieve Terraform Outputs

```bash
terraform output
```

### 8. Build and Push Docker Image

Authenticate with Azure Container Registry:

```bash
az acr login --name $(terraform output -raw acr_name)
```

Build the Laravel Docker image:

```bash
docker build -t myapp-app:latest .
```

Tag the image:

```bash
docker tag myapp-app:latest \
  $(terraform output -raw acr_login_server)/myapp-app:latest
```

Push the image:

```bash
docker push \
  $(terraform output -raw acr_login_server)/myapp-app:latest
```

### 9. Connect to AKS

```bash
az aks get-credentials \
  --resource-group $(terraform output -raw resource_group_name) \
  --name $(terraform output -raw aks_cluster_name)
```

Check Kubernetes nodes:

```bash
kubectl get nodes
```

### 10. Deploy Kubernetes Resources

Before applying the manifest, update the resource names and identifiers using the Terraform outputs.

```bash
kubectl apply -f k8s-manifest.yaml
```

Check the deployed resources:

```bash
kubectl get pods
kubectl get jobs
kubectl get services
```

## Security Considerations

- Azure Key Vault is used for application secrets.
- ACR administrator authentication is disabled.
- AKS uses Kubelet Identity for ACR image pulls.
- Workload Identity enables passwordless authentication from Kubernetes workloads.
- OIDC federation is configured between AKS and Microsoft Entra ID.
- Kubernetes Secrets are populated through the Secrets Store CSI Driver.
- Terraform state files and sensitive variable files must not be committed to GitHub.

## Cleanup

To delete the provisioned infrastructure:

```bash
terraform destroy
```

Note: Azure Key Vault soft-delete and purge protection may prevent immediate permanent deletion.

## Purpose

This project was created as a hands-on Infrastructure as Code learning project to practice:

- Azure cloud infrastructure provisioning using Terraform
- Kubernetes cluster management with AKS
- Container image management using ACR
- MySQL database integration
- Secure secret management using Azure Key Vault
- Workload Identity and OIDC authentication
- Laravel application deployment on Kubernetes
- Database migration using Kubernetes Jobs

## Author

GitHub: https://github.com/gichioka
