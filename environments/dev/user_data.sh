#!/bin/bash
set -e

# Application version: ${app_version}

# --------------------------------------------------
# 1. Install required dependencies
# --------------------------------------------------

dnf install -y python3 python3-pip jq unzip

# Amazon Linux may already include AWS CLI.
# Only install AWS CLI v2 if it is missing.
if ! command -v aws >/dev/null 2>&1; then
  curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" \
    -o "/tmp/awscliv2.zip"

  unzip -q /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install
fi

aws --version

# --------------------------------------------------
# 2. Create application directories
# --------------------------------------------------

mkdir -p /opt/task-tracker
mkdir -p /opt/task-tracker/templates
mkdir -p /opt/task-tracker/static


# --------------------------------------------------
# 3. Retrieve non-secret DB configuration from SSM
# --------------------------------------------------

DB_ENDPOINT=$(aws ssm get-parameter \
  --name "/task-tracker/dev/db/endpoint" \
  --query "Parameter.Value" \
  --output text \
  --region us-east-1)

DB_NAME=$(aws ssm get-parameter \
  --name "/task-tracker/dev/db/name" \
  --query "Parameter.Value" \
  --output text \
  --region us-east-1)

DB_PORT=$(aws ssm get-parameter \
  --name "/task-tracker/dev/db/port" \
  --query "Parameter.Value" \
  --output text \
  --region us-east-1)


# --------------------------------------------------
# 4. Retrieve RDS credentials from Secrets Manager
# --------------------------------------------------

DB_SECRET=$(aws secretsmanager get-secret-value \
  --secret-id "${db_secret_arn}" \
  --query "SecretString" \
  --output text \
  --region us-east-1)

DB_USER=$(echo "$DB_SECRET" | jq -r '.username')
DB_PASSWORD=$(echo "$DB_SECRET" | jq -r '.password')


# URL-encode the password in case it contains
# characters such as @, :, /, #, etc.
DB_PASSWORD_ENCODED=$(python3 -c \
  'import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1], safe=""))' \
  "$DB_PASSWORD")


# --------------------------------------------------
# 5. Create application environment file
# --------------------------------------------------

cat > /etc/task-tracker.env <<EOF
DATABASE_URL=mysql+pymysql://$DB_USER:$DB_PASSWORD_ENCODED@$DB_ENDPOINT:$DB_PORT/$DB_NAME
EOF

chmod 600 /etc/task-tracker.env


# --------------------------------------------------
# 6. Download Task Tracker application from private S3
# --------------------------------------------------

aws s3 cp \
  "s3://${app_bucket}/artifacts/app.py" \
  /opt/task-tracker/app.py \
  --region us-east-1

aws s3 cp \
  "s3://${app_bucket}/artifacts/requirements.txt" \
  /opt/task-tracker/requirements.txt \
  --region us-east-1

aws s3 cp \
  "s3://${app_bucket}/artifacts/templates/index.html" \
  /opt/task-tracker/templates/index.html \
  --region us-east-1

aws s3 cp \
  "s3://${app_bucket}/static/styles.css" \
  /opt/task-tracker/static/styles.css \
  --region us-east-1


# --------------------------------------------------
# 7. Install Python application dependencies
# --------------------------------------------------

python3 -m pip install -r /opt/task-tracker/requirements.txt


# --------------------------------------------------
# 8. Create systemd service
# --------------------------------------------------

cat > /etc/systemd/system/task-tracker.service <<'EOF'
[Unit]
Description=Task Tracker Flask Application
After=network-online.target
Wants=network-online.target

[Service]
WorkingDirectory=/opt/task-tracker
EnvironmentFile=/etc/task-tracker.env

ExecStart=/usr/local/bin/gunicorn \
  --bind 0.0.0.0:5000 \
  app:app

Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF


# --------------------------------------------------
# 9. Start Task Tracker
# --------------------------------------------------

systemctl daemon-reload
systemctl enable task-tracker
systemctl start task-tracker