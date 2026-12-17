# Set up DB subnet group

resource "aws_db_subnet_group" "propertylite" {
  name       = "propertylite-db-subnet-group"
  subnet_ids = module.vpc.private_subnets

  tags = {
    Name = "PropertyLite DB Subnet Group"
  }
}

# Set up RDS MySQL

resource "aws_db_instance" "propertylite" {
  identifier        = "propertylite-db"
  engine            = "mysql"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "propertylite"
  username = "dbadmin"

  manage_master_user_password = true

  port                   = 3306
  db_subnet_group_name   = aws_db_subnet_group.propertylite.name
  vpc_security_group_ids = [aws_security_group.rds.id]

  publicly_accessible = false
  multi_az            = false

  backup_retention_period = 1
  skip_final_snapshot     = true
  deletion_protection     = false

  tags = {
    Name = "PropertyLite RDS"
  }
}

