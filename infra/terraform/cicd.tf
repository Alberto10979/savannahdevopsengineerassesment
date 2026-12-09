variable "github_repository_subject" {
  description = "Exact GitHub repository segment of the OIDC subject, including immutable IDs when configured."
  type        = string
  default     = "Alberto10979@90270166/savannahdevopsengineerassesment@1488751022"
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "github_deploy" {
  name = "savannah-github-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_repository_subject}:ref:refs/heads/development"
        }
      }
    }]
  })
}

resource "aws_ssm_document" "github_deploy" {
  name            = "SavannahAcquisitionsDeploy"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Deploy a checksummed private S3 release on the acquisitions host."
    parameters = {
      ReleaseId = {
        type              = "String"
        interpolationType = "ENV_VAR"
        allowedPattern    = "^[0-9a-f]{40}-[0-9]+-[0-9]+$"
      }
      ReleaseSHA256 = {
        type              = "String"
        interpolationType = "ENV_VAR"
        allowedPattern    = "^[0-9a-f]{64}$"
      }
    }
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "deployRelease"
      precondition = {
        StringEquals = ["platformType", "Linux"]
      }
      inputs = {
        timeoutSeconds = "840"
        runCommand     = ["exec /usr/local/sbin/acquisitions-deploy \"$SSM_ReleaseId\" \"$SSM_ReleaseSHA256\" '${var.aws_region}' '${var.releases_bucket}'"]
      }
    }]
  })
}

resource "aws_iam_role_policy" "github_deploy" {
  name = "publish-and-deploy-releases"
  role = aws_iam_role.github_deploy.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:AbortMultipartUpload"]
        Resource = "arn:${data.aws_partition.current.partition}:s3:::${var.releases_bucket}/releases/*"
      },
      {
        Effect   = "Allow"
        Action   = "ssm:SendCommand"
        Resource = [aws_ssm_document.github_deploy.arn, aws_instance.web.arn]
      },
      {
        Effect   = "Allow"
        Action   = "ssm:GetCommandInvocation"
        Resource = "*"
      }
    ]
  })
}

output "github_deploy_role_arn" {
  value = aws_iam_role.github_deploy.arn
}

output "github_deploy_document_name" {
  value = aws_ssm_document.github_deploy.name
}
