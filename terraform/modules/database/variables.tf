variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Target environment name (dev or prod)"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for the RDS DB subnet group"
  type        = list(string)
}

variable "rds_sg_id" {
  description = "Security group ID for the RDS PostgreSQL instance"
  type        = string
}

variable "rotation_days" {
  description = "Number of days between automatic RDS-managed secret rotations"
  type        = number
  default     = 30
}

variable "db_name" {
  description = "Initial PostgreSQL database name"
  type        = string
  default     = "microservices"
}

variable "db_username" {
  description = "Master PostgreSQL username"
  type        = string
  default     = "appadmin"
}

variable "instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "allocated_storage" {
  description = "Initial allocated storage in GiB"
  type        = number
  default     = 20
}
