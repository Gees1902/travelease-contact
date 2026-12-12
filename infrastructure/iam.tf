resource "aws_iam_role" "lambda_role" {
  name = "travelease-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}
resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}
resource "aws_iam_role_policy" "lambda_dynamodb" {
  name = "travelease-inquiry-access"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:UpdateItem"
        ]
        Resource = aws_dynamodb_table.inquiries.arn
      }
    ]
  })
}
data "aws_caller_identity" "current" {}

resource "aws_iam_role_policy" "lambda_email" {
  name = "travelease-email-access"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "ses:SendEmail"

        Resource = [
          "arn:aws:ses:us-east-1:${data.aws_caller_identity.current.account_id}:identity/Gloria.Page1902@outlook.com",
          "arn:aws:ses:us-east-1:${data.aws_caller_identity.current.account_id}:identity/gloria.page1902@outlook.com"
        ]
      }
    ]
  })
}