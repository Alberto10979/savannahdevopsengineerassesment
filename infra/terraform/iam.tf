data "aws_partition" "current" {}

resource "aws_iam_role" "web" {
  count = var.enable_instance_access ? 1 : 0
  name  = var.iam_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  count      = var.enable_instance_access ? 1 : 0
  role       = aws_iam_role.web[0].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "releases_read" {
  count = var.enable_instance_access ? 1 : 0
  name  = "releases-read"
  role  = aws_iam_role.web[0].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:GetObject"
        Resource = "arn:${data.aws_partition.current.partition}:s3:::${var.releases_bucket}/releases/*"
      },
      {
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = "arn:${data.aws_partition.current.partition}:s3:::${var.releases_bucket}"
        Condition = {
          StringLike = { "s3:prefix" = ["releases/", "releases/*"] }
        }
      }
    ]
  })
}

resource "aws_iam_instance_profile" "web" {
  count = var.enable_instance_access ? 1 : 0
  name  = var.iam_name
  role  = aws_iam_role.web[0].name
}
