terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 4.0"
    }
  }
  required_version = ">= 1.0"
}

provider "aws" {
  region = var.aws_region
}

# ---------------------
# VPC
# ---------------------
resource "aws_vpc" "techcorp" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = merge(var.tags, { Name = "techcorp-vpc" })
}

# ---------------------
# Public subnets (2)
# ---------------------
resource "aws_subnet" "public" {
  count                   = length(var.public_subnets)
  vpc_id                  = aws_vpc.techcorp.id
  cidr_block              = var.public_subnets[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true
  tags                    = merge(var.tags, { Name = "techcorp-public-subnet-${count.index + 1}" })
}

# ---------------------
# Private subnets (2)
# ---------------------
resource "aws_subnet" "private" {
  count             = length(var.private_subnets)
  vpc_id            = aws_vpc.techcorp.id
  cidr_block        = var.private_subnets[count.index]
  availability_zone = var.availability_zones[count.index]
  tags              = merge(var.tags, { Name = "techcorp-private-subnet-${count.index + 1}" })
}

# ---------------------
# Internet Gateway
# ---------------------
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.techcorp.id
  tags   = merge(var.tags, { Name = "techcorp-igw" })
}

# ---------------------
# Public route table and default 0.0.0.0/0 -> IGW
# ---------------------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.techcorp.id
  tags   = merge(var.tags, { Name = "techcorp-public-rt" })
}

resource "aws_route" "public_default" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "public_assoc" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# ---------------------
# Elastic IPs for NATs (one per public subnet)
# ---------------------
resource "aws_eip" "nat_eip" {
  count = length(aws_subnet.public)
  tags  = merge(var.tags, { Name = "nat-eip-${count.index}" })
}

# ---------------------
# NAT Gateways (one per public subnet)
# ---------------------
resource "aws_nat_gateway" "nat" {
  count         = length(aws_subnet.public)
  allocation_id = aws_eip.nat_eip[count.index].id
  subnet_id     = aws_subnet.public[count.index].id
  tags          = merge(var.tags, { Name = "techcorp-nat-${count.index}" })

  depends_on = [aws_internet_gateway.igw]
}

# ---------------------
# Private route tables (one per private subnet) -> routes to corresponding NAT
# ---------------------
resource "aws_route_table" "private" {
  count  = length(aws_subnet.private)
  vpc_id = aws_vpc.techcorp.id
  tags   = merge(var.tags, { Name = "techcorp-private-rt-${count.index + 1}" })
}

resource "aws_route" "private_default" {
  count                 = length(aws_subnet.private)
  route_table_id        = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id        = aws_nat_gateway.nat[count.index].id
}

resource "aws_route_table_association" "private_assoc" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# ---------------------
# Security Groups
# ---------------------
# Bastion SG - SSH from your IP only
resource "aws_security_group" "bastion_sg" {
  name        = "bastion-sg"
  description = "Allow SSH from my IP only"
  vpc_id      = aws_vpc.techcorp.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "bastion-sg" })
}

# LB Security Group (for ALB)
#resource "aws_security_group" "lb_sg" {
 # name        = "alb-sg"
  #description = "Allow HTTP to ALB"
  #vpc_id      = aws_vpc.techcorp.id

  #ingress {
#    from_port   = 80
    #port     = 80
    #protocol    = "tcp"
    #cidr_blocks = ["0.0.0.0/0"]
#  }

 # egress {
  #  from_port   = 0
   # to_port     = 0
    #protocol    = "-1"
    #idr_blocks = ["0.0.0.0/0"]
  #}

  #ags = merge(var.tags, { Name = "alb-sg" })
#}

# Web SG - HTTP/HTTPS open, SSH from Bastion SG
resource "aws_security_group" "web_sg" {
  name        = "web-sg"
  description = "Allow HTTP/HTTPS from anywhere and SSH from Bastion"
  vpc_id      = aws_vpc.techcorp.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "web-sg" })
}

# DB SG - Postgres port only from web_sg, SSH from bastion
resource "aws_security_group" "db_sg" {
  name        = "db-sg"
  description = "Allow Postgres and SSH"
  vpc_id      = aws_vpc.techcorp.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }

  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "db-sg" })
}

# ---------------------
# EC2 Instances
# ---------------------
# Bastion Host (public subnet 0)
resource "aws_instance" "bastion" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = var.bastion_instance_type
  subnet_id                   = aws_subnet.public[0].id
  associate_public_ip_address = true
  key_name                    = var.key_name
  vpc_security_group_ids      = [aws_security_group.bastion_sg.id]
  tags                        = merge(var.tags, { Name = "techcorp-bastion" })
}

# Web servers (two in private subnets)
resource "aws_instance" "web" {
  count                    = length(aws_subnet.private)
  ami                      = data.aws_ami.amazon_linux.id
  instance_type            = var.web_instance_type
  subnet_id                = aws_subnet.private[count.index].id
  key_name                 = var.key_name
  vpc_security_group_ids   = [aws_security_group.web_sg.id]
  associate_public_ip_address = false
  user_data                = file("${path.module}/user_data/web_server_setup.sh")
  tags                     = merge(var.tags, { Name = "techcorp-web-${count.index + 1}" })
}

# DB server (private subnet 0)
resource "aws_instance" "db" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.db_instance_type
  subnet_id              = aws_subnet.private[0].id
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  associate_public_ip_address = false
  user_data              = file("${path.module}/user_data/db_server_setup.sh")
  tags                   = merge(var.tags, { Name = "techcorp-db" })
}

# ---------------------
# ALB and target group
# ---------------------
#resource "aws_lb" "app_lb" {
 # name               = "techcorp-alb"
  #load_balancer_type = "application"
  #subnets            = aws_subnet.public[*].id
  #security_groups    = [aws_security_group.lb_sg.id]
  #tags               = merge(var.tags, { Name = "techcorp-alb" })
#}

#resource "aws_lb_target_group" "web_tg" {
 # name     = "techcorp-web-tg"
  #port     = 80
  #protocol = "HTTP"
  #vpc_id   = aws_vpc.techcorp.id
  #health_check {
   # path                = "/"
   # protocol            = "HTTP"
   #matcher             = "200-399"
    #interval            = 30
    #healthy_threshold   = 2
    #unhealthy_threshold = 2
    #timeout             = 5
  #}
  #tags = merge(var.tags, { Name = "techcorp-web-tg" })
#}

# attach instances to target group
#resource "aws_lb_target_group_attachment" "web_attach" {
#  count            = length(aws_instance.web)
 # target_group_arn = aws_lb_target_group.web_tg.arn
  #target_id        = aws_instance.web[count.index].id
  #port             = 80
#}

#resource "aws_lb_listener" "http" {
  #load_balancer_arn = aws_lb.app_lb.arn
  #port              = "80"
 # protocol          = "HTTP"

#  default_action {
   # type             = "forward"
  #  target_group_arn = aws_lb_target_group.web_tg.arn
 # }
#}

# ---------------------
# Data: Amazon Linux 2 AMI (latest)
# ---------------------
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

# ---------------------
# Outputs
# ---------------------
output "vpc_id" {
  value = aws_vpc.techcorp.id
}

#output "alb_dns_name" {
 # value = aws_lb.app_lb.dns_name
#}

output "bastion_public_ip" {
  value = aws_instance.bastion.public_ip
}
