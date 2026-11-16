
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

resource "aws_vpc" "tcs_vpc" {
  cidr_block       = "10.0.0.0/16"
  instance_tenancy = "default"

  tags = {
    Name = "TCS_VPC"
  }
}

resource "aws_subnet" "tcs_public_subnet" {
  vpc_id                  = aws_vpc.tcs_vpc.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true

  tags = {
    Name = "TCS_Public_Subnet"
  }
}

resource "aws_subnet" "tcs_private_subnet" {
  vpc_id     = aws_vpc.tcs_vpc.id
  cidr_block = "10.0.2.0/24"

  tags = {
    Name = "TCS_Private_Subnet"
  }
}

resource "aws_internet_gateway" "tcs_igw" {
  vpc_id = aws_vpc.tcs_vpc.id

  tags = {
    Name = "TCS_Internet_Gateway"
  }
}

resource "aws_route_table" "tcs_public_route_table" {
  vpc_id = aws_vpc.tcs_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.tcs_igw.id
  }

  tags = {
    Name = "TCS_Public_Route_Table"
  }
}

resource "aws_route_table_association" "tsc_public_route_table_association" {
  subnet_id      = aws_subnet.tcs_public_subnet.id
  route_table_id = aws_route_table.tcs_public_route_table.id
}

resource "aws_eip" "tcs_eip" {
  domain = "vpc"

  depends_on = [aws_internet_gateway.tcs_igw]

  tags = {
    Name = "TCS_NAT_EIP"
  }
}

resource "aws_nat_gateway" "tcs_nat_gateway" {
  allocation_id = aws_eip.tcs_eip.id
  subnet_id     = aws_subnet.tcs_public_subnet.id

  depends_on = [aws_internet_gateway.tcs_igw]

  tags = {
    Name = "TCS_NAT_Gateway"
  }
}

resource "aws_route_table" "tcs_private_route_table" {
  vpc_id = aws_vpc.tcs_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.tcs_nat_gateway.id
  }

  tags = {
    Name = "TCS_Private_Route_Table"
  }
}

resource "aws_route_table_association" "tsc_private_route_table_association" {
  subnet_id      = aws_subnet.tcs_private_subnet.id
  route_table_id = aws_route_table.tcs_private_route_table.id
}

resource "aws_security_group" "tcs_security_group" {
  name        = "tcs_security_group"
  description = "Allow SSH HTTP and HTTPS traffic"
  vpc_id      = aws_vpc.tcs_vpc.id

  tags = {
    Name = "TCS_Security_Group"
  }
}

resource "aws_vpc_security_group_ingress_rule" "allow_ssh" {
  security_group_id = aws_security_group.tcs_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 22
  ip_protocol       = "tcp"
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "allow_http" {
  security_group_id = aws_security_group.tcs_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  ip_protocol       = "tcp"
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "allow_https" {
  security_group_id = aws_security_group.tcs_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  ip_protocol       = "tcp"
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "allow_all_traffic_ipv4" {
  security_group_id = aws_security_group.tcs_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_instance" "tcs_web_server" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.tcs_public_subnet.id
  vpc_security_group_ids      = [aws_security_group.tcs_security_group.id]
  key_name                    = "tcs_key_pair12345"
  associate_public_ip_address = true

  tags = {
    Name = "TCS_Web_Server"
  }
}

resource "aws_instance" "tcs_app_server" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.tcs_private_subnet.id
  vpc_security_group_ids = [aws_security_group.tcs_security_group.id]
  key_name               = "tcs_key_pair12345"

  tags = {
    Name = "TCS_App_Server"
  }
}
