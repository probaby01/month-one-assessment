#!/bin/bash
# Update system packages
yum update -y

# Install PostgreSQL
amazon-linux-extras install postgresql14 -y
yum install -y postgresql-server postgresql-contrib

# Initialize PostgreSQL database
postgresql-setup initdb

# Configure PostgreSQL to accept connections from web servers
cat > /var/lib/pgsql/data/pg_hba.conf <<EOF
# TYPE  DATABASE        USER            ADDRESS                 METHOD
local   all             all                                     peer
host    all             all             10.0.0.0/16            md5
host    all             all             127.0.0.1/32            md5
host    all             all             ::1/128                 md5
EOF

# Configure PostgreSQL to listen on all interfaces
sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" /var/lib/pgsql/data/postgresql.conf

# Start and enable PostgreSQL
systemctl start postgresql
systemctl enable postgresql

# Wait for PostgreSQL to start
sleep 10

# Create database and user
sudo -u postgres psql <<EOF
CREATE DATABASE techcorp_db;
CREATE USER techcorp_user WITH ENCRYPTED PASSWORD 'TechCorp2024!';
GRANT ALL PRIVILEGES ON DATABASE techcorp_db TO techcorp_user;
\q
EOF

# Set up password authentication for SSH (for bastion access)
# Create a user for SSH access
useradd -m -s /bin/bash dbadmin
echo "dbadmin:TechCorp2024!" | chpasswd

# Enable password authentication
sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
systemctl restart sshd

# Log completion
echo "Database server setup completed at $(date)" >> /var/log/user-data.log
echo "PostgreSQL is running and accessible from web servers" >> /var/log/user-data.log
