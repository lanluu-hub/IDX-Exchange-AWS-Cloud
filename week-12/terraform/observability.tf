resource "aws_sns_topic" "alerts" {
  name = "${local.name_prefix}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  alarm_name        = "${local.name_prefix}-high-cpu"
  alarm_description = "ECS service CPU utilization exceeds the configured threshold"

  namespace   = "AWS/ECS"
  metric_name = "CPUUtilization"
  statistic   = "Average"

  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = var.cpu_alarm_threshold

  period              = 60
  evaluation_periods  = 2
  datapoints_to_alarm = 2

  dimensions = {
    ClusterName = aws_ecs_cluster.property_api.name
    ServiceName = aws_ecs_service.property_api.name
  }

  alarm_actions = [
    aws_sns_topic.alerts.arn
  ]

  treat_missing_data = "missing"
}

resource "aws_cloudwatch_dashboard" "property_api" {
  dashboard_name = "${local.name_prefix}-dashboard"

  dashboard_body = jsonencode({
    start          = "-PT1H"
    periodOverride = "inherit"

    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6

        properties = {
          title   = "ECS CPU Utilization"
          region  = var.aws_region
          period  = 60
          stat    = "Average"
          view    = "timeSeries"
          stacked = false

          metrics = [
            [
              "AWS/ECS",
              "CPUUtilization",
              "ClusterName",
              aws_ecs_cluster.property_api.name,
              "ServiceName",
              aws_ecs_service.property_api.name
            ]
          ]

          annotations = {
            horizontal = [
              {
                label = "CPU Alarm Threshold"
                value = var.cpu_alarm_threshold
                color = "#d62728"
              }
            ]
          }
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6

        properties = {
          title  = "ECS Memory Utilization"
          region = var.aws_region
          period = 60
          stat   = "Average"

          metrics = [
            [
              "AWS/ECS",
              "MemoryUtilization",
              "ClusterName",
              aws_ecs_cluster.property_api.name,
              "ServiceName",
              aws_ecs_service.property_api.name
            ]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6

        properties = {
          title  = "ALB Request Count"
          region = var.aws_region
          period = 60
          stat   = "Sum"

          metrics = [
            [
              "AWS/ApplicationELB",
              "RequestCount",
              "LoadBalancer",
              aws_lb.property_api.arn_suffix
            ]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6

        properties = {
          title  = "Healthy Targets"
          region = var.aws_region
          period = 60
          stat   = "Minimum"

          metrics = [
            [
              "AWS/ApplicationELB",
              "HealthyHostCount",
              "LoadBalancer",
              aws_lb.property_api.arn_suffix,
              "TargetGroup",
              aws_lb_target_group.property_api["blue"].arn_suffix,
              {
                label = "Blue"
              }
            ],
            [
              "AWS/ApplicationELB",
              "HealthyHostCount",
              "LoadBalancer",
              aws_lb.property_api.arn_suffix,
              "TargetGroup",
              aws_lb_target_group.property_api["green"].arn_suffix,
              {
                label = "Green"
              }
            ]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 12
        width  = 12
        height = 6

        properties = {
          title  = "Application and ALB HTTP 5XX Errors"
          region = var.aws_region
          period = 60
          stat   = "Sum"

          metrics = [
            [
              "AWS/ApplicationELB",
              "HTTPCode_Target_5XX_Count",
              "LoadBalancer",
              aws_lb.property_api.arn_suffix
            ],
            [
              "AWS/ApplicationELB",
              "HTTPCode_ELB_5XX_Count",
              "LoadBalancer",
              aws_lb.property_api.arn_suffix
            ]
          ]
        }
      },
      {
        type   = "alarm"
        x      = 12
        y      = 12
        width  = 12
        height = 6

        properties = {
          title = "Alarm Status"

          alarms = [
            aws_cloudwatch_metric_alarm.high_cpu.arn
          ]
        }
      }
    ]
  })
}