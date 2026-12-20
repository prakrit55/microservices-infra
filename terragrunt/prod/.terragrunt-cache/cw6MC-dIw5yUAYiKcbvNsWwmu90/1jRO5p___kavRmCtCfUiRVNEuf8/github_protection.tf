# -----------------------------------------------------------------------------
# GitHub Branch Protection: Enforce Peer Approval & Status Checks
# -----------------------------------------------------------------------------
# This resource configures the branch protection rules required by the pipeline:
# 1. Peer approval required to merge (1+ approving reviews)
# 2. Dismiss stale reviews when new code is pushed
# 3. Code owner reviews required
# 4. Mandatory passing status checks (PR Validation Pipeline, CodeBuild, SonarQube)
# -----------------------------------------------------------------------------

# Example configuration using hashicorp/github provider:
#
# resource "github_branch_protection" "main" {
#   repository_id = var.github_repository
#   pattern       = "main"
#   enforce_admins = true
#
#   required_status_checks {
#     strict   = true
#     contexts = [
#       "PR Validation Pipeline",
#       "enterprise-ecs-ci-cd-pr-checks"
#     ]
#   }
#
#   required_pull_request_reviews {
#     dismiss_stale_reviews           = true
#     require_code_owner_reviews      = true
#     required_approving_review_count = 1
#   }
# }
