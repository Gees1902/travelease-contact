resource "aws_api_gateway_rest_api" "contact" {
  name        = "travelease-contact-api"
  description = "Receives TravelEase customer inquiries"

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

resource "aws_api_gateway_resource" "contact" {
  rest_api_id = aws_api_gateway_rest_api.contact.id
  parent_id   = aws_api_gateway_rest_api.contact.root_resource_id
  path_part   = "contact"
}
resource "aws_api_gateway_method" "contact_post" {
  rest_api_id   = aws_api_gateway_rest_api.contact.id
  resource_id   = aws_api_gateway_resource.contact.id
  http_method   = "POST"
  authorization = "NONE"

  request_validator_id = aws_api_gateway_request_validator.contact.id

  request_models = {
    "application/json" = aws_api_gateway_model.contact.name
  }
}

resource "aws_api_gateway_integration" "contact_lambda" {
  rest_api_id = aws_api_gateway_rest_api.contact.id
  resource_id = aws_api_gateway_resource.contact.id
  http_method = aws_api_gateway_method.contact_post.http_method

  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.contact.invoke_arn
}

resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowTravelEaseApiInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.contact.function_name
  principal     = "apigateway.amazonaws.com"

  source_arn = "${aws_api_gateway_rest_api.contact.execution_arn}/*/POST/contact"
}
resource "aws_api_gateway_request_validator" "contact" {
  name                        = "validate-contact-body"
  rest_api_id                 = aws_api_gateway_rest_api.contact.id
  validate_request_body       = true
  validate_request_parameters = false
}

resource "aws_api_gateway_model" "contact" {
  name         = "ContactInquiry"
  rest_api_id  = aws_api_gateway_rest_api.contact.id
  content_type = "application/json"

  schema = jsonencode({
    "$schema" = "http://json-schema.org/draft-04/schema#"
    title     = "ContactInquiry"
    type      = "object"
    required  = ["name", "email", "message"]

    additionalProperties = false

    properties = {
      name = {
        type      = "string"
        minLength = 2
        maxLength = 100
      }
      email = {
        type      = "string"
        minLength = 3
        maxLength = 254
      }
      message = {
        type      = "string"
        minLength = 10
        maxLength = 5000
      }
      website = {
        type      = "string"
        maxLength = 0
      }
    }
  })
}