# Task 5 — Import the existing EC2 deployment

Run the import in two phases. First adopt the Task 3 resources into Terraform
state with no AWS resource changes. Then attach an EC2 instance profile for SSM
and read-only access to the Task 4 bucket's `releases/` prefix.

The Task 3 instance is in the **default VPC**. The VPC, route table, and
default security group can be shared. Check their associations and rules
before managing them. If any of these resources are already managed by
another Terraform state, stop and resolve ownership first.

## 1. Install and sign in

On Ubuntu, use HashiCorp's APT repository. If that repository does not
support your Ubuntu release, install the verified Linux ZIP from the
[official Terraform install page](https://developer.hashicorp.com/terraform/install).

```sh
sudo apt update
sudo apt install ca-certificates curl gnupg jq
curl -fsSL https://apt.releases.hashicorp.com/gpg |
  sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
. /etc/os-release
printf 'deb [arch=%s signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com %s main\n' \
  "$(dpkg --print-architecture)" "${UBUNTU_CODENAME:-$VERSION_CODENAME}" |
  sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update
sudo apt install terraform
terraform version
```

Use the existing named local profile if it is configured. For an existing
IAM Identity Center profile, refresh it with `aws sso login --profile savannah`
first. Verify the account before going further.

```sh
export AWS_PROFILE=savannah
export AWS_REGION=eu-north-1
aws sts get-caller-identity
```

Task 4 used an authenticated CloudShell session. If the local named profile
is unavailable, you can run Terraform in that CloudShell account instead.
Install the Linux Terraform binary for the architecture reported by `uname -m`,
copy this configuration there, unset `AWS_PROFILE`, and set
`aws_profile = null` in your local tfvars copy. AWS CLI commands and Terraform
then use the console session's credentials. The provider checks the expected
account ID in either environment. Use the same working directory and state
location for both applies.

## 2. Collect the live settings

Run the read-only commands below in the environment where you authenticated.
Keep the output private and use it to populate `terraform.tfvars`. The
recorded instance and address are `i-085e11226383f82ba` and `13.49.60.234`.

```sh
export AWS_REGION=eu-north-1
instance_id=i-085e11226383f82ba
elastic_ip=13.49.60.234
instance_json=$(aws ec2 describe-instances --instance-ids "$instance_id" \
  --region "$AWS_REGION" --query 'Reservations[0].Instances[0]' --output json)

printf '%s\n' "$instance_json" | jq '{
  InstanceId, ImageId, InstanceType, KeyName, Placement, PrivateIpAddress,
  VpcId, SubnetId, SecurityGroups, NetworkInterfaces, Monitoring, EbsOptimized,
  SourceDestCheck, MetadataOptions, RootDeviceName, BlockDeviceMappings,
  IamInstanceProfile
}'

vpc_id=$(jq -r '.VpcId' <<<"$instance_json")
subnet_id=$(jq -r '.SubnetId' <<<"$instance_json")
root_volume_id=$(jq -r '.RootDeviceName as $root |
  .BlockDeviceMappings[] | select(.DeviceName == $root) | .Ebs.VolumeId' \
  <<<"$instance_json")

aws ec2 describe-vpcs --vpc-ids "$vpc_id" --region "$AWS_REGION"
for attribute in enableDnsSupport enableDnsHostnames; do
  aws ec2 describe-vpc-attribute --vpc-id "$vpc_id" \
    --attribute "$attribute" --region "$AWS_REGION"
done
aws ec2 describe-subnets --subnet-ids "$subnet_id" --region "$AWS_REGION"
aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$vpc_id" --region "$AWS_REGION"
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$vpc_id" --region "$AWS_REGION"
aws ec2 describe-security-groups \
  --group-ids $(jq -r '.SecurityGroups[].GroupId' <<<"$instance_json") \
  --region "$AWS_REGION"
aws ec2 describe-volumes --volume-ids "$root_volume_id" --region "$AWS_REGION"
aws ec2 describe-addresses --public-ips "$elastic_ip" --region "$AWS_REGION"
```

Use the route table whose association names the subnet. If there is no
explicit subnet association, use the VPC's main route table and set
`network.explicit_association = false`. Terraform then retains the existing
implicit routing and does not create a redundant association. A table with
an explicit subnet association uses `true` and imports that association.
Confirm the effective table already routes `0.0.0.0/0` through the gateway.

Compare the security group rules with `network.tf` before import. The
configuration describes SSH from one IPv4 address, public HTTP, optional
self-referenced inbound traffic, and all IPv4 outbound traffic. If the live
group has different or additional rules, represent those rules in the
configuration before applying. Also check any attached groups beyond the
one managed here. Record all attached IDs in `instance.security_group_ids`.
Confirm there is no pre-existing instance profile. If one exists, reconcile
it explicitly before importing the instance.

```sh
cd infra/terraform
cp -n terraform.tfvars.example terraform.tfvars
chmod 600 terraform.tfvars
```

| Variable | What to fill in |
| --- | --- |
| `aws_profile` | Existing local profile name or `null` for an authenticated CloudShell session. |
| `aws_region`, `aws_account_id` | Stockholm Region code and the verified AWS account ID. |
| `allowed_ssh_cidr` | Live SSH rule's public IPv4 source with `/32`. Update access separately if your address changed. |
| `network` | Live resource IDs, VPC and subnet CIDRs, DNS and public IP flags, Availability Zone, route association type, and attached security group details. |
| `instance.ami`, `instance.key_name` | Exact live `ImageId` and EC2 key pair name. The SSH private key stays outside Terraform. |
| Remaining `instance` fields | Live instance ID, type, private IP, public-IP setting, attached groups, monitoring, EBS optimization, source/destination checking, instance metadata options, and root volume settings. Copy these from the instance, volume, and launch details. The values in the example are placeholders. |
| `address` | Live Elastic IP allocation ID, association ID, and expected public IP. Match both the instance ID and IP in `describe-addresses`. |
| `releases_bucket` | Existing private Task 4 bucket name, `savannah-task4-9880b8dc3448`. This is non-secret configuration. |
| `enable_instance_access`, `iam_name` | Keep the flag false for import. Enable it for the second apply. The role and profile default to `savannah-ec2-access`. |

## 3. Review and apply an import-only plan

```sh
terraform fmt -check -recursive
terraform init -lockfile=readonly
terraform validate
terraform plan -out=import.tfplan
terraform show -no-color import.tfplan
```

Expect imports and **0 to add, 0 to change, 0 to destroy**. The instance,
allocation, and association must match the AWS inventory. The config
preserves existing tags and launch user data. If Terraform plans any change,
stop and update the HCL or tfvars to match the live settings, then replan.
In particular, never apply a plan that replaces the instance or changes the
Elastic IP or its association.

After reviewing the plan, this command applies it only when every managed
resource action is a no-op and the planned IP matches the existing IP:

```sh
set -o pipefail
terraform show -json import.tfplan | jq -e '
  all(.resource_changes[]? | select(.mode == "managed"); .change.actions == ["no-op"])
  and .planned_values.outputs.elastic_ip.value == "13.49.60.234"
' && terraform apply import.tfplan
```

Terraform writes local state to `infra/terraform/terraform.tfstate` by
default. State contains AWS resource IDs and configuration values, and
may include sensitive inputs or attributes even when Terraform marks them
sensitive in terminal output. Keep state and its backups private. Use the
same state for later plans. Local variable files, saved plans, and
`.terraform/` are ignored. Commit `.terraform.lock.hcl` so others install
the same provider version and verify its checksums.

## 4. Attach the instance profile

After the first apply succeeds, set `enable_instance_access = true` in
`terraform.tfvars` and review a new plan:

```sh
terraform plan -out=access.tfplan
terraform show -no-color access.tfplan
```

Expect four IAM resources to be created and one in-place change to
`aws_instance.web` to attach the profile. The plan should show zero
deletions. Check that the only intended difference on the EC2 instance is
its `iam_instance_profile`. Then apply the saved plan:

```sh
terraform show -json access.tfplan | jq -e '
  all(.resource_changes[]? | select(.mode == "managed");
    .change.actions == ["no-op"]
    or (.address == "aws_instance.web" and .change.actions == ["update"])
    or ((.type == "aws_iam_role" or .type == "aws_iam_instance_profile"
       or .type == "aws_iam_role_policy" or .type == "aws_iam_role_policy_attachment")
       and .change.actions == ["create"]))
  and .planned_values.outputs.elastic_ip.value == "13.49.60.234"
' && terraform apply access.tfplan
terraform output
```

The EC2 role trusts `ec2.amazonaws.com`. It has
`AmazonSSMManagedInstanceCore`, plus scoped `ListBucket` and `GetObject`
permissions for `releases/`. It can retrieve releases from the private bucket.
A GitHub deployment role would instead trust GitHub's OIDC provider and
restrict the token subject to the deployment repository and its intended
branch or environment. Its permissions would cover operations such as
publishing release objects and requesting deployment. It is a separate role
and is outside this Terraform configuration.

## 5. Verify the managed instance and landing page

On the Ubuntu VM, check whether SSM Agent is installed and running:

```sh
systemctl status snap.amazon-ssm-agent.amazon-ssm-agent.service amazon-ssm-agent.service --no-pager
```

If Ubuntu has the snap installed but stopped, run
`sudo snap start --enable amazon-ssm-agent`. If neither unit exists and the
snap is not installed, install it with `sudo snap install amazon-ssm-agent --classic`
and start it. The instance needs outbound HTTPS to the regional SSM endpoints.
See [AWS instructions for SSM Agent on Ubuntu](https://docs.aws.amazon.com/systems-manager/latest/userguide/agent-install-ubuntu-64-snap.html).

From your authenticated Terraform shell, check the reported status and
the public page:

```sh
aws ssm describe-instance-information --region eu-north-1 \
  --filters "Key=InstanceIds,Values=i-085e11226383f82ba" \
  --query 'InstanceInformationList[0].{Status:PingStatus,AgentVersion:AgentVersion}'
curl -fsS --max-time 15 "$(terraform output -raw landing_page_url)" |
  grep -F 'Savannah Acquisitions'
terraform plan
```

Expected output after apply:

| Output | Expected value |
| --- | --- |
| `instance_id` | `i-085e11226383f82ba` |
| `elastic_ip` | `13.49.60.234` |
| `landing_page_url` | `http://13.49.60.234/` |
| `instance_profile` | `savannah-ec2-access` unless renamed |
| `releases_uri` | `s3://savannah-task4-9880b8dc3448/releases/` |
| SSM ping and follow-up plan | `Online` and no changes |

Record the actual import plan, apply summaries, SSM status, and landing page
response as evidence. The expected values above are verification targets.
