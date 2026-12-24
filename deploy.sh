#!/usr/bin/env bash
# Script triển khai tự động phần Serverless, Web UI & Monitoring bằng Terraform (W3.6)
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TF_DIR="$ROOT_DIR/iac/02-serverless-monitoring"

command -v terraform >/dev/null 2>&1 || { echo "ERROR: Chưa cài Terraform." >&2; exit 1; }
command -v aws >/dev/null 2>&1 || { echo "ERROR: Chưa cài AWS CLI." >&2; exit 1; }

echo "[1/5] Kiểm tra phiên đăng nhập AWS Academy Learner Lab..."
aws sts get-caller-identity >/dev/null

if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
  echo "ERROR: Không tìm thấy $TF_DIR/terraform.tfvars" >&2
  echo "Hãy chạy: cp iac/02-serverless-monitoring/terraform.tfvars.example iac/02-serverless-monitoring/terraform.tfvars" >&2
  echo "Sau đó điền instance_id, allowed_ips và start_token trước khi chạy lại deploy.sh." >&2
  exit 1
fi

cd "$TF_DIR"

echo "[2/5] Khởi tạo Terraform providers (terraform init)..."
terraform init -input=false

echo "[3/5] Kiểm tra cú pháp (terraform validate)..."
terraform validate

echo "[4/5] Lập kế hoạch triển khai (terraform plan)..."
terraform plan -input=false -out=tfplan

echo "[5/5] Áp dụng lên AWS (terraform apply)..."
terraform apply -input=false tfplan
rm -f tfplan

echo ""
echo "=== Triển khai hoàn tất ==="
terraform output
