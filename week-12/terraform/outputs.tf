output "vpc_id" {
  description = "ID of the PropertyLite VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnets for the ALB"
  value       = module.vpc.public_subnets
}

output "private_subnet_ids" {
  description = "Private subnets for ECS tasks"
  value       = module.vpc.private_subnets
}

output "public_route_table_ids" {
  description = "Public route table IDs"
  value       = module.vpc.public_route_table_ids
}

output "private_route_table_ids" {
  description = "Private route table IDs"
  value       = module.vpc.private_route_table_ids
}

output "nat_gateway_ids" {
  description = "NAT Gateway IDs"
  value       = module.vpc.natgw_ids
}

output "dynamodb_endpoint_id" {
  description = "DynamoDB Gateway VPC endpoint ID"
  value       = aws_vpc_endpoint.dynamodb.id
}

output "dynamodb_table_name" {
  description = "PropertyLite DynamoDB table name"
  value       = aws_dynamodb_table.properties.name
}

output "dynamodb_table_arn" {
  description = "ARN of the PropertyLite DynamoDB table"
  value       = aws_dynamodb_table.properties.arn
}

output "dynamodb_city_index_name" {
  description = "Index used for city-based property queries"
  value       = "city-index"
}

output "ecs_execution_role_arn" {
  description = "IAM role ARN for ECS infrastructure"
  value       = aws_iam_role.ecs_execution.arn
}

output "ecs_task_role_arn" {
  description = "IAM role ARN for the PropertyLite application"
  value       = aws_iam_role.ecs_task.arn
}

output "alb_security_group_id" {
  description = "Security group ID for the ALB"
  value       = aws_security_group.alb.id
}

output "ecs_security_group_id" {
  description = "Security group ID for ECS tasks"
  value       = aws_security_group.ecs.id
}

output "ecr_repository_name" {
  description = "Name of the PropertyLite ECR repository"
  value       = aws_ecr_repository.property_api.name
}

output "ecr_repository_url" {
  description = "URI used to push PropertyLite container images"
  value       = aws_ecr_repository.property_api.repository_url
}

output "ecr_repository_arn" {
  description = "ARN used for deployment IAM permissions"
  value       = aws_ecr_repository.property_api.arn
}

output "alb_dns_name" {
  description = "Public DNS name of the PropertyLite ALB"
  value       = aws_lb.property_api.dns_name
}

output "application_url" {
  description = "Base URL for the PropertyLite API"
  value       = "http://${aws_lb.property_api.dns_name}"
}

output "alb_arn" {
  description = "Application Load Balancer ARN"
  value       = aws_lb.property_api.arn
}

output "alb_listener_arn" {
  description = "Production HTTP listener ARN"
  value       = aws_lb_listener.http.arn
}

output "blue_target_group_arn" {
  description = "Primary deployment target group"
  value       = aws_lb_target_group.property_api["blue"].arn
}

output "green_target_group_arn" {
  description = "Secondary deployment target group"
  value       = aws_lb_target_group.property_api["green"].arn
}

output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.property_api.name
}

output "ecs_service_name" {
  description = "ECS service name"
  value       = aws_ecs_service.property_api.name
}

output "ecs_task_definition_arn" {
  description = "Initial ECS task definition revision"
  value       = aws_ecs_task_definition.property_api.arn
}

output "cloudwatch_log_group" {
  description = "Application log group"
  value       = aws_cloudwatch_log_group.property_api.name
}

output "github_actions_role_arn" {
  description = "IAM role used by GitHub Actions"
  value       = data.aws_iam_role.github_actions.arn
}

output "cloudwatch_dashboard_name" {
  description = "PropertyLite monitoring dashboard"
  value       = aws_cloudwatch_dashboard.property_api.dashboard_name
}

output "cpu_alarm_name" {
  description = "ECS CPU utilization alarm"
  value       = aws_cloudwatch_metric_alarm.high_cpu.alarm_name
}

output "sns_alert_topic_arn" {
  description = "SNS topic for infrastructure alerts"
  value       = aws_sns_topic.alerts.arn
}

output "alb_production_rule_arn" {
  description = "ALB production traffic routing rule"
  value       = aws_lb_listener_rule.production.arn
}