output "instance_id" {
  value = aws_instance.web.id
}

output "elastic_ip" {
  value = aws_eip.web.public_ip
}

output "landing_page_url" {
  value = "http://${aws_eip.web.public_ip}/"
}

output "instance_profile" {
  value = var.enable_instance_access ? aws_iam_instance_profile.web[0].name : null
}

output "releases_uri" {
  value = "s3://${var.releases_bucket}/releases/"
}
