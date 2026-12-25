terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  tags = { project = "FleetEventPipeline" }
}

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "random_password" "db" {
  length  = 32
  special = false
}

# Everything lives in this group, so deleting it removes everything.
resource "azurerm_resource_group" "this" {
  name     = "rg-fleet-events-${random_string.suffix.result}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_consumption_budget_resource_group" "this" {
  name              = "fleet-events"
  resource_group_id = azurerm_resource_group.this.id
  amount            = var.budget_usd
  time_grain        = "Monthly"

  time_period {
    start_date = var.budget_start
  }

  dynamic "notification" {
    for_each = [50, 100]
    content {
      operator       = "GreaterThan"
      threshold      = notification.value
      contact_emails = [var.alert_email]
    }
  }
}

resource "azurerm_postgresql_flexible_server" "this" {
  name                          = "pg-fleet-${random_string.suffix.result}"
  resource_group_name           = azurerm_resource_group.this.name
  location                      = azurerm_resource_group.this.location
  version                       = "16"
  sku_name                      = var.db_sku
  storage_mb                    = 32768
  administrator_login           = "fleet"
  administrator_password        = random_password.db.result
  public_network_access_enabled = true
  tags                          = local.tags

  lifecycle {
    ignore_changes = [zone]
  }
}

resource "azurerm_postgresql_flexible_server_database" "this" {
  name      = "fleet"
  server_id = azurerm_postgresql_flexible_server.this.id
}

# The computer that runs the ingestion job.
resource "azurerm_postgresql_flexible_server_firewall_rule" "client" {
  name             = "client"
  server_id        = azurerm_postgresql_flexible_server.this.id
  start_ip_address = var.client_ip
  end_ip_address   = var.client_ip
}

# 0.0.0.0 is Azure's notation for "services inside Azure"; the Function needs it.
resource "azurerm_postgresql_flexible_server_firewall_rule" "azure" {
  name             = "azure-services"
  server_id        = azurerm_postgresql_flexible_server.this.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

resource "azurerm_storage_account" "this" {
  name                            = "stfleet${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

resource "azurerm_storage_container" "dead_letter" {
  name               = "dead-letter"
  storage_account_id = azurerm_storage_account.this.id
}

resource "azurerm_storage_container" "function_code" {
  name               = "function-code"
  storage_account_id = azurerm_storage_account.this.id
}

# Flex Consumption: billed per use, and scales to zero.
resource "azurerm_service_plan" "this" {
  name                = "plan-fleet-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  os_type             = "Linux"
  sku_name            = "FC1"
  tags                = local.tags
}

resource "azurerm_function_app_flex_consumption" "this" {
  name                        = "func-fleet-${random_string.suffix.result}"
  resource_group_name         = azurerm_resource_group.this.name
  location                    = azurerm_resource_group.this.location
  service_plan_id             = azurerm_service_plan.this.id
  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.this.primary_blob_endpoint}${azurerm_storage_container.function_code.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.this.primary_access_key
  runtime_name                = "node"
  runtime_version             = "22"
  instance_memory_in_mb       = 2048
  maximum_instance_count      = 10 # with DB_POOL_MAX, 20 connections: the small database allows 35
  https_only                  = true
  tags                        = local.tags

  site_config {}

  app_settings = {
    DB_DSN      = local.db_dsn
    DB_POOL_MAX = "2"
  }
}

locals {
  db_dsn = "postgresql://fleet:${random_password.db.result}@${azurerm_postgresql_flexible_server.this.fqdn}:5432/fleet?sslmode=require"
}

data "azurerm_function_app_host_keys" "this" {
  name                = azurerm_function_app_flex_consumption.this.name
  resource_group_name = azurerm_resource_group.this.name
}

resource "azurerm_eventgrid_topic" "this" {
  name                = "egt-fleet-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
}

# Azure calls the Function's validation handshake when it creates this, so the code must be uploaded first.
resource "azurerm_eventgrid_event_subscription" "this" {
  count = var.subscribe ? 1 : 0
  name  = "fleet-handler"
  scope = azurerm_eventgrid_topic.this.id

  included_event_types = ["Fleet.GpsPingBatchLanded", "Fleet.GeofenceEventLanded"]

  webhook_endpoint {
    url = "https://${azurerm_function_app_flex_consumption.this.default_hostname}/api/eventgrid?code=${data.azurerm_function_app_host_keys.this.default_function_key}"
  }

  retry_policy {
    max_delivery_attempts = 10
    event_time_to_live    = 60
  }

  storage_blob_dead_letter_destination {
    storage_account_id          = azurerm_storage_account.this.id
    storage_blob_container_name = azurerm_storage_container.dead_letter.name
  }
}
