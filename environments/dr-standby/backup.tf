resource "aws_backup_vault" "dr" {
  name          = "dr-standby-vault"
  force_destroy = true
}

data "aws_iam_policy_document" "restore_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "restore" {
  name               = "dr-standby-restore"
  assume_role_policy = data.aws_iam_policy_document.restore_assume.json
}

resource "aws_iam_role_policy_attachment" "restore" {
  role       = aws_iam_role.restore.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}