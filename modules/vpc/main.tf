resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

resource "aws_internet_gateway" "main_igw" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-igw"
  })
}

resource "aws_subnet" "public_subnet" {
  for_each = toset(var.availability_zones)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.public_subnet_cidrs[index(var.availability_zones, each.value)]
  availability_zone = each.value

  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-public-subnet-${each.value}"
  })
}

resource "aws_subnet" "private_app_subnet" {
  for_each = toset(var.availability_zones)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_app_subnet_cidrs[index(var.availability_zones, each.value)]
  availability_zone = each.value

  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-app-subnet-${each.value}"
  })
}

resource "aws_subnet" "private_db_subnet" {
  for_each = toset(var.availability_zones)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_db_subnet_cidrs[index(var.availability_zones, each.value)]
  availability_zone = each.value

  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-db-subnet-${each.value}"
  })
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main_igw.id
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-public-rt"
  })
}

resource "aws_route_table_association" "public_rt_association" {
  for_each = aws_subnet.public_subnet

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_eip" "nat_eip" {
  for_each = toset(var.availability_zones)

  domain = "vpc"

  tags = merge(var.common_tags, {
    Name = "${var.environment}-nat-eip-${each.value}"
  })
}

resource "aws_nat_gateway" "main_ngw" {
  for_each = aws_subnet.public_subnet

  allocation_id = aws_eip.nat_eip[each.key].id
  subnet_id     = each.value.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-nat-gateway-${each.key}"
  })

  depends_on = [aws_internet_gateway.main_igw]
}

resource "aws_route_table" "private_rt_app" {
  for_each = aws_subnet.private_app_subnet

  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main_ngw[each.key].id
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-app-rt-${each.key}"
  })
}

resource "aws_route_table" "private_rt_db" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-rt-db"
  })
}

resource "aws_route_table_association" "private_rt_association_app" {
  for_each = aws_subnet.private_app_subnet

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_rt_app[each.key].id
}

resource "aws_route_table_association" "private_rt_association_db" {
  for_each = aws_subnet.private_db_subnet

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_rt_db.id
}