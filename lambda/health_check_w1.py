"""
Lambda khung Tuần 1 (W1.8) – Kiểm tra kết nối SSM Parameter Store & EC2 API.
- Runtime: Python 3.12
- IAM Role: LabRole (có sẵn trong AWS Academy Learner Lab, không tạo IAM mới)
- Region: us-east-1
- Tags bắt buộc: Project=AutoGameServer, Owner=Hung-24110232
"""

import json
import os
import boto3
from botocore.exceptions import ClientError

REGION = os.environ.get("AWS_REGION", "us-east-1")
SSM_INSTANCE_ID_PARAM = "/gameserver/instance_id"

ec2_client = boto3.client("ec2", region_name=REGION)
ssm_client = boto3.client("ssm", region_name=REGION)


def get_target_instance_id():
    """Đọc /gameserver/instance_id từ SSM Parameter Store (nếu đã có ID thật)."""
    try:
        resp = ssm_client.get_parameter(Name=SSM_INSTANCE_ID_PARAM)
        value = resp["Parameter"]["Value"].strip()
        if value.startswith("i-"):
            return value
        return None
    except ClientError:
        return None


def lambda_handler(event, context):
    """
    Gọi thử ec2:DescribeInstances bằng LabRole để xác nhận Lambda hoạt động.
    - Nếu SSM đã có InstanceId thật (dạng i-xxxx): chỉ mô tả đúng instance đó.
    - Nếu chưa có (Nhân chưa tạo EC2 ở W1.6): liệt kê danh sách instance hiện có trong Region.
    """
    target_id = get_target_instance_id()
    note = None

    try:
        if target_id:
            try:
                response = ec2_client.describe_instances(InstanceIds=[target_id])
            except ClientError as inner_exc:
                if inner_exc.response.get("Error", {}).get("Code") == "InvalidInstanceID.NotFound":
                    note = f"Instance {target_id} nằm ở AWS Account khác; đã fallback liệt kê instance trong account hiện tại."
                    response = ec2_client.describe_instances()
                else:
                    raise
        else:
            response = ec2_client.describe_instances()

        instances = []
        for reservation in response.get("Reservations", []):
            for inst in reservation.get("Instances", []):
                instances.append(
                    {
                        "instance_id": inst.get("InstanceId"),
                        "state": inst.get("State", {}).get("Name"),
                        "instance_type": inst.get("InstanceType"),
                        "public_ip": inst.get("PublicIpAddress"),
                    }
                )

        payload = {
            "message": "Lambda W1 health check OK (ec2:DescribeInstances succeeded)",
            "region": REGION,
            "ssm_instance_id": target_id or "TBD (pending Nhân W1.6)",
            "instance_count": len(instances),
            "instances": instances,
        }
        if note:
            payload["note"] = note

        return {
            "statusCode": 200,
            "body": json.dumps(payload, ensure_ascii=False),
        }

    except ClientError as exc:
        return {
            "statusCode": 500,
            "body": json.dumps(
                {
                    "message": "Failed to call ec2:DescribeInstances",
                    "error": str(exc),
                },
                ensure_ascii=False,
            ),
        }
