output "instance_id" {
  description = "EC2 instance ID of the k3s node."
  value       = aws_instance.k3s.id
}

output "app_url" {
  description = "Public URL of calc on k3s."
  value       = "http://${aws_eip.k3s.public_ip}/"
}

output "deploy_role_arn" {
  description = "Deploy role of the OpsAgent pipeline (prod)."
  value       = "arn:aws:iam::${var.account_id}:role/${aws_iam_role.deploy_prod.name}"
}
