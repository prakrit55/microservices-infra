aws_region           = "us-east-1"
project_name         = "enterprise"
environment          = "dev"
github_repository    = "your-github-org/your-repo-name"
container_port       = 8080
ecr_repository_name  = "enterprise-repo"
create_oidc_provider = true

# Existing VPC & IGW
vpc_id               = "vpc-048ba1bc4b6c6e43c"
internet_gateway_id  = "igw-0fa5d87c44372663f"
public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]

# ECS (Rolling Update)
desired_count            = 1
network_mode             = "awsvpc"
requires_compatibilities = ["FARGATE"]
task_cpu                 = "256"
task_memory              = "512"
alb_port                 = 8081
container_environment    = "development"

# SSM Parameter Store
ssm_parameter_prefix = "/enterprise/dev"

# Route 53 DNS & ACM
enable_dns      = true
domain_name     = "prakriti.website"
route53_zone_id = "Z03224501HRYWV0VD0DNE"
subdomain       = "dev"

# terraform init -reconfigure -backend-config="key=dev/terraform.tfstate"
# terraform destroy -var-file="dev.tfvars"
