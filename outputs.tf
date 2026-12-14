output "instance_id" {
  description = "ID of the ops server"
  value       = aws_instance.ops.id
}

output "private_ip" {
  description = "Private IP of the ops server"
  value       = aws_instance.ops.private_ip
}

output "ami_id" {
  description = "AMI the launch template uses"
  value       = local.ami_id
}

output "launch_template_id" {
  description = "Launch template that new team members can reuse"
  value       = aws_launch_template.ops.id
}

output "connect_command" {
  description = "Open a shell on the server without SSH"
  value       = "aws ssm start-session --target ${aws_instance.ops.id} --region ${var.aws_region}"
}
