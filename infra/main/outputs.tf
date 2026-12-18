output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}

output "availability_zones" {
  value = local.azs
}

output "web_instance_id" {
  description = "Use with: aws ssm start-session --target <id>"
  value       = aws_instance.web.id
}

output "web_public_ip" {
  description = "Changes if the instance is stopped and started."
  value       = aws_instance.web.public_ip
}

output "web_url" {
  value = "http://${aws_instance.web.public_dns}"
}

output "web_security_group_id" {
  description = "Phase 3 allows this group into the database."
  value       = aws_security_group.web.id
}

output "db_endpoint" {
  description = "Private DNS name of the database (only reachable from the web server)."
  value       = aws_db_instance.main.address
}

output "media_bucket" {
  description = "Upload images with: aws s3 cp photo.jpg s3://<bucket>/images/photo.jpg"
  value       = aws_s3_bucket.media.bucket
}
