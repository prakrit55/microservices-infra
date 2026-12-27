# -----------------------------------------------------------------------------
# Private Subnets & Route Table (NAT Gateway Egress + S3 Gateway Endpoint)
# -----------------------------------------------------------------------------
locals {
  private_subnet_cidrs = length(var.private_subnet_cidrs) >= 2 ? var.private_subnet_cidrs : [
    cidrsubnet(data.aws_vpc.existing.cidr_block, 8, 210),
    cidrsubnet(data.aws_vpc.existing.cidr_block, 8, 211)
  ]
}

resource "aws_subnet" "private_1" {
  vpc_id                  = data.aws_vpc.existing.id
  cidr_block              = local.private_subnet_cidrs[0]
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-private-subnet-1"
  }
}

resource "aws_subnet" "private_2" {
  vpc_id                  = data.aws_vpc.existing.id
  cidr_block              = local.private_subnet_cidrs[1]
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-private-subnet-2"
  }
}

# -----------------------------------------------------------------------------
# NAT Gateway (Public Subnet 1 -> Private Subnets Egress)
# -----------------------------------------------------------------------------
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${var.project_name}-nat-eip"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id     = aws_eip.nat.id
  subnet_id         = aws_subnet.public_1.id
  connectivity_type = "public"

  depends_on = [aws_route_table_association.pub_1]

  tags = {
    Name = "${var.project_name}-nat-gw"
  }
}

resource "aws_route_table" "private" {
  vpc_id = data.aws_vpc.existing.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

resource "aws_route_table_association" "priv_1" {
  subnet_id      = aws_subnet.private_1.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "priv_2" {
  subnet_id      = aws_subnet.private_2.id
  route_table_id = aws_route_table.private.id
}

# -----------------------------------------------------------------------------
# Security Groups for API Gateway VPC Link, Internal ALB & Backends
# -----------------------------------------------------------------------------
resource "aws_security_group" "vpc_link_sg" {
  name        = "${var.project_name}-vpc-link-sg"
  description = "Security group for API Gateway v2 VPC Link ENIs"
  vpc_id      = var.vpc_id

  egress {
    description = "Allow outbound traffic to internal ALB"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = local.private_subnet_cidrs
  }
}

resource "aws_security_group" "internal_alb_sg" {
  name        = "${var.project_name}-internal-alb-sg"
  description = "Allow HTTP from API Gateway VPC Link and frontend ECS tasks"
  vpc_id      = var.vpc_id

  ingress {
    description     = "HTTP from API Gateway VPC Link"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.vpc_link_sg.id]
  }

  ingress {
    description     = "HTTP from frontend ECS tasks"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs_tasks_sg.id]
  }

  ingress {
    description     = "CodeDeploy test listener HTTP from VPC Link and frontend ECS tasks"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.vpc_link_sg.id, aws_security_group.ecs_tasks_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "backend_ecs_tasks_sg" {
  name        = "${var.project_name}-backend-ecs-sg"
  description = "Allow inbound traffic to backend microservices from Internal ALB only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "Catalog microservice from Internal ALB"
    from_port       = var.catalog_port
    to_port         = var.catalog_port
    protocol        = "tcp"
    security_groups = [aws_security_group.internal_alb_sg.id]
  }

  ingress {
    description     = "Orders microservice from Internal ALB"
    from_port       = var.orders_port
    to_port         = var.orders_port
    protocol        = "tcp"
    security_groups = [aws_security_group.internal_alb_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# -----------------------------------------------------------------------------
# Internal Application Load Balancer (Private Subnets)
# -----------------------------------------------------------------------------
resource "aws_lb" "internal" {
  name               = "${var.project_name}-internal-alb"
  internal           = true
  load_balancer_type = "application"
  security_groups    = [aws_security_group.internal_alb_sg.id]
  subnets            = [aws_subnet.private_1.id, aws_subnet.private_2.id]
}

# -----------------------------------------------------------------------------
# S3 Gateway Endpoint (Keeps S3 & ECR Layer Traffic Off the NAT Gateway)
# -----------------------------------------------------------------------------
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = var.vpc_id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "${var.project_name}-s3-gateway-endpoint"
  }
}

# -----------------------------------------------------------------------------
# RDS PostgreSQL Security Group (Private Subnets, Backend ECS Tasks Only)
# -----------------------------------------------------------------------------
resource "aws_security_group" "rds_sg" {
  name        = "${var.project_name}-rds-sg"
  description = "Allow PostgreSQL inbound from private backend ECS tasks only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from private backend ECS tasks"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.backend_ecs_tasks_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
