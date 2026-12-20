# -----------------------------------------------------------------------------
# Dev Environment (ECS Rolling Update, dev.prakriti.website)
# -----------------------------------------------------------------------------
include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../terraform"
}

inputs = {
  environment          = "dev"
  create_oidc_provider = true

  public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]

  desired_count         = 1
  alb_port              = 8081
  container_environment = "development"
  ssm_parameter_prefix  = "/enterprise/dev"
  subdomain             = "dev"
}
