output "resource_group" {
  value = azurerm_resource_group.this.name
}

output "eventgrid_endpoint" {
  value = azurerm_eventgrid_topic.this.endpoint
}

output "eventgrid_key" {
  value     = azurerm_eventgrid_topic.this.primary_access_key
  sensitive = true
}

output "db_dsn" {
  value     = local.db_dsn
  sensitive = true
}
