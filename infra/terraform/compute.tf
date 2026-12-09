resource "aws_instance" "web" {
  ami                         = var.instance.ami
  instance_type               = var.instance.type
  key_name                    = var.instance.key_name
  subnet_id                   = aws_subnet.public.id
  private_ip                  = var.instance.private_ip
  associate_public_ip_address = var.instance.associate_public_ip
  vpc_security_group_ids      = setunion(var.instance.security_group_ids, toset([aws_security_group.web.id]))
  monitoring                  = var.instance.monitoring
  ebs_optimized               = var.instance.ebs_optimized
  source_dest_check           = var.instance.source_dest_check
  iam_instance_profile        = var.enable_instance_access ? aws_iam_instance_profile.web[0].name : null

  metadata_options {
    http_endpoint               = var.instance.http_endpoint
    http_tokens                 = var.instance.http_tokens
    http_put_response_hop_limit = var.instance.http_put_response_hops
    instance_metadata_tags      = var.instance.instance_metadata_tags
  }

  root_block_device {
    volume_type           = var.instance.root_volume_type
    volume_size           = var.instance.root_volume_size
    iops                  = var.instance.root_volume_iops
    throughput            = var.instance.root_volume_throughput
    encrypted             = var.instance.root_volume_encrypted
    kms_key_id            = var.instance.root_volume_kms_key_id
    delete_on_termination = var.instance.root_delete_on_termination
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags, user_data, user_data_base64]
  }

  depends_on = [
    aws_iam_role_policy_attachment.ssm,
    aws_iam_role_policy.releases_read,
  ]
}

resource "aws_eip" "web" {
  domain = "vpc"

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [tags]

    postcondition {
      condition     = self.public_ip == var.address.public_ip
      error_message = "The allocated public IP does not match the Task 3 address."
    }
  }
}

resource "aws_eip_association" "web" {
  allocation_id       = aws_eip.web.id
  instance_id         = aws_instance.web.id
  allow_reassociation = false

  lifecycle {
    prevent_destroy = true
  }
}
