#!/usr/bin/env bash
# Script dọn dẹp tài nguyên AWS cuối phiên / cuối kỳ (W3.6 & Rubric Mục 6)
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
TF_DIR="$ROOT_DIR/iac/02-serverless-monitoring"
REGION="${AWS_REGION:-us-east-1}"

command -v terraform >/dev/null 2>&1 || { echo "ERROR: Chưa cài Terraform." >&2; exit 1; }
command -v aws >/dev/null 2>&1 || { echo "ERROR: Chưa cài AWS CLI." >&2; exit 1; }

echo "[1/3] Kiểm tra phiên đăng nhập AWS Academy Learner Lab..."
aws sts get-caller-identity >/dev/null

# Tự động dừng EC2 nếu tìm thấy Instance ID trong SSM để tránh phát sinh chi phí
INSTANCE_ID="$(aws ssm get-parameter --name /gameserver/instance_id --region "$REGION" --query 'Parameter.Value' --output text 2>/dev/null || true)"
if [[ -n "$INSTANCE_ID" && "$INSTANCE_ID" == i-* ]]; then
  echo "[2/3] Dừng EC2 Instance $INSTANCE_ID (nếu đang chạy)..."
  aws ec2 stop-instances --instance-ids "$INSTANCE_ID" --region "$REGION" >/dev/null 2>&1 || true
else
  echo "[2/3] Bỏ qua bước dừng EC2 (không tìm thấy /gameserver/instance_id trong SSM)."
fi

if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
  echo "ERROR: Không tìm thấy $TF_DIR/terraform.tfvars để chạy terraform destroy." >&2
  exit 1
fi

echo "[3/3] Hủy toàn bộ tài nguyên Serverless & Monitoring (terraform destroy)..."
cd "$TF_DIR"
terraform init -input=false >/dev/null
terraform destroy -auto-approve
rm -rf .build tfplan

echo "=== Đã dọn dẹp hoàn tất! Kiểm tra lại EC2 Console để chắc chắn không còn máy đang chạy. ==="
