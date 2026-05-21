terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  default = "us-west-2"
}

variable "db_password" {
  description = "Master password for the RDS instance"
  type        = string
  sensitive   = true
}

variable "db_name" {
  default = "pgdbdevops"
}

variable "db_username" {
  default = "dbadmin"
}

variable "vpc_id" {
  description = "Unused - kept for workspace variable compatibility"
  default     = ""
}

variable "subnet_ids" {
  description = "Unused - kept for workspace variable compatibility"
  default     = "[]"
}

# --- VPC and Networking (self-contained) ---

resource "aws_vpc" "main" {
  cidr_block           = "10.100.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = { Name = "pg-db-devops-vpc" }
}

resource "aws_subnet" "a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.100.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = true
  tags = { Name = "pg-db-devops-subnet-a" }
}

resource "aws_subnet" "b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.100.2.0/24"
  availability_zone       = "${var.aws_region}b"
  map_public_ip_on_launch = true
  tags = { Name = "pg-db-devops-subnet-b" }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "pg-db-devops-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
  tags = { Name = "pg-db-devops-rt" }
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "b" {
  subnet_id      = aws_subnet.b.id
  route_table_id = aws_route_table.public.id
}

# --- Security Group ---

resource "aws_security_group" "pg" {
  name_prefix = "pg-db-devops-"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "pg-db-devops-sg" }
}

# --- RDS ---

resource "aws_db_subnet_group" "pg" {
  name       = "pg-db-devops-subnetgrp-v2"
  subnet_ids = [aws_subnet.a.id, aws_subnet.b.id]
  tags       = { Name = "pg-db-devops" }
}

resource "aws_db_instance" "pg" {
  identifier             = "pg-db-devops"
  engine                 = "postgres"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = var.db_name
  username               = var.db_username
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.pg.name
  vpc_security_group_ids = [aws_security_group.pg.id]
  skip_final_snapshot    = true
  publicly_accessible    = true

  tags = {
    Name        = "pg-db-devops"
    Environment = "dev"
  }
}

output "rds_endpoint" {
  value = aws_db_instance.pg.endpoint
}

output "rds_port" {
  value = aws_db_instance.pg.port
}

output "rds_db_name" {
  value = aws_db_instance.pg.db_name
}

output "vpc_id" {
  value = aws_vpc.main.id
}