output "role_arn" {
  description = "ARN of the IAM role assumed by the External Secrets Operator."
  value       = aws_iam_role.this.arn
}
