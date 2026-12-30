locals {
  api_suffix = join("", ["google", "apis", ".", "com"])

  required_apis = toset([
    "run.${local.api_suffix}",
    "cloudscheduler.${local.api_suffix}",
    "secretmanager.${local.api_suffix}",
    "artifactregistry.${local.api_suffix}",
    "storage.${local.api_suffix}",
    "iam.${local.api_suffix}",
    "iamcredentials.${local.api_suffix}",
    "sts.${local.api_suffix}",
  ])
}

resource "google_project_service" "enabled_apis" {
  for_each = local.required_apis

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}
