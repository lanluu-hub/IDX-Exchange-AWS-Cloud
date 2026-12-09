module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.8.0"

  name = "${local.name_prefix}-vpc"
  cidr = var.vpc_cidr

  azs             = var.availability_zones
  public_subnets  = var.public_subnets
  private_subnets = var.private_subnets

  #DNS configuration
  enable_dns_support   = true
  enable_dns_hostnames = true

  # Internet connectivity
  create_igw = true

  # NAT Gateway configuration
  enable_nat_gateway     = true
  single_nat_gateway     = true
  one_nat_gateway_per_az = false

  # Do not automatically assign public IPs
  map_public_ip_on_launch = false

  tags = local.common_tags
}

resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id = module.vpc.vpc_id

  service_name = "com.amazonaws.${var.aws_region}.dynamodb"

  vpc_endpoint_type = "Gateway"

  route_table_ids = module.vpc.private_route_table_ids

  tags = {
    Name = "${local.name_prefix}-dynamodb-endpoint"
  }
}