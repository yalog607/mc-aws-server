locals {
  allowed_cidrs = [for ip in var.allowed_ips : "${trimsuffix(trimspace(ip), "/32")}/32"]

  apigw_resource_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = "*"
        Action    = "execute-api:Invoke"
        Resource  = "execute-api:/*/*/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = local.allowed_cidrs
          }
        }
      }
    ]
  })
}

resource "aws_api_gateway_rest_api" "gameserver" {
  name        = "gameserver-api"
  description = "REST API điều khiển Auto Start/Stop Minecraft Server (khóa IP /32)"
  policy      = local.apigw_resource_policy

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

# --- Route: /status ---
resource "aws_api_gateway_resource" "status" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  parent_id   = aws_api_gateway_rest_api.gameserver.root_resource_id
  path_part   = "status"
}

resource "aws_api_gateway_method" "get_status" {
  rest_api_id   = aws_api_gateway_rest_api.gameserver.id
  resource_id   = aws_api_gateway_resource.status.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "get_status_lambda" {
  rest_api_id             = aws_api_gateway_rest_api.gameserver.id
  resource_id             = aws_api_gateway_resource.status.id
  http_method             = aws_api_gateway_method.get_status.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.server_control.invoke_arn
}

resource "aws_api_gateway_method" "options_status" {
  rest_api_id   = aws_api_gateway_rest_api.gameserver.id
  resource_id   = aws_api_gateway_resource.status.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options_status_mock" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  resource_id = aws_api_gateway_resource.status.id
  http_method = aws_api_gateway_method.options_status.http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "options_status_200" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  resource_id = aws_api_gateway_resource.status.id
  http_method = aws_api_gateway_method.options_status.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "options_status_200" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  resource_id = aws_api_gateway_resource.status.id
  http_method = aws_api_gateway_method.options_status.http_method
  status_code = aws_api_gateway_method_response.options_status_200.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Start-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  depends_on = [aws_api_gateway_integration.options_status_mock]
}

# --- Route: /start ---
resource "aws_api_gateway_resource" "start" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  parent_id   = aws_api_gateway_rest_api.gameserver.root_resource_id
  path_part   = "start"
}

resource "aws_api_gateway_method" "post_start" {
  rest_api_id   = aws_api_gateway_rest_api.gameserver.id
  resource_id   = aws_api_gateway_resource.start.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "post_start_lambda" {
  rest_api_id             = aws_api_gateway_rest_api.gameserver.id
  resource_id             = aws_api_gateway_resource.start.id
  http_method             = aws_api_gateway_method.post_start.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.server_control.invoke_arn
}

resource "aws_api_gateway_method" "options_start" {
  rest_api_id   = aws_api_gateway_rest_api.gameserver.id
  resource_id   = aws_api_gateway_resource.start.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options_start_mock" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  resource_id = aws_api_gateway_resource.start.id
  http_method = aws_api_gateway_method.options_start.http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "options_start_200" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  resource_id = aws_api_gateway_resource.start.id
  http_method = aws_api_gateway_method.options_start.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "options_start_200" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id
  resource_id = aws_api_gateway_resource.start.id
  http_method = aws_api_gateway_method.options_start.http_method
  status_code = aws_api_gateway_method_response.options_start_200.status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,X-Start-Token'"
    "method.response.header.Access-Control-Allow-Methods" = "'POST,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  depends_on = [aws_api_gateway_integration.options_start_mock]
}

# --- Deployment & Stage ---
resource "aws_api_gateway_deployment" "prod" {
  rest_api_id = aws_api_gateway_rest_api.gameserver.id

  triggers = {
    redeployment = sha1(jsonencode([
      local.apigw_resource_policy,
      aws_api_gateway_resource.status.id,
      aws_api_gateway_method.get_status.id,
      aws_api_gateway_integration.get_status_lambda.id,
      aws_api_gateway_resource.start.id,
      aws_api_gateway_method.post_start.id,
      aws_api_gateway_integration.post_start_lambda.id,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.get_status_lambda,
    aws_api_gateway_integration.post_start_lambda,
    aws_api_gateway_integration_response.options_status_200,
    aws_api_gateway_integration_response.options_start_200,
  ]
}

resource "aws_api_gateway_stage" "prod" {
  deployment_id = aws_api_gateway_deployment.prod.id
  rest_api_id   = aws_api_gateway_rest_api.gameserver.id
  stage_name    = "prod"
}

resource "aws_lambda_permission" "apigw_invoke_control" {
  statement_id  = "AllowAPIGatewayInvokeControl"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.server_control.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.gameserver.execution_arn}/*/*"
}
