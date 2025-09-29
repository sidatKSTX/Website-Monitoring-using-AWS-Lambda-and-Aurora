# Generate a random ID for unique resource naming
resource "random_id" "unique_id" {
  byte_length = 4
}

# Local value for the postfix
locals {
  postfix = random_id.unique_id.hex
}