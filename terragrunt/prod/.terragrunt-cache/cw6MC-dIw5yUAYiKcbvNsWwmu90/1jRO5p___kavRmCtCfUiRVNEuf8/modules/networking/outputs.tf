output "vpc_id" {
  value = var.vpc_id
}

output "public_subnet_ids" {
  value = [aws_subnet.public_1.id, aws_subnet.public_2.id]
}

output "alb_arn" {
  value = aws_lb.main.arn
}

output "alb_arn_suffix" {
  value = aws_lb.main.arn_suffix
}

output "alb_dns_name" {
  value = aws_lb.main.dns_name
}

output "alb_zone_id" {
  value = aws_lb.main.zone_id
}

output "ecs_tasks_sg_id" {
  value = aws_security_group.ecs_tasks_sg.id
}

output "alb_sg_id" {
  value = aws_security_group.alb_sg.id
}

output "private_subnet_ids" {
  value = [aws_subnet.private_1.id, aws_subnet.private_2.id]
}

output "internal_alb_arn" {
  value = aws_lb.internal.arn
}

output "internal_alb_dns_name" {
  value = aws_lb.internal.dns_name
}

output "internal_alb_sg_id" {
  value = aws_security_group.internal_alb_sg.id
}

output "backend_ecs_tasks_sg_id" {
  value = aws_security_group.backend_ecs_tasks_sg.id
}

output "vpc_link_sg_id" {
  value = aws_security_group.vpc_link_sg.id
}

output "vpc_endpoint_ecr_api_id" {
  value = aws_vpc_endpoint.ecr_api.id
}

output "vpc_endpoint_ecr_dkr_id" {
  value = aws_vpc_endpoint.ecr_dkr.id
}

output "vpc_endpoint_logs_id" {
  value = aws_vpc_endpoint.logs.id
}

output "vpc_endpoint_s3_id" {
  value = aws_vpc_endpoint.s3.id
}

output "vpc_endpoint_secretsmanager_id" {
  value = aws_vpc_endpoint.secretsmanager.id
}

output "vpc_endpoint_ssm_id" {
  value = aws_vpc_endpoint.ssm.id
}

output "rds_sg_id" {
  value = aws_security_group.rds_sg.id
}
