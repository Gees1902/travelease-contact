resource "aws_cloudwatch_log_group" "contact" {
  name              = "/aws/lambda/travelease-contact-handler"
  retention_in_days = 14
}

resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name          = "travelease-lambda-errors"
  alarm_description   = "Detects unhandled Lambda errors"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]

  dimensions = {
    FunctionName = aws_lambda_function.contact.function_name
  }
}
resource "aws_sns_topic" "alerts" {
  name = "travelease-monitoring-alerts"
}

resource "aws_sns_topic_subscription" "alert_email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = "gloria.page1902@outlook.com"
}
resource "aws_cloudwatch_log_metric_filter" "email_failures" {
  name           = "travelease-email-failures"
  log_group_name = aws_cloudwatch_log_group.contact.name
  pattern        = "\"Email request failed\""

  metric_transformation {
    name          = "EmailRequestFailures"
    namespace     = "TravelEase"
    value         = "1"
    default_value = "0"
  }
}

resource "aws_cloudwatch_metric_alarm" "email_failures" {
  alarm_name          = "travelease-email-failures"
  alarm_description   = "Detects failed SES email requests"
  namespace           = "TravelEase"
  metric_name         = "EmailRequestFailures"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]

  depends_on = [
    aws_cloudwatch_log_metric_filter.email_failures
  ]
}