variable "allowed_ip" {
  description = "Allowed IPv4 CIDR for ALB access"
  type        = string
}

# ALB Security Group
resource "aws_security_group" "alb" {
  name        = "propertylite-alb-sg"
  description = "Security group for ALB"
  vpc_id      = module.vpc.vpc_id
}

# ECS Security Group
resource "aws_security_group" "ecs" {
  name        = "propertylite-ecs-sg"
  description = "Security group for ECS"
  vpc_id      = module.vpc.vpc_id
}

# RDS Security Group
resource "aws_security_group" "rds" {
  name        = "propertylite-rds-sg"
  description = "Security group for RDS"
  vpc_id      = module.vpc.vpc_id
}

# ALB Rules

# Allow HTTP traffic from authorized IP
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = var.allowed_ip
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# Allow ALB to reach ECS
resource "aws_vpc_security_group_egress_rule" "alb_to_ecs" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.ecs.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}

#ECS Rules

# Allow traffic from ALB
resource "aws_vpc_security_group_ingress_rule" "ecs_from_alb" {
  security_group_id            = aws_security_group.ecs.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}

# Allow ECS to access AWS services
resource "aws_vpc_security_group_egress_rule" "ecs_https" {
  security_group_id = aws_security_group.ecs.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# Allow ECS to connect to MySQL
resource "aws_vpc_security_group_egress_rule" "ecs_to_rds" {
  security_group_id            = aws_security_group.ecs.id
  referenced_security_group_id = aws_security_group.rds.id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
}

# RDS Rules

# Allow MySQL connections from ECS
resource "aws_vpc_security_group_ingress_rule" "rds_from_ecs" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_security_group.ecs.id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
}