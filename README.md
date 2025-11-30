# TechCorp AWS Infrastructure - Terraform Deployment

This repository contains Terraform configurations to deploy a highly available web application infrastructure on AWS for TechCorp.

## Architecture Overview

The infrastructure includes:
- **VPC** with DNS support (10.0.0.0/16)
- **2 Public Subnets** and **2 Private Subnets** across different Availability Zones
- **Internet Gateway** and **2 NAT Gateways** for internet access
- **Application Load Balancer** distributing traffic to web servers
- **Bastion Host** for secure administrative access
- **2 Web Servers** running Apache in private subnets
- **1 Database Server** running PostgreSQL in private subnet
- Appropriate **Security Groups** for each component

## Prerequisites

Before deploying this infrastructure, ensure you have:

1. **AWS Account** with appropriate permissions
2. **AWS CLI** installed and configured
```bash
   aws configure
```
3. **Terraform** installed (v1.0.0 or later)
```bash
   terraform -v
```
4. **SSH Key Pair** created in AWS EC2 (save the .pem file)
5. **Your Public IP Address** (for bastion access)
```bash
   curl ifconfig.me
```

## Project Structure
```
terraform-assessment/
├── main.tf                      # Main infrastructure resources
├── variables.tf                 # Variable declarations
├── outputs.tf                   # Output definitions
├── terraform.tfvars.example     # Example variable values
├── user_data/
│   ├── web_server_setup.sh     # Apache installation script
│   └── db_server_setup.sh      # PostgreSQL installation script
├── evidence/                    # Screenshots folder
└── README.md                    # This file
```

## Setup Instructions

### Step 1: Create SSH Key Pair in AWS

1. Log into AWS Console
2. Navigate to **EC2 → Key Pairs**
3. Click **Create key pair**
4. Name it (e.g., `techcorp-key`)
5. Download the `.pem` file
6. Set permissions:
```bash
   chmod 400 techcorp-key.pem
```

### Step 2: Configure Variables

1. Copy the example file:
```bash
   cp terraform.tfvars.example terraform.tfvars
```

2. Edit `terraform.tfvars` with your values:
```hcl
   aws_region        = "us-east-1"
   key_pair_name     = "techcorp-key"        # Your key pair name
   my_ip             = "123.45.67.89/32"     # Your public IP
```

### Step 3: Initialize Terraform
```bash
terraform init
```

This downloads the required AWS provider plugins.

### Step 4: Review the Plan
```bash
terraform plan
```

Review the resources that will be created. You should see approximately 30+ resources.

### Step 5: Deploy Infrastructure
```bash
terraform apply
```

Type `yes` when prompted. Deployment takes approximately 5-10 minutes.

### Step 6: Get Outputs

After successful deployment:
```bash
terraform output
```

You'll see:
- **VPC ID**
- **Load Balancer DNS Name**
- **Bastion Public IP**
- **Web Server Private IPs**
- **Database Server Private IP**

## Testing the Deployment

### 1. Test Load Balancer

Open a browser and navigate to the Load Balancer DNS name:
```
http://<load-balancer-dns-name>
```

You should see the TechCorp web page showing instance details. Refresh multiple times to see different instances.

### 2. SSH to Bastion Host
```bash
ssh -i techcorp-key.pem ec2-user@<bastion-public-ip>
```

### 3. SSH from Bastion to Web Server

From the bastion host:
```bash
# Using SSH key
ssh -i techcorp-key.pem ec2-user@<web-server-private-ip>

# OR using password authentication
ssh webadmin@<web-server-private-ip>
# Password: TechCorp2024!
```

### 4. SSH from Bastion to Database Server

From the bastion host:
```bash
# Using SSH key
ssh -i techcorp-key.pem ec2-user@<db-server-private-ip>

# OR using password authentication
ssh dbadmin@<db-server-private-ip>
# Password: TechCorp2024!
```

### 5. Test PostgreSQL Connection

From the database server:
```bash
# Switch to postgres user
sudo su - postgres

# Connect to PostgreSQL
psql

# List databases
\l

# Connect to techcorp_db
\c techcorp_db

# Check connection
SELECT version();

# Exit
\q
exit
```

From a web server, test remote connection:
```bash
# Install PostgreSQL client
sudo yum install -y postgresql

# Connect to database
psql -h <db-server-private-ip> -U techcorp_user -d techcorp_db
# Password: TechCorp2024!

# Run a test query
SELECT current_database();

# Exit
\q
```

## Evidence Collection

Take screenshots of:

1. ✅ `terraform plan` output
2. ✅ `terraform apply` completion message
3. ✅ AWS Console showing VPC resources
4. ✅ AWS Console showing EC2 instances
5. ✅ AWS Console showing Load Balancer
6. ✅ Browser showing web page via ALB (with URL visible)
7. ✅ Terminal showing SSH to bastion
8. ✅ Terminal showing SSH from bastion to web server
9. ✅ Terminal showing SSH from bastion to DB server
10. ✅ Terminal showing PostgreSQL connection and query

Save all screenshots in the `evidence/` folder.

## Cleanup / Destroy Infrastructure

To avoid AWS charges, destroy the infrastructure when done:
```bash
terraform destroy
```

Type `yes` when prompted. This removes all created resources.

**⚠️ Warning:** This action is irreversible. All data will be lost.

## Troubleshooting

### Issue: Cannot SSH to Bastion
- Verify your IP in `terraform.tfvars` matches your current IP
- Check security group rules in AWS Console
- Ensure SSH key permissions: `chmod 400 techcorp-key.pem`

### Issue: Web servers not responding
- Wait 3-5 minutes for user data scripts to complete
- Check target group health in AWS Console
- SSH to web server and check: `sudo systemctl status httpd`

### Issue: PostgreSQL connection failed
- Check security group allows port 5432 from web servers
- Verify PostgreSQL is running: `sudo systemctl status postgresql`
- Check logs: `sudo cat /var/log/user-data.log`

### Issue: Terraform apply fails
- Check AWS credentials: `aws sts get-caller-identity`
- Ensure you have sufficient AWS permissions
- Verify region availability zones support required resources

## Security Notes

- **Bastion host** restricts SSH to your IP only
- **Web servers** are in private subnets, accessible only via ALB
- **Database server** accepts connections only from web servers
- **Password authentication** is enabled for SSH (as per requirements)
  - Web servers: user `webadmin`, password `TechCorp2024!`
  - DB server: user `dbadmin`, password `TechCorp2024!`
- For production, use AWS Secrets Manager for passwords

## Cost Estimation

Approximate monthly costs (us-east-1):
- NAT Gateways (2): ~$65
- Application Load Balancer: ~$25
- EC2 Instances (4): ~$40
- Elastic IPs (3): ~$10
- **Total**: ~$140/month

Use `terraform destroy` promptly after testing to minimize costs.

## Resource List

This Terraform configuration creates:
- 1 VPC
- 4 Subnets (2 public, 2 private)
- 1 Internet Gateway
- 2 NAT Gateways
- 3 Elastic IPs
- 3 Route Tables
- 4 Route Table Associations
- 4 Security Groups
- 4 EC2 Instances
- 1 Application Load Balancer
- 1 Target Group
- 2 Target Group Attachments
- 1 ALB Listener

**Total: ~32 AWS Resources**

## Additional Resources

- [Terraform AWS Provider Documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS VPC Documentation](https://docs.aws.amazon.com/vpc/)
- [AWS EC2 Documentation](https://docs.aws.amazon.com/ec2/)
- [AWS Load Balancer Documentation](https://docs.aws.amazon.com/elasticloadbalancing/)

## Support

For issues or questions:
1. Check the Troubleshooting section above
2. Review AWS Console for resource states
3. Check Terraform logs: `terraform show`
4. Verify AWS credentials and permissions

## Author

Created for TechCorp Month 1 Assessment

## License

This project is for educational purposes.

---

**Important Reminders:**
- Always run `terraform destroy` after testing to avoid unnecessary AWS charges
- Keep your `.pem` file secure and never commit it to version control
- Update your IP in `terraform.tfvars` if it changes
- Take screenshots during deployment for evidence submission
