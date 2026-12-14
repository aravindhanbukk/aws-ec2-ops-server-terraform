# AWS EC2 Ops Server with Terraform

Terraform code that builds a standard Linux ops server on AWS EC2, so a new team member gets a ready server in minutes instead of setting one up by hand.

![Architecture](docs/architecture.png)

## What it creates

| Resource | Details |
|---|---|
| EC2 instance | Amazon Linux 2023, `t3.medium` (2 vCPU, 4 GiB) by default |
| Launch template | Reusable definition of the server: AMI, disk, IAM role, network, bootstrap script |
| Root volume | 30 GB gp3, encrypted |
| Metadata | IMDSv2 required |
| Security group | No inbound rules. Access is through SSM Session Manager, not SSH |
| IAM role | AWS managed policies for SSM and the CloudWatch agent |
| Bootstrap (`user_data.sh`) | AWS CLI v2 and SSM agent (preinstalled on AL2023), CloudWatch agent (memory and disk), Java (Corretto 17), Python 3 + boto3 + Ansible (in a virtualenv), git, jq, tmux, htop |
| Patching (optional) | SSM patch baseline (Security: Critical and Important) and a monthly maintenance window |

```mermaid
flowchart LR
    TF[Terraform<br/>GitHub repo] -->|creates| LT[Launch Template<br/>AL2023 AMI, encrypted gp3, IMDSv2]
    LT -->|launches| EC2[EC2 Ops Server<br/>Java, Python, AWS CLI, Ansible]
    ENG[Engineer] -->|SSM Session Manager| EC2
    IAM[IAM Role<br/>SSM + CloudWatch] --> EC2
    CW[CloudWatch agent<br/>memory + disk] --> EC2
    PM[Patch Manager<br/>monthly window] --> EC2
```

## Requirements

- Terraform 1.5 or later
- AWS credentials configured (`aws configure`, SSO or an IAM role)
- Permission to create EC2, IAM, security group and SSM resources
- Session Manager plugin for the AWS CLI, to connect (see the AWS docs)

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars   # edit the values
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```

Connect without opening SSH:

```bash
aws ssm start-session --target <instance_id> --region <region>
```

The exact command is printed as the `connect_command` output.

Clean up when you are finished testing, to avoid charges:

```bash
terraform destroy
```

## Configuration

Main variables (all have defaults, see `variables.tf`):

| Variable | Default | Purpose |
|---|---|---|
| `aws_region` | `ap-south-1` | Region to deploy into |
| `name` | `ops-server` | Name tag and resource name prefix |
| `instance_type` | `t3.medium` | Use `m6i.large` for 8 GiB memory |
| `root_volume_size` | `30` | Root volume in GB |
| `ami_id` | `null` | Your golden AMI. If not set, the latest Amazon Linux 2023 is used |
| `run_bootstrap` | `true` | Set `false` when the AMI already has the tools |
| `vpc_id` / `subnet_id` | `null` | If not set, the default VPC and its first subnet are used |
| `associate_public_ip` | `true` | See the note on networking below |
| `enable_patching` | `true` | Create the patch baseline and maintenance window |
| `patch_schedule` | second Sunday, 02:00 | SSM cron expression |
| `patch_timezone` | `Asia/Kolkata` | Time zone for the schedule |

## Golden AMI flow for a team

1. Apply this code once and check the server.
2. Create an AMI from it (or use EC2 Image Builder).
3. Rebuild the AMI on a regular schedule, for example after each patch cycle.
4. New team members apply with `ami_id = "ami-xxxx"` and `run_bootstrap = false`.

## Patching

When `enable_patching = true`:

- Servers with the tag `Patch Group = <patch_group>` are targeted.
- The baseline approves Security patches (Critical and Important) after `patch_approve_after_days` days.
- The `AWS-RunPatchBaseline` task runs with `Operation = Install` inside the maintenance window. Servers may reboot if a patch needs it, so choose the window with that in mind.
- Test in non-prod first. Use a separate `patch_group` and schedule per environment.
- Emergency (critical) patches outside the cycle should follow your company's policy.

## Notes

- **Networking:** the server needs an outbound path to reach SSM. The default (`associate_public_ip = true`, default VPC) gives that with no inbound access. In real environments, prefer private subnets with a NAT gateway or VPC endpoints for SSM, and set `associate_public_ip = false`.
- **Template changes:** the instance uses the launch template's latest version. Changing the template (for example, a newer Amazon Linux AMI being picked up) can cause the instance to be replaced. Set `ami_id` to pin it.
- **Java version:** change `java-17-amazon-corretto-headless` in `user_data.sh` to match your applications.
- **State:** this example uses local state. For a team, use a remote backend (S3 with locking) and never commit `*.tfstate` files. `.gitignore` already blocks them.
- Review IAM permissions, security group rules and patch settings against your company's policy before using this in a real environment.
