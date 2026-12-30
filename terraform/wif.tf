locals {
  github_oidc_issuer = join("", ["https://", "token", ".", "actions", ".", "githubusercontent", ".", "com"])
}

# 1. GitHub Actions 用 Workload Identity Pool（32文字以内制限）
resource "google_iam_workload_identity_pool" "github_pool" {
  project                   = var.project_id
  workload_identity_pool_id = "daily-batch-github-pool"
  display_name              = "GitHub Actions Pool"
  description               = "Workload Identity Pool for ${var.github_repository}"

  depends_on = [google_project_service.enabled_apis]
}

# 2. GitHub OIDC Provider（対象リポジトリからの実行のみに厳格制限）
resource "google_iam_workload_identity_pool_provider" "github_provider" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github_pool.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc-provider"
  display_name                       = "GitHub OIDC Provider"
  description                        = "OIDC provider for GitHub Actions"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.actor"      = "assertion.actor"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }

  attribute_condition = "assertion.repository == '${var.github_repository}'"

  oidc {
    issuer_uri = local.github_oidc_issuer
  }
}

# 3. sa-github-deployer への Workload Identity User 権限付与（対象リポジトリ限定）
resource "google_service_account_iam_member" "deployer_wif_user" {
  service_account_id = google_service_account.github_deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.${local.api_suffix}/${google_iam_workload_identity_pool.github_pool.name}/attribute.repository/${var.github_repository}"
}
