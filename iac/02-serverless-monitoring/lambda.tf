data "archive_file" "server_control_zip" {
  type        = "zip"
  output_path = "${path.module}/.build/server_control.zip"

  source {
    content  = file("${path.module}/../../lambda/server_control.py")
    filename = "lambda_function.py"
  }
}

data "archive_file" "watchdog_zip" {
  type        = "zip"
  output_path = "${path.module}/.build/watchdog.zip"

  source {
    content  = file("${path.module}/../../lambda/watchdog.py")
    filename = "lambda_function.py"
  }
}

resource "aws_cloudwatch_log_group" "server_control_logs" {
  name              = "/aws/lambda/gameserver-control"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "watchdog_logs" {
  name              = "/aws/lambda/gameserver-watchdog"
  retention_in_days = 7
}

resource "aws_lambda_function" "server_control" {
  function_name    = "gameserver-control"
  description      = "Xử lý GET /status và POST /start cho Minecraft Server"
  role             = data.aws_iam_role.lab_role.arn
  runtime          = "python3.12"
  handler          = "lambda_function.lambda_handler"
  filename         = data.archive_file.server_control_zip.output_path
  source_code_hash = data.archive_file.server_control_zip.output_base64sha256
  timeout          = 15
  memory_size      = 128

  environment {
    variables = {
      S3_BUCKET = var.backup_bucket_name
      GAME_PORT = tostring(var.game_port)
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.server_control_logs,
    aws_ssm_parameter.instance_id,
    aws_ssm_parameter.allowed_ips,
    aws_ssm_parameter.start_token,
  ]
}

resource "aws_lambda_function" "watchdog" {
  function_name    = "gameserver-watchdog"
  description      = "Lớp bảo vệ dừng EC2 dự phòng qua CloudWatch Alarm & EventBridge Schedule"
  role             = data.aws_iam_role.lab_role.arn
  runtime          = "python3.12"
  handler          = "lambda_function.lambda_handler"
  filename         = data.archive_file.watchdog_zip.output_path
  source_code_hash = data.archive_file.watchdog_zip.output_base64sha256
  timeout          = 15
  memory_size      = 128

  environment {
    variables = {
      S3_BUCKET     = var.backup_bucket_name
      GRACE_MINUTES = tostring(var.grace_minutes)
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.watchdog_logs,
    aws_ssm_parameter.instance_id,
  ]
}
