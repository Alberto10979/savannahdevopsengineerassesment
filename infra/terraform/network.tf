resource "aws_vpc" "existing" {
  cidr_block           = var.network.vpc_cidr
  enable_dns_support   = var.network.vpc_dns_support
  enable_dns_hostnames = var.network.vpc_dns_hostnames

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags]
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.existing.id
  cidr_block              = var.network.subnet_cidr
  availability_zone       = var.network.availability_zone
  map_public_ip_on_launch = var.network.map_public_ip

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags]
  }
}

resource "aws_internet_gateway" "existing" {
  vpc_id = aws_vpc.existing.id

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags]
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.existing.id

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags]
  }
}

resource "aws_route" "internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.existing.id

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_route_table_association" "public" {
  count          = var.network.explicit_association ? 1 : 0
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_security_group" "web" {
  name        = var.network.security_group_name
  description = var.network.security_group_desc
  vpc_id      = aws_vpc.existing.id

  ingress {
    description = var.network.ssh_description
    protocol    = "tcp"
    from_port   = 22
    to_port     = 22
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  ingress {
    description = var.network.http_description
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
    cidr_blocks = ["0.0.0.0/0"]
  }

  dynamic "ingress" {
    for_each = var.network.self_ingress ? [true] : []
    content {
      protocol  = "-1"
      from_port = 0
      to_port   = 0
      self      = true
    }
  }

  egress {
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags]
  }
}
