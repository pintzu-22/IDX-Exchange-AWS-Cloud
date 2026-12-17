
provider "aws" {
  region = "us-east-1"
}

variable "ecs_desired_count" {
  type    = number
  default = 0
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.8.1"

  name = "propertylite-production-vpc"
  cidr = "10.1.0.0/16"

  azs = ["us-east-1a", "us-east-1b"]

  public_subnets  = ["10.1.1.0/24", "10.1.2.0/24"]
  private_subnets = ["10.1.101.0/24", "10.1.102.0/24"]

  enable_nat_gateway = true
  single_nat_gateway = true

  enable_dns_support   = true
  enable_dns_hostnames = true
}


resource "aws_ecs_cluster" "training" {
  name = "propertylite-capstone-cluster"
}

resource "aws_iam_role" "ecs_execution" {
  name = "propertylite-capstone-execution-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "ecs_secrets" {
  name = "propertylite-secrets-access"
  role = aws_iam_role.ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = aws_db_instance.propertylite.master_user_secret[0].secret_arn
    }]
  })
}

resource "aws_ecs_task_definition" "property_api" {
  family                   = "propertylite-capstone"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_execution.arn

  container_definitions = jsonencode([{
    name      = "property-api"
    image     = "${aws_ecr_repository.propertylite.repository_url}:bootstrap"
    essential = true

    portMappings = [{
      containerPort = 8080
      hostPort      = 8080
    }]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.propertylite.name
        "awslogs-region"        = "us-east-1"
        "awslogs-stream-prefix" = "ecs"
      }
    }

    environment = [
      {
        name  = "DB_HOST"
        value = aws_db_instance.propertylite.address
      },
      {
        name  = "DB_NAME"
        value = aws_db_instance.propertylite.db_name
      }
    ]

    secrets = [
      {
        name      = "DB_USER"
        valueFrom = "${aws_db_instance.propertylite.master_user_secret[0].secret_arn}:username::"
      },
      {
        name      = "DB_PASSWORD"
        valueFrom = "${aws_db_instance.propertylite.master_user_secret[0].secret_arn}:password::"
      }
    ]
  }])
}

resource "aws_ecs_service" "property_api" {
  name             = "propertylite-capstone-service"
  cluster          = aws_ecs_cluster.training.id
  task_definition  = aws_ecs_task_definition.property_api.arn
  desired_count    = var.ecs_desired_count
  launch_type      = "FARGATE"
  platform_version = "1.4.0"

  health_check_grace_period_seconds = 60

  network_configuration {
    subnets          = module.vpc.private_subnets
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.propertylite.arn
    container_name   = "property-api"
    container_port   = 8080
  }
  lifecycle {
    ignore_changes = [task_definition]
  }

  depends_on = [
    aws_iam_role_policy_attachment.ecs_execution,
    aws_iam_role_policy.ecs_secrets,
    aws_lb_listener.http
  ]
}
