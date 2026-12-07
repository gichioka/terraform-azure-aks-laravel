terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.100"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }
  }
}

data "azurerm_client_config" "current" {}

resource "random_pet" "suffix" {
  length    = 1
  separator = ""
}

# ==========================================
# リソースグループ
# ==========================================
resource "azurerm_resource_group" "rg" {
  name     = "rg-aks-laravel-${random_pet.suffix.id}"
  location = "East US"
}

# ==========================================
# Key Vault & シークレット登録
# ==========================================
resource "random_password" "mysql_password" {
  length           = 16
  special          = true
  override_special = "_%@"
}

resource "azurerm_key_vault" "kv" {
  name                        = "kv-akslaravel-${random_pet.suffix.id}"
  location                    = azurerm_resource_group.rg.location
  resource_group_name         = azurerm_resource_group.rg.name
  enabled_for_disk_encryption = true
  tenant_id                   = data.azurerm_client_config.current.tenant_id
  soft_delete_retention_days  = 7
  purge_protection_enabled    = false
  sku_name                    = "standard"
}

resource "azurerm_key_vault_access_policy" "terraform_user" {
  key_vault_id = azurerm_key_vault.kv.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id
  secret_permissions = ["Get", "Set", "List", "Delete", "Purge", "Recover"]
}

# 1. DBパスワードをKey Vaultに保存
resource "azurerm_key_vault_secret" "mysql_password_secret" {
  name         = "mysql-admin-password"
  value        = random_password.mysql_password.result
  key_vault_id = azurerm_key_vault.kv.id
  depends_on   = [azurerm_key_vault_access_policy.terraform_user]
}

# 2. APP_KEYをKey Vaultに保存
resource "azurerm_key_vault_secret" "app_key_secret" {
  name         = "laravel-app-key"
  value        = "base64:PAtMMz89OWUlvIRnOPbJ7hSJNcUAafMw2qnl+dhq/bQ=" 
  key_vault_id = azurerm_key_vault.kv.id
  depends_on   = [azurerm_key_vault_access_policy.terraform_user]
}

# ==========================================
# Azure Database for MySQL
# ==========================================
resource "azurerm_mysql_flexible_server" "mysql" {
  name                   = "mysql-${random_pet.suffix.id}"
  resource_group_name    = azurerm_resource_group.rg.name
  location               = azurerm_resource_group.rg.location
  administrator_login    = "laravel"
  administrator_password = random_password.mysql_password.result
  sku_name               = "B_Standard_B1s"
  version                = "8.0.21" # 安全なバージョン指定
  zone                   = "1"
}

# マイグレーション実行用に「laravel」という空のデータベースを作成
resource "azurerm_mysql_flexible_database" "main" {
  name                = "laravel"
  resource_group_name = azurerm_resource_group.rg.name
  server_name         = azurerm_mysql_flexible_server.mysql.name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}

resource "azurerm_mysql_flexible_server_firewall_rule" "allow_azure_services" {
  name                = "AllowAzureServices"
  resource_group_name = azurerm_resource_group.rg.name
  server_name         = azurerm_mysql_flexible_server.mysql.name
  start_ip_address    = "0.0.0.0"
  end_ip_address      = "0.0.0.0"
}

# ==========================================
# Azure Container Registry (ACR)
# ==========================================
resource "azurerm_container_registry" "acr" {
  name                = "myappacr817263"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  sku                 = "Basic"
  admin_enabled       = true
}

# ==========================================
# Azure Kubernetes Service (AKS)
# ==========================================
resource "azurerm_kubernetes_cluster" "aks" {
  name                = "aks-${random_pet.suffix.id}"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  dns_prefix          = "aks-${random_pet.suffix.id}"

  default_node_pool {
    name       = "default"
    node_count = 2
    vm_size    = "Standard_D2s_v4"
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin      = "kubenet"
    load_balancer_sku = "standard"
  }

  key_vault_secrets_provider {
    secret_rotation_enabled = true
  }

  workload_identity_enabled = true
  oidc_issuer_enabled       = true
}

# ==========================================
# Workload Identity (Key Vault アクセス権)
# ==========================================
resource "azurerm_user_assigned_identity" "laravel_identity" {
  name                = "id-laravel-${random_pet.suffix.id}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
}

resource "azurerm_key_vault_access_policy" "laravel_kv_policy" {
  key_vault_id = azurerm_key_vault.kv.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_user_assigned_identity.laravel_identity.principal_id
  secret_permissions = ["Get", "List"]
}

resource "azurerm_federated_identity_credential" "laravel_fic" {
  name                = "fic-laravel-${random_pet.suffix.id}"
  resource_group_name = azurerm_resource_group.rg.name
  audience            = ["api://AzureADTokenExchange"]
  issuer              = azurerm_kubernetes_cluster.aks.oidc_issuer_url
  parent_id           = azurerm_user_assigned_identity.laravel_identity.id
  subject             = "system:serviceaccount:default:laravel-workload-identity-sa"
}

# ==========================================
# Outputs (K8sマニフェストに必要な情報)
# ==========================================
output "aks_cluster_name" { value = azurerm_kubernetes_cluster.aks.name }
output "mysql_server_fqdn" { value = azurerm_mysql_flexible_server.mysql.fqdn }
output "key_vault_name" { value = azurerm_key_vault.kv.name }
output "azure_tenant_id" { value = data.azurerm_client_config.current.tenant_id }
output "workload_identity_client_id" { value = azurerm_user_assigned_identity.laravel_identity.client_id }