data "aws_caller_identity" "current" {}

locals {
  dr_vault_arn = "arn:aws:backup:ca-west-1:${data.aws_caller_identity.current.account_id}:backup-vault:dr-standby-vault"
}

resource "aws_backup_region_settings" "this" {
  resource_type_opt_in_preference = {
    "DynamoDB" = true
  }

  resource_type_management_preference = {
    "DynamoDB" = true
  }
}

resource "aws_backup_vault" "primary" {
  name          = "dr-primary-vault"
  force_destroy = true
}

data "aws_iam_policy_document" "backup_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backup" {
  name               = "dr-primary-backup"
  assume_role_policy = data.aws_iam_policy_document.backup_assume.json
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restore" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

resource "aws_backup_plan" "primary" {
  name = "dr-primary-hourly"

  rule {
    rule_name         = "hourly-with-dr-copy"
    target_vault_name = aws_backup_vault.primary.name
    schedule          = "cron(0 * * * ? *)"

    lifecycle {
      delete_after = 7
    }

    copy_action {
      destination_vault_arn = local.dr_vault_arn

      lifecycle {
        delete_after = 7
      }
    }
  }
}

resource "aws_backup_selection" "records" {
  name         = "records-table"
  plan_id      = aws_backup_plan.primary.id
  iam_role_arn = aws_iam_role.backup.arn
  resources    = [aws_dynamodb_table.records.arn]

  depends_on = [
    aws_iam_role_policy_attachment.backup,
    aws_iam_role_policy_attachment.restore,
  ]
}