import json
import os
import boto3

sns = boto3.client("sns")
TOPIC_ARN = os.environ["SUBMISSIONS_TOPIC_ARN"]


def lambda_handler(event, context):
    for record in event.get("Records", []):
        if record.get("eventName") != "INSERT":
            continue

        new_image = record.get("dynamodb", {}).get("NewImage", {})

        recipe_name = new_image.get("recipe_name", {}).get("S") or "Unknown Recipe"
        submitter_name = new_image.get("name", {}).get("S") or "Anonymous"

        message = (
            f"New Recipe Submitted!\n\n"
            f"Recipe: {recipe_name}\n"
            f"Submitted by: {submitter_name}"
        )

        sns.publish(
            TopicArn=TOPIC_ARN,
            Subject=f"New Recipe: {recipe_name}",
            Message=message,
        )

    return {"statusCode": 200, "body": json.dumps("Processed stream records")}
