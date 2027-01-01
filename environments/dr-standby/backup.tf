resource "aws_backup_vault" "dr" {
  name          = "dr-standby-vault"
  force_destroy = true
}