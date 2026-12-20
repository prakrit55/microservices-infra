# -----------------------------------------------------------------------------
# Root Terragrunt Configuration (Shared S3 Remote State & Common Inputs)
# -----------------------------------------------------------------------------
remote_state {
  backend = "s3"
  config = {
    bucket       = "enterprise-terraform-state-271643857832"
    key          = "${path_relative_to_include()}/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

inputs = {
  aws_region          = "us-east-1"
  project_name        = "enterprise"
  github_repository   = "prakrit55/microservices-infra"
  ecr_repository_name = "enterprise-repo"

  # Existing VPC & IGW
  vpc_id              = "vpc-048ba1bc4b6c6e43c"
  internet_gateway_id = "igw-0fa5d87c44372663f"

  # ECS & Microservices Defaults
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  task_cpu                 = "256"
  task_memory              = "512"
  container_port           = 8080
  catalog_port             = 8081
  orders_port              = 8082

  # Route 53 & ACM
  enable_dns      = true
  domain_name     = "prakriti.website"
  route53_zone_id = "Z03224501HRYWV0VD0DNE"
}
