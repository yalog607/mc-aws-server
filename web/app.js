// Thay bằng Invoke URL của API Gateway sau khi deploy (không có dấu "/" ở cuối)
const API_BASE_URL = "https://b8epvix3zg.execute-api.us-east-1.amazonaws.com/prod";

const NORMAL_POLL_MS = 10000;
const FAST_POLL_MS = 5000;

const elBadge = document.getElementById("status-badge");
const elAddress = document.getElementById("server-address");
const elInstanceId = document.getElementById("instance-id");
const elPlayerCount = document.getElementById("player-count");
const elBackupName = document.getElementById("backup-name");
const elBackupMeta = document.getElementById("backup-meta");
const elCopyBtn = document.getElementById("copy-btn");
const elStartBtn = document.getElementById("start-btn");
const elRefreshBtn = document.getElementById("refresh-btn");
const elTokenInput = document.getElementById("token-input");
const elFeedback = document.getElementById("feedback");
const elLastUpdated = document.getElementById("last-updated");
const elPollingInfo = document.getElementById("polling-info");

let currentState = "unknown";
let currentAddress = null;
let pollTimer = null;

// Khôi phục token tạm trong phiên trình duyệt (nếu có)
const savedToken = sessionStorage.getItem("mc_start_token");
if (savedToken) {
  elTokenInput.value = savedToken;
}

function setFeedback(message, type = "") {
  elFeedback.textContent = message;
  elFeedback.className = `feedback ${type}`.trim();
}

function formatDateTime(isoStr) {
  if (!isoStr) return "—";
  const d = new Date(isoStr);
  return d.toLocaleString("vi-VN", { hour12: false });
}

function renderStatus(data) {
  currentState = data.state || "unknown";
  currentAddress = data.address || null;

  const labelMap = {
    running: "Đang chạy (Running)",
    stopped: "Đã tắt (Stopped)",
    pending: "Đang khởi động...",
    stopping: "Đang tắt...",
  };
  elBadge.textContent = labelMap[currentState] || currentState;
  elBadge.className = `badge badge-${
    ["running", "stopped", "pending", "stopping"].includes(currentState) ? currentState : "unknown"
  }`;

  elInstanceId.textContent = `Instance: ${data.instance_id || "—"}`;
  elAddress.textContent = currentAddress || (currentState === "pending" ? "Đang cấp Public IP..." : "Server đang tắt");
  elCopyBtn.disabled = !currentAddress;

  if (currentState === "running") {
    elPlayerCount.textContent =
      data.player_count === null || data.player_count === undefined ? "0 (chưa có metric)" : String(data.player_count);
  } else {
    elPlayerCount.textContent = "0";
  }

  if (data.last_backup) {
    elBackupName.textContent = data.last_backup.file_name || data.last_backup.key;
    elBackupMeta.textContent = `Thời gian: ${formatDateTime(data.last_backup.last_modified)} | Dung lượng: ${data.last_backup.size_mb} MB`;
  } else {
    elBackupName.textContent = "Chưa có file backup .tar.gz";
    elBackupMeta.textContent = "Backup sẽ xuất hiện sau khi script backup chạy lần đầu";
  }

  // Chỉ cho phép bấm Start khi EC2 đang stopped
  elStartBtn.disabled = currentState !== "stopped";
  elLastUpdated.textContent = `Cập nhật lúc: ${formatDateTime(data.checked_at || new Date().toISOString())}`;

  // Tăng tốc polling khi server đang pending hoặc stopping
  const nextInterval = currentState === "pending" || currentState === "stopping" ? FAST_POLL_MS : NORMAL_POLL_MS;
  elPollingInfo.textContent = `Tự động cập nhật mỗi ${nextInterval / 1000} giây`;
  scheduleNextPoll(nextInterval);
}

function scheduleNextPoll(delayMs) {
  if (pollTimer) clearTimeout(pollTimer);
  pollTimer = setTimeout(fetchStatus, delayMs);
}

async function fetchStatus() {
  if (API_BASE_URL.includes("<api-id>")) {
    elBadge.textContent = "Chưa cấu hình API URL";
    elBadge.className = "badge badge-unknown";
    setFeedback("Hãy cập nhật API_BASE_URL trong web/app.js bằng Invoke URL của API Gateway.", "warn");
    return;
  }

  try {
    const res = await fetch(`${API_BASE_URL}/status`, { method: "GET" });
    const data = await res.json();
    if (!res.ok) {
      throw new Error(data.message || `HTTP ${res.status}`);
    }
    renderStatus(data);
  } catch (err) {
    elBadge.textContent = "Mất kết nối API";
    elBadge.className = "badge badge-unknown";
    setFeedback(`Không thể tải trạng thái: ${err.message}`, "err");
    scheduleNextPoll(NORMAL_POLL_MS);
  }
}

async function startServer() {
  const token = elTokenInput.value.trim();
  if (!token) {
    setFeedback("Vui lòng nhập Start Token trước khi bấm Start Server.", "warn");
    elTokenInput.focus();
    return;
  }

  sessionStorage.setItem("mc_start_token", token);
  elStartBtn.disabled = true;
  setFeedback("Đang gửi yêu cầu khởi động server...", "warn");

  try {
    const res = await fetch(`${API_BASE_URL}/start`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Start-Token": token,
      },
      body: JSON.stringify({ token }),
    });
    const data = await res.json();

    if (res.status === 403) {
      setFeedback(`Bị chặn truy cập (403): ${data.message || "IP không nằm trong danh sách cho phép."}`, "err");
      elStartBtn.disabled = currentState !== "stopped";
      return;
    }
    if (res.status === 401) {
      setFeedback(`Sai token (401): ${data.message || "Vui lòng kiểm tra lại Start Token."}`, "err");
      elStartBtn.disabled = currentState !== "stopped";
      return;
    }
    if (!res.ok) {
      setFeedback(`Lỗi (${res.status}): ${data.message || "Không thể khởi động server."}`, "err");
      elStartBtn.disabled = currentState !== "stopped";
      return;
    }

    setFeedback(data.message || "Đã gửi lệnh khởi động thành công!", "ok");
    await fetchStatus();
  } catch (err) {
    setFeedback(`Lỗi kết nối khi gọi /start: ${err.message}`, "err");
    elStartBtn.disabled = currentState !== "stopped";
  }
}

elCopyBtn.addEventListener("click", async () => {
  if (!currentAddress) return;
  try {
    await navigator.clipboard.writeText(currentAddress);
    elCopyBtn.textContent = "Đã Copy!";
    setTimeout(() => (elCopyBtn.textContent = "Copy IP"), 1800);
  } catch {
    setFeedback(`Copy thủ công địa chỉ: ${currentAddress}`, "warn");
  }
});

elStartBtn.addEventListener("click", startServer);
elRefreshBtn.addEventListener("click", () => {
  setFeedback("Đang làm mới trạng thái...", "");
  fetchStatus();
});

fetchStatus();
