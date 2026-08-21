# SCOPE — terraform-azurerm-application-insights-web-test

## Design intent
Manages a single Azure Application Insights availability WebTest. The one resource
`azurerm_application_insights_web_test` is named `this`. The empty call yields an
*active*, retry-enabled `ping` test running at a 5-minute cadence — an availability
test provisioned but left disabled is a silent monitoring gap, so activation is the
default and disabling is the explicit opt-out. This is a standalone primitive: the
resource group, the parent Application Insights component, and any alerting are owned
by sibling modules and consumed by `id` / `name`.

## In scope
- `azurerm_application_insights_web_test` — a single resource named `this`.

## Consumes
| Input | Type | Source module |
|---|---|---|
| `resource_group_name` | `string` | `terraform-azurerm-resource-group` (`name` output) |
| `location` | `string` | caller / parent component region |
| `application_insights_id` | `string` | `terraform-azurerm-application-insights` (`id` output) |

## 🔑 Required Azure RBAC Roles / Permissions
- **Monitoring Contributor** at the target resource group (or a narrower scope that
  grants `Microsoft.Insights/webtests/*`). This is the least-privilege built-in role
  that can create, read, update, and delete WebTests. A broader role such as
  Contributor also works but is not least-privilege.

## Azure Prerequisites
- An existing resource group in a supported US Azure region.
- An existing Application Insights component (its resource ID is a required input); the
  WebTest's `location` must correlate with that component's region.
- The `Microsoft.Insights` resource provider registered on the target subscription
  (API version `2022-06-15`).
- The caller configures the `provider "azurerm" { features {} }` block, auth, and
  subscription; the module declares none of these.

## Emits
| Output | Description | Kind |
|---|---|---|
| `id` | Resource ID of the Application Insights WebTest | Passthrough |
| `name` | Name of the Application Insights WebTest | Passthrough |
| `location` | Azure region the resource is deployed in, in the canonical form Azure uses | Passthrough |
| `synthetic_monitor_id` | The synthetic monitor ID of the WebTest, used to correlate availability results in Application Insights | Passthrough |
| `application_insights_id` | Resource ID of the Application Insights component this WebTest reports into | Passthrough |
| `kind` | The kind of test: "ping" or "multistep", lower-case | Passthrough |
| `geo_locations` | The population tags the test runs from, as stored | Passthrough |
| `geo_location_count` | How many locations the test runs from | Passthrough |
| `frequency` | Interval in seconds between runs: 300, 600 or 900 | Passthrough |
| `test_timeout` | Seconds until a run is marked failed | Passthrough |
| `enabled` | Whether the test is actively running | Passthrough |
| `timeout_exceeds_run_interval` | True when `test_timeout` is greater than or equal to `frequency` — a configuration in which a slow run can still be in flight when the next one is due, so runs overlap | Passthrough |
| `runs_from_fewer_than_five_locations` | True when the test probes from fewer than five geo-locations | Passthrough |
| `collects_nothing_while_disabled` | Always true, and worth stating because the failure is silent | Constant |
| `location_must_match_the_parent_component` | Always true, and unverifiable from here | Constant |
| `configuration_is_unvalidated_xml` | Always true | Constant |
| `every_identifying_argument_is_force_new` | Always true | Constant |

> No plaintext secret is emitted; the resource has no secret-bearing attribute.

## Provider gotchas
- **Force-new fields** (changing any replaces the resource): `name`,
  `resource_group_name`, `location`, `application_insights_id`, `kind`. All are verified
  against the live provider schema.
- `location` must correlate with the parent Application Insights component's region;
  a mismatch is rejected by the platform.
- `frequency` accepts only `300`, `600`, or `900` seconds; `kind` accepts only `ping`
  or `multistep`.
- This Terraform resource corresponds to the Azure "Application Insights Classic Web
  Test"; the Terraform name is retained for backward compatibility.
- The provider will not initialize without a caller-side `features {}` block; that
  belongs to the root module, not here.

## Design decisions
- Per this module suite's single-primary-resource convention, the resource is named
  `this`.
- Per this suite's secure-by-default convention, the empty call produces an active
  (`enabled = true`), retry-enabled (`retry_enabled = true`) test; disabling monitoring
  or turning off retries is an explicit caller opt-out.
- The provider's `timeout` argument (the test's own response timeout) is surfaced as the
  `test_timeout` variable so it is never confused with the universal `timeouts` CRUD
  block.
- These are this module suite's conventions; all argument facts are confirmed against
  the live provider schema.
