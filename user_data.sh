#!/bin/bash
# Bootstrap script for a standard ops server (Amazon Linux 2023).
# Runs once at first boot via EC2 user data. Log: /var/log/ops-bootstrap.log
set -euxo pipefail
exec > >(tee /var/log/ops-bootstrap.log) 2>&1

# 1. Apply the latest security updates
dnf update -y --security || dnf update -y

# 2. Base tools
dnf install -y git jq tmux htop unzip wget vim

# 3. Java (Amazon Corretto). Change to the version your applications use
dnf install -y java-17-amazon-corretto-headless

# 4. Python automation tools (kept in a virtual environment, separate from system Python)
dnf install -y python3 python3-pip
python3 -m venv /opt/ops-venv
/opt/ops-venv/bin/pip install --upgrade pip
/opt/ops-venv/bin/pip install boto3 ansible
ln -sf /opt/ops-venv/bin/ansible /usr/local/bin/ansible
ln -sf /opt/ops-venv/bin/ansible-playbook /usr/local/bin/ansible-playbook

# 5. CloudWatch agent: memory and disk metrics are not collected by default
dnf install -y amazon-cloudwatch-agent
cat >/opt/aws/amazon-cloudwatch-agent/etc/config.json <<'EOF'
{
  "metrics": {
    "append_dimensions": { "InstanceId": "${aws:InstanceId}" },
    "metrics_collected": {
      "mem":  { "measurement": ["mem_used_percent"] },
      "disk": { "measurement": ["used_percent"], "resources": ["/"] }
    }
  }
}
EOF
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config -m ec2 -s -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json

# 6. SSM agent and AWS CLI v2 come preinstalled on Amazon Linux 2023.
systemctl enable --now amazon-ssm-agent

# 7. Quick version check
java -version
python3 --version
aws --version
echo "Ops server bootstrap complete"
