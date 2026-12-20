# # -----------------------------------------------------------------------------
# # GitHub Actions OIDC Authentication & IAM Role (ECR, ECS & CodeDeploy)
# # -----------------------------------------------------------------------------
# data "tls_certificate" "github" {
#   count = var.create_oidc_provider ? 1 : 0
#   url   = "https://token.actions.githubusercontent.com/.well-known/openid-configuration"
# }

# resource "aws_iam_openid_connect_provider" "github_actions" {
#   count = var.create_oidc_provider ? 1 : 0

#   url             = "https://token.actions.githubusercontent.com"
#   client_id_list  = ["sts.amazonaws.com"]
#   thumbprint_list = [data.tls_certificate.github[0].certificates[0].sha1_fingerprint]
# }

# data "aws_iam_openid_connect_provider" "existing" {
#   count = var.create_oidc_provider ? 0 : 1
#   url   = "https://token.actions.githubusercontent.com"
# }

# locals {
#   oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github_actions[0].arn : data.aws_iam_openid_connect_provider.existing[0].arn
# }

# resource "aws_iam_role" "github_actions_role" {
#   name = "${var.project_name}-${var.environment}-github-actions-role"

#   assume_role_policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [
#       {
#         Effect = "Allow"
#         Principal = {
#           Federated = local.oidc_provider_arn
#         }
#         Action = "sts:AssumeRoleWithWebIdentity"
#         Condition = {
#           StringEquals = {
#             "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
#           }
#           StringLike = {
#             "token.actions.githubusercontent.com:sub" = "repo:${var.github_repository}:*"
#           }
#         }
#       }
#     ]
#   })
# }

# resource "aws_iam_policy" "github_actions_policy" {
#   name = "${var.project_name}-${var.environment}-github-actions-policy"

#   policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [
#       {
#         Sid    = "ECRAuthToken"
#         Effect = "Allow"
#         Action = [
#           "ecr:GetAuthorizationToken"
#         ]
#         Resource = "*"
#       },
#       {
#         Sid    = "ECRPushPull"
#         Effect = "Allow"
#         Action = [
#           "ecr:BatchCheckLayerAvailability",
#           "ecr:GetDownloadUrlForLayer",
#           "ecr:BatchGetImage",
#           "ecr:PutImage",
#           "ecr:InitiateLayerUpload",
#           "ecr:UploadLayerPart",
#           "ecr:CompleteLayerUpload",
#           "ecr:DescribeRepositories",
#           "ecr:ListImages"
#         ]
#         Resource = local.ecr_repository_arn
#       },
#       {
#         Sid    = "ECSAndCodeDeployPermissions"
#         Effect = "Allow"
#         Action = [
#           "ecs:DescribeServices",
#           "ecs:DescribeTaskDefinition",
#           "ecs:RegisterTaskDefinition",
#           "ecs:UpdateService",
#           "codedeploy:CreateDeployment",
#           "codedeploy:GetApplication",
#           "codedeploy:GetApplicationRevision",
#           "codedeploy:GetDeployment",
#           "codedeploy:GetDeploymentConfig",
#           "codedeploy:RegisterApplicationRevision"
#         ]
#         Resource = "*"
#       },
#       {
#         Sid    = "PassRoleToECS"
#         Effect = "Allow"
#         Action = [
#           "iam:PassRole"
#         ]
#         Resource = [
#           aws_iam_role.ecs_task_execution_role.arn,
#           aws_iam_role.ecs_task_role.arn
#         ]
#       }
#     ]
#   })
# }

# resource "aws_iam_role_policy_attachment" "github_actions_attach" {
#   role       = aws_iam_role.github_actions_role.name
#   policy_arn = aws_iam_policy.github_actions_policy.arn
# }
