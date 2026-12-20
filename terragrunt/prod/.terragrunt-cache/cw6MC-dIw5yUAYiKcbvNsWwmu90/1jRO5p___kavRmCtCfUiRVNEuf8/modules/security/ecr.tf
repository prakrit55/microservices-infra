data "aws_ecr_repository" "existing" {
  name = var.ecr_repository_name != "" ? var.ecr_repository_name : "${var.project_name}-repo"
}

locals {
  ecr_repository_url = data.aws_ecr_repository.existing.repository_url
  ecr_repository_arn = data.aws_ecr_repository.existing.arn
}
