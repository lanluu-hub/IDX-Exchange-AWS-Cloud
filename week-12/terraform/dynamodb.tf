resource "aws_dynamodb_table" "properties" {
  name         = var.dynamodb_table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "L_ListingID"

  attribute {
    name = "L_ListingID"
    type = "S"
  }

  attribute {
    name = "city_normalized"
    type = "S"
  }

  global_secondary_index {
    name            = "city-index"
    projection_type = "ALL"

    key_schema {
      attribute_name = "city_normalized"
      key_type       = "HASH"
    }

    key_schema {
      attribute_name = "L_ListingID"
      key_type       = "RANGE"
    }
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = true
  }

  deletion_protection_enabled = false

  tags = {
    Name = var.dynamodb_table_name
  }
}