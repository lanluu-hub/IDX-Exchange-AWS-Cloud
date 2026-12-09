import os

import boto3
from boto3.dynamodb.conditions import Key
from flask import Flask, jsonify, request


app = Flask(__name__)

AWS_REGION = os.environ.get("AWS_REGION", "us-east-1")
TABLE_NAME = os.environ.get("DYNAMODB_TABLE", "Properties")
CITY_INDEX = os.environ.get("DYNAMODB_CITY_INDEX", "city-index")

dynamodb = boto3.resource(
    "dynamodb",
    region_name=AWS_REGION,
)

table = dynamodb.Table(TABLE_NAME)

PROPERTY_FIELDS = (
    "L_ListingID",
    "L_City",
    "L_Keyword2",
    "LM_Dec_3",
    "LM_Int2_3",
    "L_SystemPrice",
    "L_Status",
)


def serialize_property(item):
    result = {}

    for field in PROPERTY_FIELDS:
        value = item.get(field)

        if value is None:
            result[field] = ""
        elif field == "LM_Dec_3":
            result[field] = format(value, ".1f")
        else:
            result[field] = str(value)

    return result


def load_properties(city=None, limit=50):
    properties = []

    params = {
        "Limit": limit,
    }

    if city:
        params["IndexName"] = CITY_INDEX
        params["KeyConditionExpression"] = (
            Key("city_normalized").eq(city.lower())
        )

        operation = table.query
    else:
        operation = table.scan

    while len(properties) < limit:
        params["Limit"] = limit - len(properties)

        response = operation(**params)

        properties.extend(response.get("Items", []))

        last_key = response.get("LastEvaluatedKey")

        if not last_key:
            break

        params["ExclusiveStartKey"] = last_key

    return [
        serialize_property(item)
        for item in properties
    ]


@app.route("/health")
def health():
    return jsonify(status="ok", version="1.4")


@app.route("/properties")
def list_properties():
    city = request.args.get("city")

    rows = load_properties(city=city)

    return jsonify(rows)


@app.route("/properties/<listing_id>")
def get_property(listing_id):
    response = table.get_item(
        Key={"L_ListingID": listing_id}
    )

    item = response.get("Item")

    if not item:
        return jsonify(error="not found"), 404

    return jsonify(serialize_property(item))


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)