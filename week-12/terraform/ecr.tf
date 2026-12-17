resource "aws_ecr_repository" "propertylite" {
  name                 = "propertylite-capstone"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

output "ecr_repository_url" {
  value = aws_ecr_repository.propertylite.repository_url
}