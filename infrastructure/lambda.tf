resource "aws_lambda_function" "contact" {
  function_name = "travelease-contact-handler"
  role          = aws_iam_role.lambda_role.arn

  runtime = "nodejs24.x"
  handler = "index.handler"

  filename         = "${path.module}/../lambda.zip"
  source_code_hash = filebase64sha256("${path.module}/../lambda.zip")

  memory_size = 256
  timeout     = 25

  environment {
    variables = {
      TABLE_NAME     = aws_dynamodb_table.inquiries.name
      SENDER_EMAIL   = "Gloria.Page1902@outlook.com"
      BUSINESS_EMAIL = "Gloria.Page1902@outlook.com"
      ALLOWED_ORIGIN = var.allowed_origin
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.lambda_logs,
    aws_iam_role_policy.lambda_dynamodb,
    aws_iam_role_policy.lambda_email
  ]
}