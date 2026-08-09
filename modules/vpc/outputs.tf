output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = [
    for subnet in aws_subnet.public_subnet :
    subnet.id
  ]
}

output "private_app_subnet_ids" {
  value = [
    for subnet in aws_subnet.private_app_subnet :
    subnet.id
  ]
}

output "private_db_subnet_ids" {
  value = [
    for subnet in aws_subnet.private_db_subnet :
    subnet.id
  ]
}

output "vpc_cidr" {
  value = aws_vpc.main.cidr_block
}

output "internet_gateway_id" {
  value = aws_internet_gateway.main_igw.id
}

output "nat_gateway_ids" {
  value = [
    for nat_gateway in aws_nat_gateway.main_ngw :
    nat_gateway.id
  ]
}

output "public_route_table_id" {
  value = aws_route_table.public_rt.id
}

output "private_app_route_table_ids" {
  value = [
    for route_table in aws_route_table.private_rt_app :
    route_table.id
  ]
}

output "private_route_table_db_id" {
  value = aws_route_table.private_rt_db.id
}