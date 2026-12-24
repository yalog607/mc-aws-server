# 1. CloudWatch Alarm: PlayerCount <= 0 trong 20 phút liên tục (4 x 5 phút)
resource "aws_cloudwatch_metric_alarm" "idle_players_zero" {
  alarm_name          = "gameserver-idle-players-zero"
  alarm_description   = "Fallback alarm when Minecraft PlayerCount stays 0 for 20 minutes"
  namespace           = "GameServer/Metrics"
  metric_name         = "PlayerCount"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 4
  datapoints_to_alarm = 4
  comparison_operator = "LessThanOrEqualToThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = var.instance_id
  }
}

# 2. EventBridge Rule 1: Lịch chạy Watchdog định kỳ
resource "aws_cloudwatch_event_rule" "watchdog_schedule" {
  name                = "gameserver-watchdog-schedule"
  description         = "Kiểm tra định kỳ trạng thái EC2 và bản sao lưu S3"
  schedule_expression = var.watchdog_schedule_expression
}

resource "aws_cloudwatch_event_target" "watchdog_schedule_target" {
  rule      = aws_cloudwatch_event_rule.watchdog_schedule.name
  target_id = "WatchdogScheduleLambda"
  arn       = aws_lambda_function.watchdog.arn
}

resource "aws_lambda_permission" "allow_eventbridge_schedule" {
  statement_id  = "AllowEventBridgeWatchdogSchedule"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.watchdog.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.watchdog_schedule.arn
}

# 3. EventBridge Rule 2: Lắng nghe CloudWatch Alarm gọi Lambda dừng EC2 dự phòng
resource "aws_cloudwatch_event_rule" "alarm_autostop_fallback" {
  name        = "gameserver-alarm-autostop-fallback"
  description = "Kích hoạt Lambda watchdog dừng EC2 dự phòng khi Alarm PlayerCount=0 chuyển ALARM"

  event_pattern = jsonencode({
    source      = ["aws.cloudwatch"]
    detail-type = ["CloudWatch Alarm State Change"]
    detail = {
      alarmName = [aws_cloudwatch_metric_alarm.idle_players_zero.alarm_name]
      state = {
        value = ["ALARM"]
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "alarm_autostop_target" {
  rule      = aws_cloudwatch_event_rule.alarm_autostop_fallback.name
  target_id = "WatchdogAlarmFallbackLambda"
  arn       = aws_lambda_function.watchdog.arn
}

resource "aws_lambda_permission" "allow_eventbridge_alarm" {
  statement_id  = "AllowEventBridgeAlarmFallback"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.watchdog.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.alarm_autostop_fallback.arn
}

# 4. CloudWatch Dashboard trực quan 4 biểu đồ
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "AutoGameServer-Dashboard"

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
            ["GameServer/Metrics", "PlayerCount", "InstanceId", var.instance_id, { label = "PlayerCount (Max)" }]
          ]
          view   = "timeSeries"
          region = var.aws_region
          stat   = "Maximum"
          period = 60
          title  = "Minecraft Online Players (GameServer/Metrics)"
          yAxis  = { left = { min = 0 } }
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
            ["AWS/EC2", "CPUUtilization", "InstanceId", var.instance_id, { label = "EC2 CPU (%)" }]
          ]
          view   = "timeSeries"
          region = var.aws_region
          stat   = "Average"
          period = 60
          title  = "EC2 CPU Utilization (${var.instance_id})"
          yAxis  = { left = { min = 0, max = 100 } }
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["AWS/EC2", "NetworkIn", "InstanceId", var.instance_id, { label = "Network In (Bytes)" }],
            ["AWS/EC2", "NetworkOut", "InstanceId", var.instance_id, { label = "Network Out (Bytes)" }]
          ]
          view   = "timeSeries"
          region = var.aws_region
          stat   = "Sum"
          period = 300
          title  = "EC2 Network Traffic (In / Out)"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["AWS/Lambda", "Invocations", "FunctionName", aws_lambda_function.server_control.function_name, { label = "control Invocations" }],
            ["AWS/Lambda", "Errors", "FunctionName", aws_lambda_function.server_control.function_name, { label = "control Errors" }],
            ["AWS/Lambda", "Invocations", "FunctionName", aws_lambda_function.watchdog.function_name, { label = "watchdog Invocations" }],
            ["AWS/Lambda", "Errors", "FunctionName", aws_lambda_function.watchdog.function_name, { label = "watchdog Errors" }]
          ]
          view   = "timeSeries"
          region = var.aws_region
          stat   = "Sum"
          period = 300
          title  = "AWS Lambda Invocations & Errors"
        }
      }
    ]
  })
}
