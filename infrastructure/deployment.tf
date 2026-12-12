resource "aws_api_gateway_deployment" "contact" {
  rest_api_id = aws_api_gateway_rest_api.contact.id

  triggers = {
    configuration = sha1(jsonencode([
      filesha256("${path.module}/api.tf"),
      filesha256("${path.module}/cors.tf"),
      var.allowed_origin
    ]))
  }

  depends_on = [
    aws_api_gateway_integration.contact_lambda,
    aws_api_gateway_model.contact,
    aws_api_gateway_request_validator.contact,
    aws_lambda_permission.api_gateway,
    aws_api_gateway_integration_response.contact_options,
    aws_api_gateway_gateway_response.cors_errors
  ]

  lifecycle {
    create_before_destroy = true
  }
}
resource "aws_api_gateway_stage" "lab" {
  rest_api_id   = aws_api_gateway_rest_api.contact.id
  deployment_id = aws_api_gateway_deployment.contact.id
  stage_name    = "lab"
}

resource "aws_api_gateway_method_settings" "contact" {
  rest_api_id = aws_api_gateway_rest_api.contact.id
  stage_name  = aws_api_gateway_stage.lab.stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = 2
    throttling_burst_limit = 5
  }
}

output "contact_api_url" {
  description = "Contact form submission endpoint"
  value       = "${aws_api_gateway_stage.lab.invoke_url}/contact"
}