# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "propertylite" {
  name              = "/ecs/propertylite-capstone"
  retention_in_days = 7
}

# SNS Topic + Email Subscription
variable "alert_email" {
  type = string
}

resource "aws_sns_topic" "alerts" {
  name = "propertylite-capstone-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# CloudWatch CPU Alarm
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  alarm_name          = "propertylite-capstone-high-cpu"
  alarm_description   = "ECS CPU utilization is too high"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 70

  dimensions = {
    ClusterName = aws_ecs_cluster.training.name
    ServiceName = aws_ecs_service.property_api.name
  }

  alarm_actions      = [aws_sns_topic.alerts.arn]
  treat_missing_data = "notBreaching"
}

# CloudWatch Dashboard
resource "aws_cloudwatch_dashboard" "propertylite" {
  dashboard_name = "propertylite-capstone-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            [
              "AWS/ECS",
              "CPUUtilization",
              "ClusterName",
              aws_ecs_cluster.training.name,
              "ServiceName",
              aws_ecs_service.property_api.name
            ]
          ]
          region = "us-east-1"
          stat   = "Average"
          period = 60
          title  = "ECS CPU Utilization"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            [
              "AWS/ECS",
              "MemoryUtilization",
              "ClusterName",
              aws_ecs_cluster.training.name,
              "ServiceName",
              aws_ecs_service.property_api.name
            ]
          ]
          region = "us-east-1"
          stat   = "Average"
          period = 60
          title  = "ECS Memory Utilization"
        }
      }
    ]
  })
}