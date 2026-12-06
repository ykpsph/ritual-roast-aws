/*
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sns_topic_subscription
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sns_topic
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm
*/

resource "aws_sns_topic" "alerts" {
    name = "${local.name_prefix}-alerts"
}

resource "aws_sns_topic_subscription" "email_alert" {
    topic_arn = aws_sns_topic.alerts.arn
    protocol  = "email"
    endpoint  = var.alert_email
}

# AddRecipe lambda errors alarm
resource "aws_cloudwatch_metric_alarm" "add_recipe_errors" {
  alarm_name                = "${local.name_prefix}-add-recipe-errors"
  comparison_operator       = "GreaterThanThreshold"
  evaluation_periods        = 1
  metric_name               = "Errors"
  namespace                 = "AWS/Lambda"
  period                    = 60
  statistic                 = "Sum"
  threshold                 = 0
  alarm_description         = "Errors detected in AddRecipe Lambda function."
  treat_missing_data        = "notBreaching"

    dimensions = {
        FunctionName = aws_lambda_function.add_recipe.function_name
    }
    alarm_actions = [aws_sns_topic.alerts.arn]
    ok_actions    = [aws_sns_topic.alerts.arn]
}

# GetRecipe lambda errors alarm
resource "aws_cloudwatch_metric_alarm" "get_recipe_errors" {
  alarm_name          = "${local.name_prefix}-get-recipe-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "Errors detected in GetRecipe Lambda function."
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.get_recipe.function_name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

# API Gateway 5XX errors alarm
resource "aws_cloudwatch_metric_alarm" "api_5xx_errors" {
  alarm_name          = "${local.name_prefix}-api-5xx-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "5XXError"
  namespace           = "AWS/ApiGateway"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "API Gateway returned 5XX errors."
  treat_missing_data  = "notBreaching"

  dimensions = {
    ApiName = aws_api_gateway_rest_api.this.name
    Stage   = "prod"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

# API Gateway latency alarm (> 2s)
resource "aws_cloudwatch_metric_alarm" "api_latency" {
  alarm_name          = "${local.name_prefix}-api-high-latency"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Latency"
  namespace           = "AWS/ApiGateway"
  period              = 60
  extended_statistic  = "p95"
  threshold           = 2000
  alarm_description   = "API Gateway latency exceeded 2 seconds."
  treat_missing_data  = "notBreaching"

  dimensions = {
    ApiName = aws_api_gateway_rest_api.this.name
    Stage   = "prod"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

# DynamoDB system errors alarm
resource "aws_cloudwatch_metric_alarm" "dynamodb_system_errors" {
  alarm_name          = "${local.name_prefix}-dynamodb-system-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "SystemErrors"
  namespace           = "AWS/DynamoDB"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "System errors occurred on the DynamoDB table."
  treat_missing_data  = "notBreaching"

  dimensions = {
    TableName = aws_dynamodb_table.recipes.name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

# DynamoDB throttled requests alarm
resource "aws_cloudwatch_metric_alarm" "dynamodb_throttled" {
  alarm_name          = "${local.name_prefix}-dynamodb-throttled-requests"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ThrottledRequests"
  namespace           = "AWS/DynamoDB"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "DynamoDB requests are being throttled."
  treat_missing_data  = "notBreaching"

  dimensions = {
    TableName = aws_dynamodb_table.recipes.name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

# SNS topic for recipe submissions
resource "aws_sns_topic" "submissions" {
  name = "${local.name_prefix}-submissions"
}

resource "aws_sns_topic_subscription" "submissions_email" {
  topic_arn = aws_sns_topic.submissions.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# NotifyRecipe Lambda error alarm
resource "aws_cloudwatch_metric_alarm" "notify_recipe_errors" {
  alarm_name          = "${local.name_prefix}-notify-recipe-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  alarm_description   = "Errors detected in NotifyRecipe Lambda function."
  treat_missing_data  = "notBreaching"

  dimensions = {
    FunctionName = aws_lambda_function.notify_recipe.function_name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

# CloudWatch dashboard
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${local.name_prefix}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "API Gateway Requests & Errors"
          region  = var.aws_region
          stat    = "Sum"
          period  = 60
          metrics = [
            ["AWS/ApiGateway", "Count", "ApiName", aws_api_gateway_rest_api.this.name, "Stage", "prod", { label = "Total Requests" }],
            [".", "4XXError", ".", ".", ".", ".", { label = "4XX Errors" }],
            [".", "5XXError", ".", ".", ".", ".", { label = "5XX Errors" }]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "API Gateway Latency (ms)"
          region  = var.aws_region
          period  = 60
          metrics = [
            ["AWS/ApiGateway", "Latency", "ApiName", aws_api_gateway_rest_api.this.name, "Stage", "prod", { stat = "Average", label = "Average" }],
            ["...", { stat = "p95", label = "p95 Latency" }]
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
          title   = "Lambda Invocations & Errors"
          region  = var.aws_region
          stat    = "Sum"
          period  = 60
          metrics = [
            ["AWS/Lambda", "Invocations", "FunctionName", aws_lambda_function.add_recipe.function_name, { label = "AddRecipe Invocations" }],
            [".", "Errors", ".", ".", { label = "AddRecipe Errors" }],
            [".", "Invocations", "FunctionName", aws_lambda_function.get_recipe.function_name, { label = "GetRecipe Invocations" }],
            [".", "Errors", ".", ".", { label = "GetRecipe Errors" }]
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
          title   = "DynamoDB Read/Write Capacity & Errors"
          region  = var.aws_region
          stat    = "Sum"
          period  = 60
          metrics = [
            ["AWS/DynamoDB", "ConsumedReadCapacityUnits", "TableName", aws_dynamodb_table.recipes.name, { label = "Read Units" }],
            [".", "ConsumedWriteCapacityUnits", ".", ".", { label = "Write Units" }],
            [".", "SystemErrors", ".", ".", { label = "System Errors" }],
            [".", "ThrottledRequests", ".", ".", { label = "Throttled Requests" }]
          ]
        }
      }
    ]
  })
}

