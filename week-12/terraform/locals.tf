locals {
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = {
    Project    = var.project_name
    enviroment = var.environment
    ManagedBy  = "Terraform"
    Program    = "IDX-AWS-Cloud-Engineer"
    Week       = "12"
  }
}