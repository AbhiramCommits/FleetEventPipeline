# Runs without an Azure account.
mock_provider "azurerm" {}

variables {
  alert_email  = "alerts@example.com"
  client_ip    = "203.0.113.7"
  budget_start = "2027-01-01T00:00:00Z"
}

run "limits_cost_and_access" {
  command = plan

  assert {
    condition     = azurerm_consumption_budget_resource_group.this.amount == 10
    error_message = "The budget must default to 10 USD."
  }
  assert {
    condition     = azurerm_postgresql_flexible_server.this.sku_name == "B_Standard_B1ms" && azurerm_service_plan.this.sku_name == "FC1"
    error_message = "Use the smallest database and the consumption plan."
  }
  assert {
    condition     = azurerm_postgresql_flexible_server_firewall_rule.client.start_ip_address == azurerm_postgresql_flexible_server_firewall_rule.client.end_ip_address
    error_message = "Only one client address may reach the database."
  }
}

run "rejects_an_open_database" {
  command = plan
  variables {
    client_ip = "0.0.0.0"
  }
  expect_failures = [var.client_ip]
}
