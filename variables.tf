variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "ap-south-1"
}

variable "name" {
  description = "Name tag and name prefix for the ops server resources"
  type        = string
  default     = "ops-server"
}

variable "owner" {
  description = "Owner tag (person or team responsible for the server)"
  type        = string
  default     = "ops-team"
}

variable "environment" {
  description = "Environment tag (for example non-prod or prod)"
  type        = string
  default     = "non-prod"
}

variable "instance_type" {
  description = "EC2 instance type. t3.medium = 2 vCPU / 4 GiB. Use m6i.large for 8 GiB"
  type        = string
  default     = "t3.medium"
}

variable "root_volume_size" {
  description = "Root EBS volume size in GB (gp3, encrypted)"
  type        = number
  default     = 30
}

variable "ami_id" {
  description = "Golden AMI ID. If null, the latest Amazon Linux 2023 AMI is used"
  type        = string
  default     = null
}

variable "run_bootstrap" {
  description = "Run user_data.sh at first boot. Set false when launching from a golden AMI that already has the tools"
  type        = bool
  default     = true
}

variable "vpc_id" {
  description = "VPC ID. If null, the default VPC is used"
  type        = string
  default     = null
}

variable "subnet_id" {
  description = "Subnet ID. If null, the first subnet found in the VPC is used"
  type        = string
  default     = null
}

variable "associate_public_ip" {
  description = "Give the instance a public IP. The server needs an outbound path to reach SSM: a public IP, a NAT gateway, or VPC endpoints. Prefer false with NAT or endpoints in real environments"
  type        = bool
  default     = true
}

variable "enable_patching" {
  description = "Create an SSM patch baseline and a monthly maintenance window"
  type        = bool
  default     = true
}

variable "patch_group" {
  description = "Value of the 'Patch Group' tag, used to target servers for patching"
  type        = string
  default     = "ops-servers"
}

variable "patch_schedule" {
  description = "Maintenance window schedule (SSM cron). Default: second Sunday of each month at 02:00"
  type        = string
  default     = "cron(0 2 ? * SUN#2 *)"
}

variable "patch_timezone" {
  description = "Time zone for the maintenance window schedule"
  type        = string
  default     = "Asia/Kolkata"
}

variable "patch_approve_after_days" {
  description = "Days to wait after a patch is released before it is approved"
  type        = number
  default     = 7
}
