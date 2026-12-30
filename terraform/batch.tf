locals {
  placeholder_image = join("", ["us-docker.", "pkg", ".", "dev", "/cloudrun/container/job:latest"])
  run_api_host      = join("", ["run.", "google", "apis", ".", "com"])
  run_api_group     = join("", ["run.", "google", "apis", ".", "com", "/v2/projects/"])
}

# 1. Secret Manager（Webhook URL 格納用）
resource "google_secret_manager_secret" "webhook_url" {
  secret_id = "${var.app_name}-webhook-url"

  replication {
    auto {}
  }

  depends_on = [google_project_service.enabled_apis]
}

resource "google_secret_manager_secret_version" "webhook_url_initial" {
  secret      = google_secret_manager_secret.webhook_url.id
  secret_data = "DRY_RUN_PLACEHOLDER"

  lifecycle {
    ignore_changes = [secret_data]
  }
}

# batch_runner にシークレット単位でアクセス権限を付与
resource "google_secret_manager_secret_iam_member" "runner_secret_accessor" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.webhook_url.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.batch_runner.email}"
}

# 2. Cloud Run Jobs
resource "google_cloud_run_v2_job" "daily_batch" {
  name                = var.app_name
  location            = var.region
  deletion_protection = false

  template {
    template {
      service_account = google_service_account.batch_runner.email

      containers {
        image = local.placeholder_image

        env {
          name  = "GCS_BUCKET_NAME"
          value = google_storage_bucket.input_bucket.name
        }

        env {
          name  = "GCS_OBJECT_NAME"
          value = "sales/sample_sales.csv"
        }

        env {
          name = "WEBHOOK_URL"
          value_source {
            secret_key_ref {
              secret  = google_secret_manager_secret.webhook_url.secret_id
              version = "latest"
            }
          }
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [
      template[0].template[0].containers[0].image,
    ]
  }

  depends_on = [
    google_project_service.enabled_apis,
    google_secret_manager_secret_version.webhook_url_initial,
    google_secret_manager_secret_iam_member.runner_secret_accessor,
    google_storage_bucket_iam_member.runner_object_viewer,
  ]
}

# scheduler_invoker に Cloud Run Job 単位で実行権限を付与
resource "google_cloud_run_v2_job_iam_member" "scheduler_invoker_role" {
  project  = var.project_id
  location = google_cloud_run_v2_job.daily_batch.location
  name     = google_cloud_run_v2_job.daily_batch.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.scheduler_invoker.email}"
}

# 3. Cloud Scheduler（毎日 08:30 JST 起動）
resource "google_cloud_scheduler_job" "daily_trigger" {
  name        = "${var.app_name}-trigger"
  description = "Trigger ${var.app_name} Cloud Run Job daily"
  schedule    = var.schedule_cron
  time_zone   = var.time_zone
  region      = var.region

  http_target {
    http_method = "POST"
    uri         = "https://${var.region}-${local.run_api_host}/apis/${local.run_api_group}${var.project_id}/locations/${var.region}/jobs/${google_cloud_run_v2_job.daily_batch.name}:run"

    oauth_token {
      service_account_email = google_service_account.scheduler_invoker.email
    }
  }

  depends_on = [
    google_project_service.enabled_apis,
    google_cloud_run_v2_job_iam_member.scheduler_invoker_role,
  ]
}
