# -----------------------------------------------------------------------------
# Primary identity (all force-new — see Architecture Notes)
# -----------------------------------------------------------------------------

variable "name" {
  type        = string
  description = <<-DESC
    Name of the Application Insights WebTest. Force-new: changing this replaces
    the resource. Must be unique within the resource group.
  DESC
}

variable "resource_group_name" {
  type        = string
  description = <<-DESC
    Name of an existing resource group that will hold the WebTest. This module
    references the resource group; it does not create it. Force-new: changing
    this replaces the resource.
  DESC
}

variable "location" {
  type        = string
  description = <<-DESC
    Azure region for the WebTest resource itself. Force-new: changing this replaces the resource, and
    the force-new comes from the provider's shared location helper rather than this resource's own
    schema, so it does not appear in a search of the resource file for `ForceNew`.

    THIS IS NOT WHERE THE TEST RUNS FROM. The probes originate from the population tags in
    `geo_locations`; this argument only says where the WebTest record lives. Confusing the two produces
    a test that runs from nowhere near where the author intended, with no error at any stage.

    The provider documents that it "needs to correlate with location of parent resource
    (azurerm_application_insights)" and enforces that nowhere — no schema check, no CustomizeDiff. This
    module cannot see the component's region either, so a mismatch applies cleanly and the test simply
    does not report where it is expected to. Pass the parent's `location` output rather than a literal.

    This library targets US Azure regions (for example "eastus", "eastus2", "westus2", "centralus").
  DESC
}

variable "application_insights_id" {
  type        = string
  description = <<-DESC
    Resource ID of the Application Insights component the WebTest reports into — for example the `id`
    output of the `terraform-azurerm-application-insights` sibling module. Force-new: changing this
    replaces the resource.

    Shape:
      /subscriptions/{sub}/resourceGroups/{rg}/providers/Microsoft.Insights/components/{component}

    The results of this test are only visible through that component. A WebTest pointed at the wrong
    component still runs and still costs money; its availability data simply appears somewhere nobody
    is looking, which is indistinguishable from a test that is working and reporting no failures.
  DESC

  validation {
    condition = can(regex(
      "(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Insights/components/[^/]+$",
    var.application_insights_id))
    error_message = "application_insights_id must be an Application Insights COMPONENT Resource ID ending at the component, e.g. \"/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Insights/components/<name>\". The check is anchored, so a child ID beneath the component is refused; it is case-insensitive because the provider's ID parser matches path segments that way."
  }
}

# -----------------------------------------------------------------------------
# Required test definition
# -----------------------------------------------------------------------------

variable "geo_locations" {
  type        = list(string)
  description = <<-DESC
    One or more geo-location population tags to physically run the test from,
    giving global coverage for availability of your endpoint. At least one is
    required. Use the Azure availability-test location population tags
    (e.g. "us-tx-sn1-azr", "us-il-ch1-azr", "us-ca-sjc-azr", "us-va-ash-azr").
    Running from three or more locations is recommended so a single-region
    network blip does not raise a false alert.
  DESC

  validation {
    condition     = length(var.geo_locations) >= 1
    error_message = "geo_locations must contain at least one population tag. The provider enforces MinItems: 1 on this field, and MinItems is INVISIBLE in the binary schema — a module that defaulted the list to [] and rendered it unconditionally would fail with \"requires 1 item minimum, but config has only 0\" at plan, with nothing offline predicting it."
  }

  validation {
    condition     = alltrue([for g in var.geo_locations : length(trimspace(g)) > 0])
    error_message = "geo_locations entries must be non-empty. The provider applies StringIsNotEmpty to each element."
  }

  validation {
    condition = length(var.geo_locations) == length(distinct([
      for g in var.geo_locations : lower(replace(g, " ", ""))
    ]))
    error_message = "geo_locations must not repeat a location. The provider normalises these values on read (a StateFunc and a DiffSuppressFunc both apply location normalisation), so two spellings of the same population tag collapse into one and leave a plan diff that never settles."
  }
}

variable "configuration" {
  type        = string
  description = <<-DESC
    XML WebTest configuration specification. For a `ping` test this defines the single request: the URL,
    the method, and the expected status code.

    IT IS PASSED STRAIGHT THROUGH AND VALIDATED BY NOTHING. The provider applies no schema to this
    string, no well-formedness check, and no validation of the URL, method or status code inside it.
    Its only special handling is an XML-aware diff suppressor, so a semantically identical document
    formatted differently will not show as drift - and equally, a malformed one is not caught until
    Azure rejects it at apply. There is nothing offline that can tell you this XML is wrong.

    That is the strongest argument for `terraform-azurerm-application-insights-standard-web-test`
    instead, which replaces this string with a structured `request` block whose fields the provider can
    actually check. Prefer it for new work.

    Use HTTPS endpoints so the probe exercises the encrypted path. A WebTest configuration carries no
    secret material and must not embed credentials - it is stored in Terraform state and readable by
    anyone with state access. Provide the XML inline as a heredoc, or via `file()`.

    When writing it inline, remember that a dollar sign followed by a brace is INTERPOLATED by Terraform
    before the XML ever reaches the provider. Double the dollar sign to escape it. This bites hardest in
    a WebTest that probes a URL containing a templated path segment.
  DESC

  validation {
    condition     = length(trimspace(var.configuration)) > 0
    error_message = "configuration must not be empty. The provider requires the argument but applies no validation to its contents, so this is the only offline check possible - a malformed or semantically wrong WebTest XML is rejected by Azure at apply, not here."
  }
}

# -----------------------------------------------------------------------------
# Optional — secure/sensible defaults baked in
# -----------------------------------------------------------------------------

variable "kind" {
  type        = string
  default     = "ping"
  description = <<-DESC
    The kind of WebTest. One of "ping" (a single-request availability probe, the default) or
    "multistep". Force-new: changing this replaces the resource.

    LOWER-CASE, and that is not a house convention — it is the provider's. Its check is case-sensitive
    against the SDK's own constants, which are the lower-case strings `"ping"` and `"multistep"`. This
    is the opposite convention from the Key Vault access-policy permissions in this suite, which are
    capitalised, and from most Azure enums. Do not carry the habit between them.

    THE SDK DEFINES A THIRD KIND, `"standard"`, THAT THIS RESOURCE WILL NOT ACCEPT. Standard web tests
    are a separate Terraform resource with a structured `request` block instead of raw XML — see
    `terraform-azurerm-application-insights-standard-web-test`. Prefer that for new work: it is the
    shape Azure documents going forward, and it does not require hand-written XML.
  DESC

  validation {
    condition     = contains(["ping", "multistep"], var.kind)
    error_message = "kind must be exactly \"ping\" or \"multistep\", LOWER-CASE — the provider's check is case-sensitive against the SDK's own lower-case constants, so \"Ping\" is refused. The SDK's third kind, \"standard\", belongs to the separate azurerm_application_insights_standard_web_test resource and is refused here."
  }
}

variable "frequency" {
  type        = number
  default     = 300
  description = <<-DESC
    Interval in seconds between test runs. One of 300 (5 minutes, the default),
    600 (10 minutes), or 900 (15 minutes).
  DESC

  validation {
    condition     = contains([300, 600, 900], var.frequency)
    error_message = "frequency must be one of: 300, 600, 900 (seconds)."
  }
}

variable "test_timeout" {
  type        = number
  default     = 30
  description = <<-DESC
    Seconds until the test times out and is marked failed. Maps to the provider's `timeout` argument.
    Defaults to 30, which is the provider's own default.

    Distinct from the operational `timeouts` block below, which governs Terraform CRUD durations. The
    two are unrelated and are easy to confuse, which is why this module renames the resource argument
    rather than carrying two things called "timeout".

    THE PROVIDER PUBLISHES NO RANGE FOR THIS FIELD AND ENFORCES NONE. Its schema entry is a bare
    optional integer with no ValidateFunc, and the registry documentation says only "Seconds until this
    WebTest will timeout and fail. Default is `30`." An earlier version of this module refused anything
    above 120 — a bound Azure applies but the provider does not publish, which made the module reject
    values the provider accepts and, because a failed validation blocks `terraform destroy` too, would
    have stranded any test already carrying one. Only the shape is checked here; the service limit is
    documented rather than enforced.

    Setting this above the `frequency` interval is accepted by everything and is almost certainly a
    mistake: a test that can run longer than the gap between runs overlaps itself.
  DESC

  validation {
    condition     = var.test_timeout > 0 && floor(var.test_timeout) == var.test_timeout
    error_message = "test_timeout must be a whole number of seconds greater than zero. This is a shape check only — the provider applies no ValidateFunc to this field and publishes no upper bound, so any service limit is enforced by Azure at apply rather than here."
  }
}

variable "enabled" {
  type        = bool
  default     = true
  description = <<-DESC
    Whether the test is actively monitored. Defaults to true so the empty call yields an ACTIVE
    availability test - note the provider itself has no default here, leaving the field null, so this
    module is making a deliberate choice rather than restating one.

    A DISABLED TEST IS A SILENT MONITORING GAP, and it is the most dangerous state this resource has.
    It still exists, still appears in the portal, and is still billed - it simply never probes. So it
    raises no alert, and a dashboard showing no failures is showing NO DATA rather than good health.
    Nothing in Terraform or Azure distinguishes those two readings; the module emits
    `collects_nothing_while_disabled` so a composition can at least assert against it.

    Set to false only to stage a test you intend to enable shortly.
  DESC
}

variable "retry_enabled" {
  type        = bool
  default     = true
  description = <<-DESC
    Whether a failed run is retried before the test is reported as failed. Defaults to true, which
    suppresses false-positive alerts from transient network blips. The provider leaves this field null
    by default, so the choice is this module's.

    Retry and `geo_locations` solve the same problem from opposite ends and are worth reasoning about
    together: retry absorbs a transient failure in TIME, multiple locations absorb one in SPACE. Neither
    alone is sufficient - a single-location test with retry enabled will still alert on a regional
    network problem, because every retry runs from the same place.

    Set to false only when the first failure genuinely should alert immediately, and only alongside
    enough geo-locations that a single-region blip cannot cause it.
  DESC
}

variable "description" {
  type        = string
  default     = null
  description = <<-DESC
    Optional human-readable description of the test's purpose.
  DESC
}

# -----------------------------------------------------------------------------
# Universal tail
# -----------------------------------------------------------------------------

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags applied to the WebTest."
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default     = null
  description = <<-DESC
    Operational timeouts for Terraform CRUD actions (create/read/update/delete),
    e.g. "30m". Governs how long Terraform waits on each operation; unrelated to
    the WebTest's own response `test_timeout`.
  DESC
}
