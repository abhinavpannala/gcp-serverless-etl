# 1. Enable Required APIs
resource "google_project_service" "apis" {
  for_each = toset([
    "cloudfunctions.googleapis.com",
    "run.googleapis.com",
    "artifactregistry.googleapis.com",
    "cloudbuild.googleapis.com",
    "eventarc.googleapis.com"
  ])
  service            = each.key
  disable_on_destroy = false
}

# 2. BigQuery Setup
resource "google_bigquery_dataset" "default" {
  dataset_id = "my_analysis_dataset"
  location   = var.region
}

resource "google_bigquery_table" "default" {
  dataset_id = google_bigquery_dataset.default.dataset_id
  table_id   = "daily_sales"
  deletion_protection = false # For learning purposes only

  # We will let the schema be auto-detected by the code, 
  # but defining the resource ensures Terraform manages the table lifecycle.
}

# 3. Storage Buckets
# The bucket where you drop CSV files
resource "google_storage_bucket" "data_bucket" {
  name     = var.bucket_name
  location = var.region
}

# The bucket to store the Cloud Function source code zip
resource "google_storage_bucket" "source_bucket" {
  name     = "${var.project_id}-gcf-source"
  location = var.region
}

# 4. Zip and Upload Code
data "archive_file" "source_zip" {
  type        = "zip"
  source_dir  = "${path.module}/src"
  output_path = "${path.module}/tmp/function.zip"
}

resource "google_storage_bucket_object" "zip" {
  name   = "source-${data.archive_file.source_zip.output_md5}.zip"
  bucket = google_storage_bucket.source_bucket.name
  source = data.archive_file.source_zip.output_path
}

# 5. Cloud Function (Gen 2)
resource "google_cloudfunctions2_function" "function" {
  name        = "csv-loader-func"
  location    = var.region
  description = "ETL function to load CSVs to BigQuery"

  build_config {
    runtime     = "python310"
    entry_point = "load_gcs_to_bigquery" 
    source {
      storage_source {
        bucket = google_storage_bucket.source_bucket.name
        object = google_storage_bucket_object.zip.name
      }
    }
  }

  service_config {
    max_instance_count = 1
    available_memory   = "256M"
    timeout_seconds    = 60
    environment_variables = {
      BQ_DATASET     = google_bigquery_dataset.default.dataset_id
      BQ_TABLE       = google_bigquery_table.default.table_id
      GCP_PROJECT_ID = var.project_id
    }
  }

  event_trigger {
    trigger_region = var.region
    event_type     = "google.cloud.storage.object.v1.finalized"
    event_filters {
      attribute = "bucket"
      value     = google_storage_bucket.data_bucket.name
    }
  }

  depends_on = [google_project_service.apis]
}