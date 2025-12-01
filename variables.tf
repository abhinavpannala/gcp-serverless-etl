variable "project_id" {
  description = "The ID of the GCP project"
  type        = string
}

variable "region" {
  description = "The GCP region to deploy to"
  type        = string
  default     = "us-central1"
}

variable "bucket_name" {
  description = "The name of the ingestion bucket (must be globally unique)"
  type        = string
}