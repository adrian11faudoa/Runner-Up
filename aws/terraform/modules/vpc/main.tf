variable "name" {}; variable "environment" {}; variable "cidr" {}; variable "azs" { type = list(string) }
locals { pub = [for i, az in var.azs : cidrsubnet(var.cidr, 8, i)]; prv = [for i, az in var.azs : cidrsubnet(var.cidr, 8, i+10)] }
resource "aws_vpc" "main" { cidr_block = var.cidr; enable_dns_support = true; enable_dns_hostnames = true; tags = { Name = "${var.name}-vpc" } }
resource "aws_internet_gateway" "main" { vpc_id = aws_vpc.main.id; tags = { Name = "${var.name}-igw" } }
resource "aws_subnet" "public" { count = length(var.azs); vpc_id = aws_vpc.main.id; cidr_block = local.pub[count.index]; availability_zone = var.azs[count.index]; map_public_ip_on_launch = true; tags = { Name = "${var.name}-pub-${count.index}" } }
resource "aws_subnet" "private" { count = length(var.azs); vpc_id = aws_vpc.main.id; cidr_block = local.prv[count.index]; availability_zone = var.azs[count.index]; tags = { Name = "${var.name}-prv-${count.index}" } }
resource "aws_eip" "nat" { count = length(var.azs); domain = "vpc" }
resource "aws_nat_gateway" "main" { count = length(var.azs); allocation_id = aws_eip.nat[count.index].id; subnet_id = aws_subnet.public[count.index].id; depends_on = [aws_internet_gateway.main] }
resource "aws_route_table" "public" { vpc_id = aws_vpc.main.id; route { cidr_block = "0.0.0.0/0"; gateway_id = aws_internet_gateway.main.id } }
resource "aws_route_table_association" "public" { count = length(var.azs); subnet_id = aws_subnet.public[count.index].id; route_table_id = aws_route_table.public.id }
resource "aws_route_table" "private" { count = length(var.azs); vpc_id = aws_vpc.main.id; route { cidr_block = "0.0.0.0/0"; nat_gateway_id = aws_nat_gateway.main[count.index].id } }
resource "aws_route_table_association" "private" { count = length(var.azs); subnet_id = aws_subnet.private[count.index].id; route_table_id = aws_route_table.private[count.index].id }
output "vpc_id" { value = aws_vpc.main.id }
output "public_subnet_ids" { value = aws_subnet.public[*].id }
output "private_subnet_ids" { value = aws_subnet.private[*].id }
