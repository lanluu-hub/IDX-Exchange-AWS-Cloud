variable "aws_region" {
  description = "AWS region for the capstone infrastructure"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "propertylite"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "production"
}

variable "vpc_cidr" {
  description = "CIDR block for the capstone VPC"
  type        = string
  default     = "10.1.0.0/16"
}

variable "availability_zones" {
  description = "Availability Zones used by the VPC"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "public_subnets" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.1.1.0/24", "10.1.2.0/24"]
}

variable "private_subnets" {
  description = "CIDR blocks for private subnets"
  type        = list(string)
  default     = ["10.1.101.0/24", "10.1.102.0/24"]
}

variable "container_port" {
  description = "PropertyLite application port"
  type        = number
  default     = 8080
}

variable "task_cpu" {
  description = "CPU units allocated to each Fargate task"
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Memory in MiB allocated to each Fargate task"
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Desired number of running ECS tasks"
  type        = number
  default     = 2

  validation {
    condition     = var.desired_count >= 1 && floor(var.desired_count) == var.desired_count
    error_message = "The desired task count must be a positive integer."
  }
}

variable "dynamodb_table_name" {
  description = "DynamoDB table containing sanitized properties"
  type        = string
  default     = "Properties"
}

variable "image_tag" {
  description = "Immutable ECR image tag for the initial ECS deployment"
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{40}$", var.image_tag))
    error_message = "The image tag must be a full Git commit SHA."
  }
}

variable "alert_email" {
  description = "Email address for CloudWatch alarm notifications"
  type        = string
  sensitive   = true
}

variable "cpu_alarm_threshold" {
  description = "ECS CPU utilization alarm threshold"
  type        = number
  default     = 70
}