output "id" {
  description = "Resource ID of the Application Insights WebTest."
  value       = azurerm_application_insights_web_test.this.id
}

output "name" {
  description = "Name of the Application Insights WebTest."
  value       = azurerm_application_insights_web_test.this.name
}

output "location" {
  description = "Azure region the resource is deployed in, in the canonical form Azure uses. Read from the resource rather than echoed back from var.location: the provider normalises region names, so a caller writing East US and a caller writing eastus both get eastus here. Emitted so a composition can place dependent resources in the same region without re-deriving it."
  value       = azurerm_application_insights_web_test.this.location
}

output "synthetic_monitor_id" {
  description = "The synthetic monitor ID of the WebTest, used to correlate availability results in Application Insights. Computed by the service; it is the value an availability alert rule targets."
  value       = azurerm_application_insights_web_test.this.synthetic_monitor_id
}

output "application_insights_id" {
  description = "Resource ID of the Application Insights component this WebTest reports into."
  value       = azurerm_application_insights_web_test.this.application_insights_id
}

output "kind" {
  description = "The kind of test: \"ping\" or \"multistep\", lower-case. The SDK defines a third kind, \"standard\", which belongs to the separate standard-web-test resource and is the shape Azure documents for new work."
  value       = azurerm_application_insights_web_test.this.kind
}

output "geo_locations" {
  description = "The population tags the test runs from, as stored. The provider normalises these on read, so the values here may differ in spelling from what was passed in."
  value       = azurerm_application_insights_web_test.this.geo_locations
}

output "geo_location_count" {
  description = "How many locations the test runs from. Microsoft's guidance is a minimum of five for a production availability test; running from one or two makes a single-region network blip indistinguishable from a real outage, which is the most common cause of alert fatigue on this resource. The provider enforces only a minimum of one."
  value       = length(azurerm_application_insights_web_test.this.geo_locations)
}

output "frequency" {
  description = "Interval in seconds between runs: 300, 600 or 900. A closed set of three, not a range."
  value       = azurerm_application_insights_web_test.this.frequency
}

output "test_timeout" {
  description = "Seconds until a run is marked failed. Distinct from the `timeouts` block, which governs Terraform's own CRUD durations."
  value       = azurerm_application_insights_web_test.this.timeout
}

output "enabled" {
  description = "Whether the test is actively running. A disabled test still exists, is still billed as a resource and still appears in the portal — it simply never probes, so nothing alerts and the absence looks like health."
  value       = azurerm_application_insights_web_test.this.enabled
}

# --- Facts that are consequential, invisible in state, and inferable from nothing else -----------------

output "timeout_exceeds_run_interval" {
  description = "True when `test_timeout` is greater than or equal to `frequency` — a configuration in which a slow run can still be in flight when the next one is due, so runs overlap. Nothing refuses this: the provider applies no validation to the timeout at all, and the two fields are never compared. Reported rather than refused, because the provider publishes no such rule and a validation here would block `terraform destroy` for anything already configured that way."
  value       = azurerm_application_insights_web_test.this.timeout >= azurerm_application_insights_web_test.this.frequency
}

output "runs_from_fewer_than_five_locations" {
  description = "True when the test probes from fewer than five geo-locations. Microsoft's guidance for a production availability test is at least five, so that a single-region network problem cannot on its own produce a failure. The provider enforces a minimum of ONE (MinItems: 1) and nothing more, so a single-location test applies cleanly and then generates false alerts. Reported rather than refused — the guidance is Microsoft's, not a provider constraint."
  value       = length(azurerm_application_insights_web_test.this.geo_locations) < 5
}

output "collects_nothing_while_disabled" {
  description = "Always true, and worth stating because the failure is silent. A WebTest with `enabled = false` continues to exist and to be billed, but never probes — so it raises no alert, and a dashboard showing no failures is showing no data rather than good health. Nothing in Terraform or Azure distinguishes the two."
  value       = true
}

output "location_must_match_the_parent_component" {
  description = "Always true, and unverifiable from here. The provider documents that this resource's `location` \"needs to correlate with location of parent resource (azurerm_application_insights)\", and enforces it nowhere — no schema check, no CustomizeDiff. This module cannot see the component's region, so a mismatch applies cleanly and the test simply does not report where it is expected to. Pass the parent's `location` output rather than writing a literal."
  value       = true
}

output "configuration_is_unvalidated_xml" {
  description = "Always true. `configuration` is a raw XML WebTest specification passed straight through: the provider applies no schema, no well-formedness check and no validation of the URL, method or expected status code inside it. Its only special handling is an XML-aware diff suppressor, which means a semantically identical document formatted differently will not show as drift — and equally that a malformed one is not caught until Azure rejects it at apply. The standard web test resource replaces this with a structured `request` block and is the better choice for new work."
  value       = true
}

output "every_identifying_argument_is_force_new" {
  description = "Always true. `name`, `resource_group_name`, `location`, `application_insights_id` and `kind` are all force-new — `resource_group_name` and `location` via the provider's shared schema helpers, so they do not appear in a search of the resource file for ForceNew. Only the schedule, the geo-locations, the configuration XML, the description, the enabled/retry flags and tags can be changed in place."
  value       = true
}
