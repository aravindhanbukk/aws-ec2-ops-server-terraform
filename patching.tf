# Monthly security patching with AWS Systems Manager Patch Manager.
# Servers are picked up by the "Patch Group" tag set in main.tf.
# Turn off with: enable_patching = false

resource "aws_ssm_patch_baseline" "al2023" {
  count = var.enable_patching ? 1 : 0

  name             = "${var.name}-al2023-security"
  description      = "Approve Security patches (Critical and Important) after a waiting period"
  operating_system = "AMAZON_LINUX_2023"

  approval_rule {
    approve_after_days = var.patch_approve_after_days
    compliance_level   = "CRITICAL"

    patch_filter {
      key    = "CLASSIFICATION"
      values = ["Security"]
    }

    patch_filter {
      key    = "SEVERITY"
      values = ["Critical", "Important"]
    }
  }
}

resource "aws_ssm_patch_group" "ops" {
  count = var.enable_patching ? 1 : 0

  baseline_id = aws_ssm_patch_baseline.al2023[0].id
  patch_group = var.patch_group
}

resource "aws_ssm_maintenance_window" "patch" {
  count = var.enable_patching ? 1 : 0

  name              = "${var.name}-monthly-patching"
  description       = "Monthly OS security patching window"
  schedule          = var.patch_schedule
  schedule_timezone = var.patch_timezone
  duration          = 3
  cutoff            = 1
}

resource "aws_ssm_maintenance_window_target" "ops" {
  count = var.enable_patching ? 1 : 0

  window_id     = aws_ssm_maintenance_window.patch[0].id
  resource_type = "INSTANCE"

  targets {
    key    = "tag:Patch Group"
    values = [var.patch_group]
  }
}

resource "aws_ssm_maintenance_window_task" "patch" {
  count = var.enable_patching ? 1 : 0

  window_id       = aws_ssm_maintenance_window.patch[0].id
  task_type       = "RUN_COMMAND"
  task_arn        = "AWS-RunPatchBaseline"
  priority        = 1
  max_concurrency = "1"
  max_errors      = "1"

  targets {
    key    = "WindowTargetIds"
    values = [aws_ssm_maintenance_window_target.ops[0].id]
  }

  task_invocation_parameters {
    run_command_parameters {
      parameter {
        name   = "Operation"
        values = ["Install"]
      }
    }
  }
}
