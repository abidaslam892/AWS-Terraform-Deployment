#!/bin/bash

# User data script for EC2 instances
# This script runs when instances are launched

# Update system
yum update -y

# Install Docker
yum install -y docker
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

# Install Node.js
curl -sL https://rpm.nodesource.com/setup_18.x | bash -
yum install -y nodejs

# Install CloudWatch agent
yum install -y amazon-cloudwatch-agent

# Create application directory
mkdir -p /opt/app
cd /opt/app

# Set environment variables
echo "export ENVIRONMENT=${environment}" >> /etc/environment
echo "export DB_ENDPOINT=${db_endpoint}" >> /etc/environment
echo "export S3_BUCKET=${s3_bucket}" >> /etc/environment

# Create a simple health check endpoint
cat > /opt/app/server.js << 'EOF'
const http = require('http');
const port = 3000;

const server = http.createServer((req, res) => {
  if (req.url === '/health') {
    res.writeHead(200, {'Content-Type': 'application/json'});
    res.end(JSON.stringify({status: 'healthy', timestamp: new Date().toISOString()}));
  } else {
    res.writeHead(200, {'Content-Type': 'text/html'});
    res.end('<h1>Amazon Cloud Project</h1><p>Instance is running!</p>');
  }
});

server.listen(port, () => {
  console.log(`Server running on port ${port}`);
});
EOF

# Create systemd service
cat > /etc/systemd/system/app.service << 'EOF'
[Unit]
Description=Amazon Cloud Project App
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/opt/app
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=10
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
EOF

# Change ownership
chown -R ec2-user:ec2-user /opt/app

# Start the application
systemctl daemon-reload
systemctl enable app
systemctl start app

# Configure CloudWatch agent
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << 'EOF'
{
    "logs": {
        "logs_collected": {
            "files": {
                "collect_list": [
                    {
                        "file_path": "/var/log/messages",
                        "log_group_name": "/aws/ec2/system",
                        "log_stream_name": "{instance_id}-system"
                    }
                ]
            }
        }
    },
    "metrics": {
        "namespace": "AWS/EC2/Custom",
        "metrics_collected": {
            "cpu": {
                "measurement": [
                    "cpu_usage_idle",
                    "cpu_usage_iowait",
                    "cpu_usage_user",
                    "cpu_usage_system"
                ],
                "metrics_collection_interval": 60
            },
            "disk": {
                "measurement": [
                    "used_percent"
                ],
                "metrics_collection_interval": 60,
                "resources": [
                    "*"
                ]
            },
            "mem": {
                "measurement": [
                    "mem_used_percent"
                ],
                "metrics_collection_interval": 60
            }
        }
    }
}
EOF

# Start CloudWatch agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json -s