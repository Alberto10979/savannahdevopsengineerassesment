# Task 3 — Cloud VM deployment evidence

| Setting | Value |
| 
| Cloud provider | AWS EC2 |
| Region and Availability Zone | Europe (Stockholm), `eu-north-1b` |
| Instance | `savannah-acquisitions` (`i-085e11226383f82ba`) |
| Instance type | `t3.micro` |
| Operating system and architecture | Ubuntu 26.04.1 LTS, `x86_64` |
| VPC | Default VPC, `vpc-0c9001443e7ef5de7` |
| Static public IPv4 | `13.49.60.234` |
| Elastic IP allocation ID | `eipalloc-0a8fd04f2da551810` |
| Demo URL | [Savannah Acquisitions](http://13.49.60.234/) |

## 1. VM deployment and static IP

The EC2 console shows the instance running with **3/3 status checks passed**.
The Elastic IP console confirms that `13.49.60.234` was associated with the instance.

![Running EC2 instance with all three checks passed](evidence/task-3/ec2-instance.png)

![Elastic IP association with the EC2 instance](evidence/task-3/elastic-ip.png)

## 2. SSH access and inbound firewall rules

The terminal shows a successful SSH connection to the Elastic IP as `ubuntu`.

![Successful SSH login with the Ubuntu welcome message](evidence/task-3/ssh-login.png)

The inbound rules screenshot shows TCP port 22 restricted to one IPv4 address
(`/32`). It was taken before the HTTP rule was added and shows TCP port 443.
After the TCP port 80 rule was added, the public landing page returned HTTP 200.

![Inbound rules before HTTP port 80 was added](evidence/task-3/inbound-rules-before-http.png)



[Final inbound HTTP and SSH rules](evidence/task-3/inbound-rules.png) 

## 3. Cloud-init and Nginx verification

On the VM, `whoami` returned `ubuntu`, cloud-init reported `status: done`,
and Nginx reported `active`. A request to `http://127.0.0.1/` returned
`HTTP/1.1 200 OK` with the custom landing page.

![Ubuntu user, successful cloud-init completion, and active Nginx](evidence/task-3/ubuntu-session.png)

![Nginx HTTP response and custom landing page from inside the VM](evidence/task-3/cloud-init-nginx.png)



![Cloud-init user data](evidence/task-3/user-data.yaml)

## 4. Customized landing page over public HTTP

An HTTP request from outside the VM on 9 December 2026 returned
`HTTP/1.1 200 OK` from Nginx and included the **Savannah Acquisitions**
heading and the text “Nginx is running on Ubuntu EC2.”



 ![Public Savannah Acquisitions landing page](evidence/task-3/landing-page.png)

## Launch form screenshots

These captures show the network settings while filling out the launch form.

- [Initial network and security group options](evidence/task-3/network-launch-initial.png)
- [Expanded VPC and subnet fields](evidence/task-3/network-launch-edit.png)
- [Default VPC, subnet preference, and public IP setting](evidence/task-3/network-launch-subnet.png)

Time taken to complete the task is 30 minutes