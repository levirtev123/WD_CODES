#!/bin/bash
# RMS/WMS Streamlit dashboard — EC2 (RHEL9, Python 3.9 venv)
set -euo pipefail

APP_DIR="/opt/apps/WDPRApps/batch/wdpr/rms_dashboard"
ORACLE_HOME="/opt/apps/oracle/product/19c/db_home1"
PORT="8510"
LOG_FILE="${APP_DIR}/dashboard.log"
PID_FILE="${APP_DIR}/dashboard.pid"

export ORACLE_HOME
export LD_LIBRARY_PATH="${ORACLE_HOME}/lib:${LD_LIBRARY_PATH:-}"
export PATH="${ORACLE_HOME}/bin:${PATH}"
# Used by app.py oracledb.init_oracle_client (same as lib_dir default on Linux)
export ORACLE_CLIENT_DIR="${ORACLE_HOME}/lib"

cd "${APP_DIR}"

if [[ ! -f "${APP_DIR}/venv/bin/activate" ]]; then
  echo "ERROR: venv not found at ${APP_DIR}/venv"
  exit 1
fi

# shellcheck source=/dev/null
source "${APP_DIR}/venv/bin/activate"

if [[ -f "${PID_FILE}" ]] && kill -0 "$(cat "${PID_FILE}")" 2>/dev/null; then
  echo "Dashboard already running (PID $(cat "${PID_FILE}")). Stop it first or use restart_dashboard.sh"
  exit 1
fi

if ss -tln 2>/dev/null | grep -q ":${PORT} "; then
  echo "WARNING: port ${PORT} is already in use. Check: ss -tln | grep ${PORT}"
fi

nohup streamlit run app.py \
  --server.address 0.0.0.0 \
  --server.port "${PORT}" \
  >> "${LOG_FILE}" 2>&1 &

echo $! > "${PID_FILE}"
echo "RMS Dashboard started (PID $(cat "${PID_FILE}"))"
echo "Log: ${LOG_FILE}"
echo "URL: http://$(hostname -f 2>/dev/null || hostname):${PORT}"

