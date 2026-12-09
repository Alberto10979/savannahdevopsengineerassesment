# Task 6 — GitHub Actions deployment

[The workflow](../.github/workflows/cicd.yml) tests pull requests into
`development`. A push to `development` deploys only after CI passes.
The manual **Run workflow** option can rerun deployment for `development`
once GitHub has the workflow on the repository's default branch.

CI runs the existing migration, seed, and API tests against a temporary
PostgreSQL 17 container on the runner. Each run generates a database password,
masks it in the job logs, and passes it to Docker through a temporary
`.env` file. The file is removed after the tests. CI also lints and builds the frontend.
The deployment job builds both `linux/amd64` Docker images and packages them with the EC2
Compose file and creates a SHA-256 checksum. It uploads the bundle to
`s3://savannah-task4-9880b8dc3448/releases/<commit>-<run>-<attempt>/release.tgz`.
The run and attempt suffixes distinguish reruns of the same commit.

## One-time AWS and EC2 setup

Use the same Terraform state as Task 5. Authenticate the `savannah` profile
locally before running these commands:

```sh
cd infra/terraform
terraform init -lockfile=readonly
terraform fmt -check -recursive
terraform validate
terraform plan -out=cicd.tfplan
terraform show -no-color cicd.tfplan
```

For the existing deployment, the first plan should create only the GitHub
OIDC provider, deployment role and policy, and the custom SSM command
document. Confirm the plan has no changes or deletions to existing resources
and retains `13.49.60.234` before running `terraform apply cicd.tfplan`.
If the account already has a GitHub OIDC provider and no other Terraform
state manages it, import its ARN into `aws_iam_openid_connect_provider.github`
before applying.

The EC2 host needs its Push 8 deployment, Docker and Compose, an online SSM
Agent that supports `ENV_VAR` interpolation, the system AWS CLI, and the
root-owned release script. From the repository root, install the script once:

```sh
key="$HOME/Downloads/savannah-ec2.pem"
host=ubuntu@13.49.60.234
scp -i "$key" deploy/deploy-release.sh "$host:acquisitions-deploy.sh"
ssh -i "$key" "$host" \
  'sudo install -o root -g root -m 0750 acquisitions-deploy.sh /usr/local/sbin/acquisitions-deploy'
```

On Ubuntu, install `awscli` from APT if the system command is missing. SSM
runs the script as root and the AWS CLI uses the existing EC2 instance role.
The agent on this host was previously verified at version `3.3.4793.0`.

The deployment role trusts only the repository's `development` branch via
GitHub OIDC. This repository uses GitHub's immutable subject format, so
`github_repository_subject` includes both the owner ID and repository ID.
If STS denies `AssumeRoleWithWebIdentity`, compare the GitHub repository's
subject format and branch with the IAM trust policy.
[GitHub OIDC subject formats](https://docs.github.com/en/actions/reference/security/oidc)

The deployment role can publish to `releases/` and invoke
`SavannahAcquisitionsDeploy` on the specific EC2 instance. It can read command
status. The EC2 role reads release objects from S3 and provides the agent's
SSM permissions. There are no AWS access keys, SSH keys, or database passwords
in the workflow. Account ID, role ARN, bucket name, instance ID, and public
URL are non-secret workflow configuration. Update them in the workflow and
Terraform if you deploy this configuration to different resources.

## First GitHub run and verification

Push the feature branch and open a PR targeting `development`. Check that
the CI job passes. After the AWS and EC2 setup is ready, merge the PR. The
push to `development` will run CI and, if it succeeds, deploy the release.

The workflow passes the release ID and expected digest to the SSM document.
The VM checks the digest before loading the images, keeps the existing
Compose project and PostgreSQL volume, and completes migration before
replacing the application containers. It reuses `/etc/acquisitions/app.env`
and the existing host Nginx routing. The deployment script does not reseed
or run `down -v`. It records the last locally healthy release under
`/opt/acquisitions/current`.

Capture the successful GitHub run, the private S3 release object, the SSM
command ID and success, and the [live dashboard](http://13.49.60.234/).
The public checks cover `/`, `/health`, `/ready`, and `/api/acquisitions`.
A failed command or public check makes the deployment job fail. Investigate
the SSM output before retrying or restoring earlier images. Database
migrations require separate compatibility checks before any rollback.

## Integration check

The local CI checks and workflow lint passed. A release built with
`deploy/build-release.sh` was uploaded with the local AWS profile and
deployed using the same S3 and SSM resources the workflow uses. SSM command
`dbddedcb-23e3-4c63-8cf2-07872cede3e8` succeeded. The public frontend,
health, and readiness checks passed, and the API still returned all three
demo records. The first GitHub-hosted run is the verification of OIDC
authentication and workflow execution on the runner.
