
/* links
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy
*/


# lambda to assume this role
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# IAM Role for Lambda functions 
resource "aws_iam_role" "lambda_exec" {
    name = "${var.project_name}-${var.environment}-lambda-role"
    assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

# policy for writing logs to cloudwatch
resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
    role = aws_iam_role.lambda_exec.name
    policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# policy to PutItem and Scan DynamoDB table
resource "aws_iam_role_policy" "lambda_dynamodb_access" {
    name = "${var.project_name}-${var.environment}-lambda-dynamodb-access"
    role = aws_iam_role.lambda_exec.id

    policy = jsonencode({
        Version = "2012-10-17"
        Statement = [
            {
                Action = [
                    "dynamodb:PutItem",
                    "dynamodb:Scan"
                ]
                Effect   = "Allow"
                Resource = aws_dynamodb_table.recipes.arn
            }
        ]
    })
}