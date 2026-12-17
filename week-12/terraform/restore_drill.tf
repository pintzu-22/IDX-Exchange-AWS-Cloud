variable "enable_restore_drill" {
  type    = bool
  default = false
}

resource "aws_db_snapshot" "restore_drill" {
  count = var.enable_restore_drill ? 1 : 0

  db_instance_identifier = aws_db_instance.propertylite.identifier
  db_snapshot_identifier = "propertylite-capstone-snapshot"

  tags = {
    Name    = "propertylite-capstone-snapshot"
    Project = "PropertyLite-Capstone"
    Purpose = "Restore-Drill"
  }
}

resource "aws_db_instance" "restored" {
  count = var.enable_restore_drill ? 1 : 0

  identifier          = "propertylite-db-restored"
  snapshot_identifier = aws_db_snapshot.restore_drill[0].id
  instance_class      = aws_db_instance.propertylite.instance_class
  storage_encrypted   = true

  db_subnet_group_name   = aws_db_instance.propertylite.db_subnet_group_name
  vpc_security_group_ids = aws_db_instance.propertylite.vpc_security_group_ids

  publicly_accessible = false
  multi_az            = false

  manage_master_user_password = true

  backup_retention_period = 0
  skip_final_snapshot     = true
  deletion_protection     = false

  tags = {
    Name    = "propertylite-db-restored"
    Project = "PropertyLite-Capstone"
    Purpose = "Restore-Drill"
  }
}

output "restored_db_endpoint" {
  value = var.enable_restore_drill ? aws_db_instance.restored[0].address : null
}

# Restore Secret IAM policy
resource "aws_iam_role_policy" "restore_drill_secrets" {
  count = var.enable_restore_drill ? 1 : 0

  name = "propertylite-restore-secret-policy"
  role = aws_iam_role.ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = aws_db_instance.restored[0].master_user_secret[0].secret_arn
    }]
  })
}

# Terraform Task Definition
variable "restore_image" {
  type    = string
  default = ""
}

resource "aws_ecs_task_definition" "restore_validation" {
  count = var.enable_restore_drill ? 1 : 0

  family                   = "propertylite-restore-validation"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_execution.arn

  container_definitions = jsonencode([
    {
      name      = "property-api"
      image     = var.restore_image
      essential = true

      command = [
        "python3",
        "-c",
        "from app import load_properties; rows = load_properties(); print('Restored RDS records:', len(rows)); assert len(rows) == 55209; print('Snapshot restore validation successful')"
      ]

      environment = [
        {
          name  = "DB_HOST"
          value = aws_db_instance.restored[0].address
        },
        {
          name  = "DB_NAME"
          value = "propertylite"
        }
      ]

      secrets = [
        {
          name      = "DB_USER"
          valueFrom = "${aws_db_instance.restored[0].master_user_secret[0].secret_arn}:username::"
        },
        {
          name      = "DB_PASSWORD"
          valueFrom = "${aws_db_instance.restored[0].master_user_secret[0].secret_arn}:password::"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = "/ecs/propertylite-capstone"
          awslogs-region        = "us-east-1"
          awslogs-stream-prefix = "restore"
        }
      }
    }
  ])

  depends_on = [
    aws_iam_role_policy.restore_drill_secrets
  ]
}