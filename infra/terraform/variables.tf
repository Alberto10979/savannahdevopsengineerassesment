variable "aws_profile" {
  description = "Existing named AWS CLI profile. Null uses the current credential chain, such as CloudShell."
  type        = string
  default     = null
}

variable "aws_region" {
  description = "Region containing the existing EC2 resources."
  type        = string
}

variable "aws_account_id" {
  description = "Expected AWS account ID. The provider rejects credentials for another account."
  type        = string
}

variable "allowed_ssh_cidr" {
  description = "Current inbound SSH source, expressed as one public IPv4 address with a /32 prefix."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.allowed_ssh_cidr)) && endswith(var.allowed_ssh_cidr, "/32")
    error_message = "Enter a single IPv4 CIDR with a /32 prefix."
  }
}

variable "network" {
  description = "Existing VPC, subnet, internet gateway, route table, and security group settings."
  type = object({
    vpc_id               = string
    vpc_cidr             = string
    vpc_dns_support      = bool
    vpc_dns_hostnames    = bool
    subnet_id            = string
    subnet_cidr          = string
    availability_zone    = string
    map_public_ip        = bool
    internet_gateway_id  = string
    route_table_id       = string
    explicit_association = bool
    security_group_id    = string
    security_group_name  = string
    security_group_desc  = string
    ssh_description      = optional(string, "")
    http_description     = optional(string, "")
    self_ingress         = bool
  })
}

variable "instance" {
  description = "Live EC2 identity, AMI, key pair, hardware, network, metadata, and root disk settings."
  type = object({
    id                         = string
    ami                        = string
    type                       = string
    key_name                   = string
    private_ip                 = string
    associate_public_ip        = bool
    security_group_ids         = set(string)
    monitoring                 = bool
    ebs_optimized              = bool
    source_dest_check          = bool
    http_endpoint              = string
    http_tokens                = string
    http_put_response_hops     = number
    instance_metadata_tags     = string
    root_volume_type           = string
    root_volume_size           = number
    root_volume_iops           = optional(number)
    root_volume_throughput     = optional(number)
    root_volume_encrypted      = bool
    root_volume_kms_key_id     = optional(string)
    root_delete_on_termination = bool
  })
}

variable "address" {
  description = "Existing Elastic IP allocation, association, and public IPv4 address."
  type = object({
    allocation_id  = string
    association_id = string
    public_ip      = string
  })
}

variable "enable_instance_access" {
  description = "Enable after the import-only apply to attach the SSM and release-read role."
  type        = bool
  default     = false
}

variable "releases_bucket" {
  description = "Existing private S3 bucket containing the releases/ prefix."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.releases_bucket))
    error_message = "Enter a general-purpose S3 bucket name."
  }
}

variable "iam_name" {
  description = "Name for the new EC2 role and instance profile."
  type        = string
  default     = "savannah-ec2-access"
}
