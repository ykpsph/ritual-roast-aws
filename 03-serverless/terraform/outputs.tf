output "api_invoke_url" {
  description = "invoke url for the API Gateway"
  value       = aws_api_gateway_stage.prod.invoke_url
}

output "dynamodb_table_name" {
  description = "name of the dynamoDB table"
  value       = aws_dynamodb_table.recipes.name
}

output "cloudfront_domain_name" {
  description = "CloudFront domain URL for the frontend"
  value       = "https://${aws_cloudfront_distribution.frontend.domain_name}"
}