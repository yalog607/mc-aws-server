"""
AWS Lambda điều khiển Minecraft Game Server – Tuần 2 (W2.3)
- Runtime: Python 3.12
- IAM Role: LabRole (có sẵn trong AWS Academy Learner Lab, không tạo IAM mới)
- Region: us-east-1
- Tags bắt buộc: Project=AutoGameServer, Owner=Hung-24110232

Endpoints (hỗ trợ cả API Gateway HTTP API v2 và REST API v1):
- GET  /status : Trả trạng thái EC2, Public IP:Port, PlayerCount (CloudWatch), Last Backup (S3)
- POST /start  : Kiểm tra IP whitelist + start_token (SSM), xử lý edge case và khởi động EC2
"""

import hmac
import json
import os
from datetime import datetime, timedelta, timezone

import boto3
from botocore.exceptions import ClientError

REGION = os.environ.get("AWS_REGION", "us-east-1")
S3_BUCKET = os.environ.get("S3_BUCKET", "mc-world-backup-24110291")
S3_BACKUP_PREFIX = os.environ.get("S3_BACKUP_PREFIX", "backups/")
GAME_PORT = int(os.environ.get("GAME_PORT", "25565"))
CW_NAMESPACE = os.environ.get("CW_NAMESPACE", "GameServer/Metrics")
CW_METRIC_NAME = os.environ.get("CW_METRIC_NAME", "PlayerCount")
ALLOWED_ORIGIN = os.environ.get("ALLOWED_ORIGIN", "*")

SSM_INSTANCE_ID = "/gameserver/instance_id"
SSM_ALLOWED_IPS = "/gameserver/allowed_ips"
SSM_START_TOKEN = "/gameserver/start_token"

ec2_client = boto3.client("ec2", region_name=REGION)
ssm_client = boto3.client("ssm", region_name=REGION)
cw_client = boto3.client("cloudwatch", region_name=REGION)
s3_client = boto3.client("s3", region_name=REGION)


def build_response(status_code: int, body: dict) -> dict:
    return {
        "statusCode": status_code,
        "headers": {
            "Content-Type": "application/json; charset=utf-8",
            "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
            "Access-Control-Allow-Methods": "GET,POST,OPTIONS",
            "Access-Control-Allow-Headers": "Content-Type,X-Start-Token",
        },
        "body": json.dumps(body, ensure_ascii=False),
    }


def get_ssm_param(name: str, decrypt: bool = False) -> str:
    resp = ssm_client.get_parameter(Name=name, WithDecryption=decrypt)
    return resp["Parameter"]["Value"].strip()


def extract_request_info(event: dict) -> tuple[str, str, str]:
    """Tương thích cả HTTP API (v2.0) và REST API (v1.0)."""
    req_ctx = event.get("requestContext") or {}
    http_info = req_ctx.get("http") or {}

    method = (http_info.get("method") or event.get("httpMethod") or "GET").upper()
    path = http_info.get("path") or event.get("rawPath") or event.get("path") or "/status"

    source_ip = (
        http_info.get("sourceIp")
        or (req_ctx.get("identity") or {}).get("sourceIp")
        or ""
    )
    if not source_ip:
        headers = {k.lower(): v for k, v in (event.get("headers") or {}).items()}
        xff = headers.get("x-forwarded-for", "")
        if xff:
            source_ip = xff.split(",")[0].strip()

    return method, path, source_ip


def parse_allowed_ips(raw_value: str) -> set[str]:
    ips = set()
    for item in raw_value.replace("\n", ",").split(","):
        cleaned = item.strip()
        if not cleaned:
            continue
        if cleaned.endswith("/32"):
            cleaned = cleaned[:-3]
        ips.add(cleaned)
    return ips


def get_latest_player_count(instance_id: str) -> int | None:
    """Đọc giá trị PlayerCount mới nhất từ CloudWatch trong 10 phút gần đây."""
    end_time = datetime.now(timezone.utc)
    start_time = end_time - timedelta(minutes=10)
    try:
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
        if not datapoints:
            return None
        latest = max(datapoints, key=lambda dp: dp["Timestamp"])
        return int(latest["Maximum"])
    except ClientError:
        return None


def get_latest_backup() -> dict | None:
    """Tìm file backup .tar.gz mới nhất trong S3 bucket."""
    if not S3_BUCKET:
        return None
    try:
        resp = s3_client.list_objects_v2(Bucket=S3_BUCKET, Prefix=S3_BACKUP_PREFIX)
        contents = resp.get("Contents") or []
        backups = [obj for obj in contents if obj["Key"].endswith(".tar.gz")]
        if not backups:
            return None
        latest = max(backups, key=lambda obj: obj["LastModified"])
        return {
            "key": latest["Key"],
            "file_name": latest["Key"].split("/")[-1],
            "last_modified": latest["LastModified"].astimezone(timezone.utc).isoformat(),
            "size_mb": round(latest["Size"] / (1024 * 1024), 2),
        }
    except ClientError:
        return None


def describe_game_instance(instance_id: str) -> dict:
    resp = ec2_client.describe_instances(InstanceIds=[instance_id])
    reservations = resp.get("Reservations") or []
    if not reservations or not reservations[0].get("Instances"):
        raise ValueError(f"Không tìm thấy EC2 Instance: {instance_id}")
    return reservations[0]["Instances"][0]


def handle_status(instance_id: str) -> dict:
    inst = describe_game_instance(instance_id)
    state = inst.get("State", {}).get("Name", "unknown")
    public_ip = inst.get("PublicIpAddress")
    player_count = get_latest_player_count(instance_id) if state == "running" else 0
    last_backup = get_latest_backup()

    return build_response(
        200,
        {
            "instance_id": instance_id,
            "state": state,
            "public_ip": public_ip,
            "game_port": GAME_PORT,
            "address": f"{public_ip}:{GAME_PORT}" if (state == "running" and public_ip) else None,
            "player_count": player_count,
            "last_backup": last_backup,
            "checked_at": datetime.now(timezone.utc).isoformat(),
        },
    )


def handle_start(event: dict, instance_id: str, source_ip: str) -> dict:
    # 1. Kiểm tra IP whitelist từ SSM Parameter Store
    allowed_raw = get_ssm_param(SSM_ALLOWED_IPS, decrypt=False)
    allowed_ips = parse_allowed_ips(allowed_raw)
    if allowed_ips and source_ip not in allowed_ips:
        return build_response(
            403,
            {
                "error": "Forbidden",
                "message": "IP của bạn không nằm trong danh sách được phép khởi động server.",
                "source_ip": source_ip,
            },
        )

    # 2. Kiểm tra start_token (SecureString) từ body JSON hoặc header X-Start-Token
    headers = {k.lower(): v for k, v in (event.get("headers") or {}).items()}
    provided_token = headers.get("x-start-token", "").strip()
    if not provided_token and event.get("body"):
        try:
            body_data = json.loads(event["body"])
            provided_token = str(body_data.get("token", "")).strip()
        except (ValueError, TypeError):
            return build_response(400, {"error": "Bad Request", "message": "Body JSON không hợp lệ."})

    expected_token = get_ssm_param(SSM_START_TOKEN, decrypt=True)
    if not provided_token or not hmac.compare_digest(provided_token, expected_token):
        return build_response(
            401,
            {
                "error": "Unauthorized",
                "message": "Thiếu hoặc sai start_token.",
            },
        )

    # 3. Kiểm tra trạng thái EC2 để chặn bấm Start trùng lặp / edge cases
    inst = describe_game_instance(instance_id)
    state = inst.get("State", {}).get("Name", "unknown")
    public_ip = inst.get("PublicIpAddress")

    if state == "running":
        return build_response(
            200,
            {
                "action": "already_running",
                "state": state,
                "public_ip": public_ip,
                "address": f"{public_ip}:{GAME_PORT}" if public_ip else None,
                "message": "Server đã đang chạy, không cần khởi động lại.",
            },
        )

    if state == "pending":
        return build_response(
            200,
            {
                "action": "already_starting",
                "state": state,
                "message": "Server đang trong quá trình khởi động, vui lòng chờ thêm vài giây.",
            },
        )

    if state == "stopping":
        return build_response(
            409,
            {
                "action": "busy_stopping",
                "state": state,
                "message": "Server đang dừng (stopping), vui lòng thử lại sau khoảng 30 giây.",
            },
        )

    if state != "stopped":
        return build_response(
            409,
            {
                "action": "invalid_state",
                "state": state,
                "message": f"Không thể khởi động server ở trạng thái '{state}'.",
            },
        )

    # 4. Chỉ gọi StartInstances khi EC2 chắc chắn đang stopped
    ec2_client.start_instances(InstanceIds=[instance_id])
    return build_response(
        200,
        {
            "action": "starting",
            "state": "pending",
            "instance_id": instance_id,
            "message": "Đã gửi lệnh khởi động Minecraft Server. IP mới sẽ xuất hiện sau khoảng 30–60 giây.",
        },
    )


def lambda_handler(event, context):
    method, path, source_ip = extract_request_info(event)

    if method == "OPTIONS":
        return build_response(200, {"ok": True})

    try:
        instance_id = get_ssm_param(SSM_INSTANCE_ID, decrypt=False)
        if not instance_id.startswith("i-"):
            return build_response(
                500,
                {"error": "ConfigurationError", "message": "SSM /gameserver/instance_id chưa có Instance ID hợp lệ."},
            )

        normalized_path = path.rstrip("/")
        if method == "GET" and normalized_path.endswith("/status"):
            return handle_status(instance_id)

        if method == "POST" and normalized_path.endswith("/start"):
            return handle_start(event, instance_id, source_ip)

        return build_response(
            404,
            {"error": "Not Found", "message": f"Route không hỗ trợ: {method} {path}"},
        )

    except ClientError as exc:
        code = exc.response.get("Error", {}).get("Code", "AWSClientError")
        return build_response(
            500,
            {"error": code, "message": f"Lỗi AWS API ({code}): {exc.response.get('Error', {}).get('Message', str(exc))}"},
        )
    except Exception as exc:
        return build_response(500, {"error": "InternalServerError", "message": str(exc)})
