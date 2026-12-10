import json
import os
import uuid
from datetime import datetime, timezone
import boto3

dynamodb = boto3.resource("dynamodb")
s3 = boto3.client("s3")
TABLE_NAME = "shopops-incidents"
BUCKET_NAME = "shopops-incidents-reports"

table = dynamodb.Table(TABLE_NAME)
def lambda_handler(event, context):
    for record in event["Records"]:
        sns_message = record["Sns"]["Message"]
        try:
            alarm_data = json.loads(sns_message)
        except json.JSONDecodeError:
            alarm_data = {"message": sns_message}
        incident_id = str(uuid.uuid4())
        incident = {
            "id": incident_id,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "alarm_name": str(alarm_data.get("AlarmName", "Unknown")),
            "state": str(alarm_data.get("NewStateValue", "UNKNOWN")),
            "reason": str(alarm_data.get("NewStateReason", "")),
            "message": sns_message
        }
        table.put_item(Item=incident)
        report_key = f"incidents/{incident_id}.json"
        s3.put_object(
            Bucket=BUCKET_NAME,
            Key=report_key,
            Body=json.dumps(incident, indent=4),
            ContentType="application/json"
        )
        print(f"Incident saved: {incident_id}")
        print(f"S3 report: {report_key}")
    return {
        "statusCode": 200,
        "body": json.dumps("Incident processed successfully")
    }
