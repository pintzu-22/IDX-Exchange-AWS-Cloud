# create alb (application load balancer)
resource "aws_lb" "propertylite" {
  name               = "propertylite-capstone-alb"
  internal           = false
  load_balancer_type = "application"

  security_groups = [aws_security_group.alb.id]
  subnets         = module.vpc.public_subnets

  enable_deletion_protection = false
}

# create Target Group
resource "aws_lb_target_group" "propertylite" {
  name        = "propertylite-capstone-tg"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = module.vpc.vpc_id
  target_type = "ip"

  health_check {
    path                = "/health"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

# create alb listener
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.propertylite.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.propertylite.arn
  }
}

# show alb url
output "alb_dns_name" {
  value = aws_lb.propertylite.dns_name
}

output "propertylite_url" {
  value = "http://${aws_lb.propertylite.dns_name}"
}
