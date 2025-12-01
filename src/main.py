import functions_framework
from google.cloud import bigquery
import os


@functions_framework.cloud_event
def load_gcs_to_bigquery(cloud_event):
    data = cloud_event.data

    event_id = cloud_event["id"]
    event_type = cloud_event["type"]
    bucket_name = data["bucket"]
    file_name = data["name"]
    
    print("Event ID: ", event_id)
    print("Event Type: ", event_type)
    print(f"Processing file: {file_name} from bucket: {bucket_name}")

    #CONFIG
    dataset_id = os.environ.get("BQ_DATASET", 'my_analysis_dataset')
    table_id = os.environ.get("BQ_TABLE", 'daily_sales')
    project_id = os.environ.get("GCP_PROJECT_ID")


    # Initialize BigQuery client
    bq_client = bigquery.Client()

    table_ref = f"{project_id}.{dataset_id}.{table_id}"
    uri = f"gs://{bucket_name}/{file_name}"

    job_config = bigquery.LoadJobConfig(
        autodetect = True,
        source_format = bigquery.SourceFormat.CSV,
        skip_leading_rows = 1,
        write_disposition = bigquery.WriteDisposition.WRITE_APPEND,
    )    

    try:
        load_job = bq_client.load_table_from_uri(
            uri,
            table_ref,
            job_config = job_config
        )

        load_job.result()

        destination_table = bq_client.get_table(table_ref)
        print(f"Loaded {destination_table.num_rows} rows to {table_ref}")

    except Exception as e:
        print(f"Error loading file {file_name}: {str(e)}")
        raise e
        
