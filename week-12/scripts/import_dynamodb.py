import argparse
import json
import re
from decimal import Decimal
from pathlib import Path

import boto3


EXPECTED_FIELDS = {
    "L_ListingID",
    "L_City",
    "L_Keyword2",
    "LM_Dec_3",
    "LM_Int2_3",
    "L_SystemPrice",
    "L_Status",
}


def load_properties(path):
    with path.open(encoding="utf-8") as file:
        for line in file:
            yield json.loads(line, parse_float=Decimal)


def validate_dataset(path):
    seen_ids = set()

    for item in load_properties(path):
        if set(item) != EXPECTED_FIELDS:
            raise ValueError("Unexpected dataset schema")

        listing_id = item["L_ListingID"]

        if not re.fullmatch(r"R1[0-9]{5}", listing_id):
            raise ValueError("Invalid synthetic listing ID")

        if listing_id in seen_ids:
            raise ValueError("Duplicate listing ID")

        seen_ids.add(listing_id)

    if not seen_ids:
        raise ValueError("Dataset is empty")

    return len(seen_ids)


def prepare_item(item):
    city = item.get("L_City")

    if city and city.strip():
        item["city_normalized"] = city.lower()

    return item


def import_properties(path, table_name, region):
    dynamodb = boto3.resource(
        "dynamodb",
        region_name=region,
    )

    table = dynamodb.Table(table_name)
    count = 0

    with table.batch_writer() as batch:
        for item in load_properties(path):
            batch.put_item(Item=prepare_item(item))
            count += 1

            if count % 5000 == 0:
                print(f"Queued {count:,} records")

    print(f"Successfully imported {count:,} records")


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--file", type=Path, required=True)
    parser.add_argument("--table", default="Properties")
    parser.add_argument("--region", default="us-east-1")
    parser.add_argument("--execute", action="store_true")

    args = parser.parse_args()

    count = validate_dataset(args.file)
    print(f"Validated {count:,} records")

    if not args.execute:
        print("Dry run complete. No AWS resources modified.")
        return

    import_properties(
        args.file,
        args.table,
        args.region,
    )


if __name__ == "__main__":
    main()