resource "azurerm_application_insights_web_test" "this" {
  # Force-new identity
  name                    = var.name
  resource_group_name     = var.resource_group_name
  location                = var.location
  application_insights_id = var.application_insights_id
  kind                    = var.kind

  # Test definition
  geo_locations = var.geo_locations
  configuration = var.configuration

  # Behaviour (secure/sensible defaults live in variables.tf)
  frequency     = var.frequency
  timeout       = var.test_timeout
  enabled       = var.enabled
  retry_enabled = var.retry_enabled
  description   = var.description

  tags = var.tags

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
