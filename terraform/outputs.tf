output "gcs_bucket_name" {
  description = "Input CSV GCS bucket name"
  value       = google_storage_bucket.input_bucket.name
}

output "artifact_registry_repo" {
  description = "Artifact Registry repository name"
  value       = google_artifact_registry_repository.app_repo.name
}

output "cloud_run_job_name" {
  description = "Cloud Run Job name"
  value       = google_cloud_run_v2_job.daily_batch.name
}

output "batch_runner_sa_email" {
  description = "Service account email for Cloud Run Job execution"
  value       = google_service_account.batch_runner.email
}

output "github_deployer_sa_email" {
  description = "Service account email for GitHub Actions deployment"
  value       = google_service_account.github_deployer.email
}

output "workload_identity_provider" {
  description = "Workload Identity Provider resource name for GitHub Actions"
  value       = google_iam_workload_identity_pool_provider.github_provider.name
}
