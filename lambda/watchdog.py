"""
AWS Lambda Watchdog & Fallback Auto-Stop – Tuần 3 (W3.2)
- Runtime: Python 3.12
- IAM Role: LabRole (có sẵn trong AWS Academy Learner Lab, không tạo IAM mới)
- Region: us-east-1
- Tags bắt buộc: Project=AutoGameServer, Owner=Hung-24110232

Hỗ trợ 2 nguồn kích hoạt từ Amazon EventBridge:
1. CloudWatch Alarm State Change (PlayerCount == 0 chuyển sang ALARM):
   -> Lớp bảo vệ dừng máy thứ 2: kiểm tra lại EC2 đang running và không có người chơi mới vào,
      sau đó gọi ec2:StopInstances để phòng trường hợp script idle_monitor.py trên EC2 bị treo.
2. Scheduled Rule (ví dụ rate(30 minutes)):
   -> Watchdog kiểm tra sức khỏe EC2, tình trạng backup S3 gần nhất và phát hiện server
      chạy rảnh bất thường; ghi log có cấu trúc lên CloudWatch Logs.
"""

import json
import os
from datetime import datetime, timedelta, timezone

import boto3
from botocore.exceptions import ClientError

REGION = os.environ.get("AWS_REGION", "us-east-1")
S3_BUCKET = os.environ.get("S3_BUCKET", "mc-world-backup-24110291")
S3_BACKUP_PREFIX = os.environ.get("S3_BACKUP_PREFIX", "backups/")
CW_NAMESPACE = os.environ.get("CW_NAMESPACE", "GameServer/Metrics")
CW_METRIC_NAME = os.environ.get("CW_METRIC_NAME", "PlayerCount")
GRACE_MINUTES = int(os.environ.get("GRACE_MINUTES", "20"))
DRY_RUN = os.environ.get("DRY_RUN", "false").lower() == "true"

SSM_INSTANCE_ID = "/gameserver/instance_id"

ec2_client = boto3.client("ec2", region_name=REGION)
ssm_client = boto3.client("ssm", region_name=REGION)
cw_client = boto3.client("cloudwatch", region_name=REGION)
s3_client = boto3.client("s3", region_name=REGION)


def get_instance_id() -> str:
    resp = ssm_client.get_parameter(Name=SSM_INSTANCE_ID, WithDecryption=False)
    value = resp["Parameter"]["Value"].strip()
    if not value.startswith("i-"):
        raise ValueError(f"SSM {SSM_INSTANCE_ID} không chứa Instance ID hợp lệ: {value}")
    return value


def describe_instance(instance_id: str) -> dict:
    resp = ec2_client.describe_instances(InstanceIds=[instance_id])
    reservations = resp.get("Reservations") or []
    if not reservations or not reservations[0].get("Instances"):
        raise ValueError(f"Không tìm thấy EC2 Instance: {instance_id}")
    return reservations[0]["Instances"][0]


def get_recent_player_metrics(instance_id: str, minutes: int = 20) -> list[dict]:
    """Lấy các điểm dữ liệu PlayerCount trong N phút gần nhất từ CloudWatch."""
    end_time = datetime.now(timezone.utc)
    start_time = end_time - timedelta(minutes=minutes)
    resp = cw_client.get_metric_statistics(
        Namespace=CW_NAMESPACE,
        MetricName=CW_METRIC_NAME,
        Dimensions=[{"Name": "InstanceId", "Value": instance_id}],
        StartTime=start_time,
        EndTime=end_time,
        Period=60,
        Statistics=["Maximum"],
    )
    datapoints = resp.get("Datapoints") or []
    return sorted(datapoints, key=lambda dp: dp["Timestamp"])


def get_latest_backup() -> dict | None:
    """Kiểm tra file backup .tar.gz mới nhất trên S3 (dùng paginator để duyệt đủ >1.000 object)."""
    if not S3_BUCKET:
        return None
    try:
        paginator = s3_client.get_paginator("list_objects_v2")
        latest = None
        for page in paginator.paginate(Bucket=S3_BUCKET, Prefix=S3_BACKUP_PREFIX):
            for obj in page.get("Contents") or []:
                if obj["Key"].endswith(".tar.gz"):
                    if latest is None or obj["LastModified"] > latest["LastModified"]:
                        latest = obj
        if latest is None:
            return None
        age_minutes = round(
            (datetime.now(timezone.utc) - latest["LastModified"].astimezone(timezone.utc)).total_seconds() / 60,
            1,
        )
        return {
            "file_name": latest["Key"].split("/")[-1],
            "last_modified": latest["LastModified"].astimezone(timezone.utc).isoformat(),
            "size_mb": round(latest["Size"] / (1024 * 1024), 2),
            "age_minutes": age_minutes,
        }
    except ClientError:
        return None


def safe_stop_instance(instance_id: str, reason: str) -> dict:
    """Dừng EC2 an toàn (có hỗ trợ DRY_RUN khi kiểm thử)."""
    if DRY_RUN:
        return {"action": "dry_run_stop", "reason": reason}
    ec2_client.stop_instances(InstanceIds=[instance_id])
    return {"action": "stop_instances_called", "reason": reason}


def handle_alarm_event(event: dict, instance_id: str, inst: dict) -> dict:
    detail = event.get("detail") or {}
    alarm_name = detail.get("alarmName", "unknown-alarm")
    new_state = (detail.get("state") or {}).get("value", "UNKNOWN")
    ec2_state = inst.get("State", {}).get("Name", "unknown")

    if new_state != "ALARM":
        return {
            "trigger": "cloudwatch_alarm",
            "alarm_name": alarm_name,
            "alarm_state": new_state,
            "ec2_state": ec2_state,
            "action": "ignored_not_alarm",
        }

    if ec2_state != "running":
        return {
            "trigger": "cloudwatch_alarm",
            "alarm_name": alarm_name,
            "alarm_state": new_state,
            "ec2_state": ec2_state,
            "action": "skipped_already_not_running",
        }

    # Kiểm tra lại lần cuối tránh tắt nhầm nếu người chơi vừa mới vào
    recent = get_recent_player_metrics(instance_id, minutes=5)
    if recent and int(recent[-1]["Maximum"]) > 0:
        return {
            "trigger": "cloudwatch_alarm",
            "alarm_name": alarm_name,
            "ec2_state": ec2_state,
            "latest_player_count": int(recent[-1]["Maximum"]),
            "action": "cancelled_player_active",
        }

    stop_result = safe_stop_instance(
        instance_id,
        reason=f"CloudWatch Alarm '{alarm_name}' entered ALARM state with 0 players",
    )
    return {
        "trigger": "cloudwatch_alarm",
        "alarm_name": alarm_name,
        "ec2_state": ec2_state,
        "instance_id": instance_id,
        **stop_result,
    }


def handle_schedule_watchdog(instance_id: str, inst: dict) -> dict:
    ec2_state = inst.get("State", {}).get("Name", "unknown")
    last_backup = get_latest_backup()
    now = datetime.now(timezone.utc)

    result = {
        "trigger": "eventbridge_schedule",
        "instance_id": instance_id,
        "ec2_state": ec2_state,
        "last_backup": last_backup,
        "checked_at": now.isoformat(),
    }

    if ec2_state != "running":
        result["action"] = "ok_instance_stopped"
        return result

    launch_time = inst.get("LaunchTime")
    uptime_minutes = (
        round((now - launch_time.astimezone(timezone.utc)).total_seconds() / 60, 1)
        if launch_time
        else 0.0
    )
    recent = get_recent_player_metrics(instance_id, minutes=GRACE_MINUTES)
    max_recent_players = max((int(dp["Maximum"]) for dp in recent), default=None)

    result["uptime_minutes"] = uptime_minutes
    result["recent_datapoints"] = len(recent)
    result["max_recent_players"] = max_recent_players

    # Lớp bảo vệ dự phòng: nếu máy đã bật quá GRACE_MINUTES và không có người chơi nào trong cửa sổ giám sát
    if uptime_minutes >= GRACE_MINUTES and (max_recent_players == 0):
        stop_result = safe_stop_instance(
            instance_id,
            reason=f"Watchdog detected 0 players for {GRACE_MINUTES}m (uptime {uptime_minutes}m)",
        )
        result.update(stop_result)
    else:
        result["action"] = "healthy_running"

    return result


def lambda_handler(event, context):
    try:
        instance_id = get_instance_id()
        inst = describe_instance(instance_id)

        source = event.get("source", "")
        detail_type = event.get("detail-type", "")

        if source == "aws.cloudwatch" or detail_type == "CloudWatch Alarm State Change":
            payload = handle_alarm_event(event, instance_id, inst)
        else:
            payload = handle_schedule_watchdog(instance_id, inst)

        print(json.dumps(payload, ensure_ascii=False))
        return {
            "statusCode": 200,
            "body": json.dumps(payload, ensure_ascii=False),
        }

    except ClientError as exc:
        code = exc.response.get("Error", {}).get("Code", "AWSClientError")
        err_payload = {
            "error": code,
            "message": exc.response.get("Error", {}).get("Message", str(exc)),
        }
        print(json.dumps(err_payload, ensure_ascii=False))
        return {"statusCode": 500, "body": json.dumps(err_payload, ensure_ascii=False)}
    except Exception as exc:
        err_payload = {"error": "InternalServerError", "message": str(exc)}
        print(json.dumps(err_payload, ensure_ascii=False))
        return {"statusCode": 500, "body": json.dumps(err_payload, ensure_ascii=False)}
