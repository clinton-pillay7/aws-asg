provider "aws" {
  region = "us-east-1"
}

############################
# VARIABLES (HARDCODED)
############################

variable "vpc_id" {
  description = "Existing VPC ID"
  type        = string
  default     = "vpc-0a3c56322fb0bd76d" # <-- REPLACE THIS
}

variable "subnet_ids" {
  description = "3 existing public subnet IDs"
  type        = list(string)
  default = [
    "subnet-09de944e51fd01a01", # <-- REPLACE
    "subnet-06612450ac7dfaad5", # <-- REPLACE
    "subnet-05aebdc5445c859d5"  # <-- REPLACE
  ]
}

variable "ami_id" {
  description = "AMI ID for EC2 instances"
  type        = string
  default     = "ami-02dfbd4ff395f2a1b" # <-- REPLACE
}

variable "instance_type" {
  default = "t3.micro"
}

variable "launch_template_id" {
  description = "ID of your existing Launch Template"
  type        = string
  default     = "lt-062b51f04f0e59ca2" # <-- REPLACE with your LT ID
}


############################
# SECURITY GROUPS
############################

resource "aws_security_group" "alb_sg" {
  name        = "alb-sg"
  description = "Allow HTTP from internet"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "ec2_sg" {
  name        = "ec2-sg"
  description = "Allow traffic from ALB"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }

  # ⚠️ Restrict this in real usage
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

############################
# LOAD BALANCER
############################

resource "aws_lb" "app_lb" {
  name               = "app-lb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = ["sg-03bb911483d85db78"]

  subnets = var.subnet_ids
}

resource "aws_lb_target_group" "tg" {
  name     = "app-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    path = "/"
    port = "traffic-port"
  }
}

resource "aws_lb_listener" "listener" {
  load_balancer_arn = aws_lb.app_lb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg.arn
  }
}


############################
# AUTO SCALING GROUP (USING EXISTING LAUNCH TEMPLATE)
############################

resource "aws_autoscaling_group" "asg" {
  desired_capacity    = 2
  max_size            = 3
  min_size            = 1

  vpc_zone_identifier = var.subnet_ids

  launch_template {
    id      = var.launch_template_id
    version = "$Latest"
  }

  target_group_arns = [aws_lb_target_group.tg.arn]

  health_check_type = "ELB"

  tag {
    key                 = "Name"
    value               = "asg-instance"
    propagate_at_launch = true
  }
}

############################
# OUTPUT
############################

output "alb_dns_name" {
  value = aws_lb.app_lb.dns_name
}