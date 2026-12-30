resource "google_storage_bucket" "input_bucket" {
  name                        = "${var.project_id}-${var.app_name}-input"
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = true

  depends_on = [google_project_service.enabled_apis]
}

# batch_runner にバケット単位でオブジェクト読み取り権限を付与
resource "google_storage_bucket_iam_member" "runner_object_viewer" {
  bucket = google_storage_bucket.input_bucket.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.batch_runner.email}"
}
