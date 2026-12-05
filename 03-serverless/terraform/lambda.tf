/*
- https://registry.terraform.io/providers/hashicorp/archive/latest/docs/data-sources/file
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group
*/

# zip python files
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/../backend"
  output_path = "${path.module}/.terraform/tmp/backend.zip"
}

# cloudwatch log groups
resource "aws_cloudwatch_log_group" "add_recipe_logs" {
  name              = "/aws/lambda/${local.name_prefix}-add-recipe"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "get_recipe_logs" {
  name              = "/aws/lambda/${local.name_prefix}-get-recipe"
  retention_in_days = 7
}

# lambda add recipe
resource "aws_lambda_function" "add_recipe" {
  function_name    = "${local.name_prefix}-add-recipe"
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  handler          = "AddRecipe.lambda_handler"
  runtime          = "python3.13"
  role             = aws_iam_role.lambda_exec.arn

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.recipes.name
    }
  }
  depends_on = [aws_cloudwatch_log_group.add_recipe_logs]
}

resource "aws_lambda_function" "get_recipe" {
  function_name    = "${local.name_prefix}-get-recipe"
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  handler          = "GetRecipe.lambda_handler"
  runtime          = "python3.13"
  role             = aws_iam_role.lambda_exec.arn

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.recipes.name
    }
  }
  depends_on = [aws_cloudwatch_log_group.get_recipe_logs]
}