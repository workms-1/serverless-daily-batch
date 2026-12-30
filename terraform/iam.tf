# 1. Cloud Run Jobs 実行用サービスアカウント
resource "google_service_account" "batch_runner" {
  account_id   = "sa-batch-runner"
  display_name = "Batch Runner Service Account"
  description  = "Service account for executing serverless-daily-batch Cloud Run Job"

  depends_on = [google_project_service.enabled_apis]
}

# 2. Cloud Scheduler 起動用サービスアカウント
resource "google_service_account" "scheduler_invoker" {
  account_id   = "sa-scheduler-invoker"
  display_name = "Scheduler Invoker Service Account"
  description  = "Service account for Cloud Scheduler to invoke Cloud Run Job"

  depends_on = [google_project_service.enabled_apis]
}

# 3. GitHub Actions CI/CD デプロイ用サービスアカウント（WIF 連携用・詳細は Issue #4 で設定）
resource "google_service_account" "github_deployer" {
  account_id   = "sa-github-deployer"
  display_name = "GitHub Deployer Service Account"
  description  = "Service account for GitHub Actions CI/CD deployment"

  depends_on = [google_project_service.enabled_apis]
}

# --- IAM 権限付与（最小権限） ---

# batch_runner: Secret Manager のシークレット値読み取り権限（シークレット単位の付与は batch.tf 側で実施）
# batch_runner: GCS バケットのオブジェクト読み取り権限（バケット単位の付与は storage.tf 側で実施）

# github_deployer: Artifact Registry へのイメージプッシュ権限（リポジトリ単位は artifact.tf 側で実施）
# github_deployer: Cloud Run Jobs の更新権限
resource "google_project_iam_member" "deployer_run_developer" {
  project = var.project_id
  role    = "roles/run.developer"
  member  = "serviceAccount:${google_service_account.github_deployer.email}"
}

# github_deployer: batch_runner を Cloud Run Job に割り当てるための Service Account User 権限
resource "google_service_account_iam_member" "deployer_act_as_runner" {
  service_account_id = google_service_account.batch_runner.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.github_deployer.email}"
}
