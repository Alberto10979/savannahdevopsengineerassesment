# Task 4 — Private S3 upload and retrieval

| Setting | Value |
| --- | --- |
| Bucket | `savannah-task4-9880b8dc3448` |
| Region | Europe (Stockholm), `eu-north-1` |
| Uploaded object | `demo/sample.txt` |
| Release prefix | `releases/`, represented by a zero-byte object |
| Local test file | [sample.txt](sample.txt) |

## Account and bucket creation

The AWS CLI ran in CloudShell in the same AWS account used for the EC2
deployment. STS identified the console session as the account root identity,
which signed and authorized the bucket and object operations. The local
`savannah` SSO profile was not used for this run.

![CloudShell caller identity and successful bucket creation](cloudshell-identity-and-bucket.png)

## Bucket access controls

The bucket returned `true` for all four Block Public Access settings:
`BlockPublicAcls`, `IgnorePublicAcls`, `BlockPublicPolicy`, and
`RestrictPublicBuckets`.

![All four S3 Block Public Access settings enabled](bucket-public-access-block.png)

## Upload, download, and verification

- The signed upload created `demo/sample.txt`. The `head-object` response
  confirmed it was 47 bytes and used AES256 server-side encryption.
- The signed download retrieved the object to a temporary path. Both copies
  had SHA-256 `de9d672effbe9db6db8b2d52ce596b0483ce87797354f48e98e255ec25b77e40`.
- The unsigned `get-object --no-sign-request` call returned `AccessDenied`.

![Upload, object metadata, successful download, matching hashes, and anonymous access denied](s3-object-verification.png)

The relevant S3 permissions for the signed object operations are `s3:PutObject`
for uploads and `s3:GetObject` for metadata retrieval and downloads.
