variable "project_id" {
  description = "Google Cloud Project ID"
  type        = string
}

variable "region" {
  description = "Default Google Cloud Region"
  type        = string
  default     = "asia-northeast1"
}

variable "app_name" {
  description = "Application name prefix for resources"
  type        = string
  default     = "serverless-daily-batch"
}

variable "schedule_cron" {
  description = "Cron schedule for Cloud Scheduler (JST)"
  type        = string
  default     = "30 8 * * *"
}

variable "time_zone" {
  description = "Time zone for Cloud Scheduler"
  type        = string
  default     = "Asia/Tokyo"
}

variable "github_repository" {
  description = "GitHub repository in owner/repo format allowed for WIF authentication"
  type        = string
  default     = "workms-1/serverless-daily-batch"
}
