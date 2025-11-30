#!/bin/bash
# Update system
yum update -y

# Install Apache
yum install -y httpd

# Enable Apache
systemctl enable httpd
systemctl start httpd

# Create a simple webpage
INSTANCE_ID=$(curl http://169.254.169.254/latest/meta-data/instance-id)
echo "<h1>Terraform Web Server - Instance ID: $INSTANCE_ID</h1>" > /var/www/html/index.html
