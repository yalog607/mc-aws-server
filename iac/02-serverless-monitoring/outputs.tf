output "api_invoke_url" {
  description = "Invoke URL của REST API Gateway (stage prod)"
  value       = aws_api_gateway_stage.prod.invoke_url
}

output "status_web_url" {
  description = "URL truy cập Status Web Page trên S3 Static Website Hosting"
  value       = "http://${aws_s3_bucket_website_configuration.status_web.website_endpoint}"
}

output "control_lambda_name" {
  description = "Tên hàm Lambda điều khiển /status và /start"
  value       = aws_lambda_function.server_control.function_name
}

output "watchdog_lambda_name" {
  description = "Tên hàm Lambda Watchdog dự phòng"
  value       = aws_lambda_function.watchdog.function_name
}

output "cloudwatch_alarm_name" {
  description = "Tên CloudWatch Alarm theo dõi PlayerCount == 0"
  value       = aws_cloudwatch_metric_alarm.idle_players_zero.alarm_name
}

output "cloudwatch_dashboard_name" {
  description = "Tên CloudWatch Dashboard giám sát hệ thống"
  value       = aws_cloudwatch_dashboard.main.dashboard_name
}
