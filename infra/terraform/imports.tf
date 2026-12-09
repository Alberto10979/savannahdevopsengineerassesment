import {
  to = aws_vpc.existing
  id = var.network.vpc_id
}

import {
  to = aws_subnet.public
  id = var.network.subnet_id
}

import {
  to = aws_internet_gateway.existing
  id = var.network.internet_gateway_id
}

import {
  to = aws_route_table.public
  id = var.network.route_table_id
}

import {
  to = aws_route.internet
  id = "${var.network.route_table_id}_0.0.0.0/0"
}

import {
  for_each = var.network.explicit_association ? toset(["public"]) : toset([])
  to       = aws_route_table_association.public[0]
  id       = "${var.network.subnet_id}/${var.network.route_table_id}"
}

import {
  to = aws_security_group.web
  id = var.network.security_group_id
}

import {
  to = aws_instance.web
  id = var.instance.id
}

import {
  to = aws_eip.web
  id = var.address.allocation_id
}

import {
  to = aws_eip_association.web
  id = var.address.association_id
}
