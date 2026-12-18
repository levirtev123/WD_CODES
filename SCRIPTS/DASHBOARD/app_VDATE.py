from __future__ import annotations

import io
import os
import shutil
import smtplib
import subprocess
import sys
from datetime import datetime, timedelta
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText

import altair as alt
import oracledb
import pandas as pd
import streamlit as st
from dotenv import load_dotenv

MAIN_PANEL_COLOR = "#e8eef5"

st.set_page_config(
    page_title="RMS/WDW Reconciliation",
    page_icon="📊",
    layout="wide",
    initial_sidebar_state="expanded",
)

load_dotenv()

ENV_CONFIG = {
    "LATEST": {
        "user": os.getenv("LATEST_DB_USER"),
        "password": os.getenv("LATEST_DB_PASSWORD"),
        "dsn": os.getenv("LATEST_DB_DSN"),
    },
    "STAGE": {
        "user": os.getenv("STAGE_DB_USER"),
        "password": os.getenv("STAGE_DB_PASSWORD"),
        "dsn": os.getenv("STAGE_DB_DSN"),
    },
    "PROD": {
        "user": os.getenv("PROD_DB_USER"),
        "password": os.getenv("PROD_DB_PASSWORD"),
        "dsn": os.getenv("PROD_DB_DSN"),
    },
}

_DEFAULT_ORACLE_LIB = (
    "/opt/apps/oracle/product/19c/db_home1/lib"
    if sys.platform != "win32"
    else r"C:\Users\PAZHV001\Oracle\Oracle\instantclient_19_24\instantclient-basiclite-windows.x64-23.26.2.0.0\instantclient_23_0"
)
ORACLE_CLIENT_DIR = os.getenv("ORACLE_CLIENT_DIR", _DEFAULT_ORACLE_LIB)

try:
    oracledb.init_oracle_client(lib_dir=ORACLE_CLIENT_DIR)
except Exception as e:
    print(f"Oracle Client Initialization Error: {e}")


def inject_styles() -> None:
    st.markdown(
        """
<style>
@import url('https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap');

:root {
  --brand-navy: #003366;
  --brand-blue: #0066cc;
  --sidebar-bg: #ffe8e8;
  --main-panel: #e8eef5;
  --chart-area-bg: var(--main-panel);
  --surface: var(--main-panel);
  --surface-muted: #dce4ef;
  --border: #c5d0de;
  --text: #1e293b;
  --text-muted: #64748b;
  --success: #059669;
  --warning: #d97706;
  --danger: #dc2626;
  --shadow: none;
  --radius: 14px;
}

html, body, [class*="css"] {
  font-family: 'Inter', 'Segoe UI', Roboto, Arial, sans-serif !important;
}

.stApp {
  background: var(--main-panel);
  overflow-x: hidden;
}

header[data-testid="stHeader"] {
  display: none !important;
}

[data-testid="stAppViewContainer"] {
  padding-left: 0 !important;
  padding-right: 0 !important;
  max-width: 100% !important;
  gap: 0 !important;
}

[data-testid="stAppViewContainer"] > section.main {
  padding-left: 0 !important;
  padding-right: 0 !important;
  margin-left: 0 !important;
  margin-right: 0 !important;
}

[data-testid="stAppViewContainer"],
[data-testid="stAppViewContainer"] > section.main,
[data-testid="stMainBlockContainer"],
[data-testid="stMainBlockContainer"] > div {
  padding-top: 0 !important;
  margin-top: 0 !important;
}

section.main .block-container,
[data-testid="stAppViewBlockContainer"],
[data-testid="stMainBlockContainer"],
[data-testid="stMainBlockContainer"] > div,
.stMainBlockContainer,
div.block-container {
  max-width: 100% !important;
  width: 100% !important;
  padding-top: 0 !important;
  padding-left: 0 !important;
  padding-right: 0 !important;
  padding-bottom: 0.75rem !important;
  margin-left: 0 !important;
  margin-right: 0 !important;
  background: var(--main-panel) !important;
}

section.main {
  padding-left: 0 !important;
  padding-right: 0 !important;
  margin-left: 0 !important;
  margin-right: 0 !important;
  max-width: 100% !important;
}

section.main [data-testid="stVerticalBlock"] {
  background: var(--main-panel);
}

section.main [data-testid="stVerticalBlockBorderWrapper"] {
  background: var(--main-panel) !important;
  border: 1px solid var(--border) !important;
  box-shadow: none !important;
}

.dashboard-hero {
  text-align: center;
  padding: 0.75rem 0.5rem;
  border-radius: 0;
  background: linear-gradient(90deg, var(--brand-navy), var(--brand-blue));
  box-shadow: var(--shadow);
  margin: 0 0 0.4rem 0;
}
.dashboard-hero h1 {
  margin: 0;
  color: #fff !important;
  font-size: clamp(1rem, 1.5vw, 1.3rem) !important;
  font-weight: 700 !important;
  line-height: 1.2 !important;
}
.dashboard-hero p {
  color: rgba(255,255,255,0.92);
  margin: 0.12rem 0 0;
  font-size: clamp(0.7rem, 0.95vw, 0.82rem);
}

.context-bar {
  display: flex;
  flex-wrap: wrap;
  gap: 0.5rem 0.75rem;
  align-items: center;
  padding: 0.65rem 1rem;
  background: var(--main-panel);
  border: 1px solid var(--border);
  border-radius: 10px;
  margin-bottom: 0.4rem;
  font-size: 0.78rem;
  color: var(--text-muted);
}
.badge {
  display: inline-flex;
  align-items: center;
  padding: 0.2rem 0.65rem;
  border-radius: 999px;
  font-weight: 600;
  font-size: 0.75rem;
  letter-spacing: 0.02em;
}
.badge-env { background: #dbeafe; color: #1d4ed8; }
.badge-ok { background: #d1fae5; color: var(--success); }
.badge-warn { background: #fef3c7; color: var(--warning); }
.badge-date { background: #f1f5f9; color: var(--text); }

.section-card {
  background: var(--main-panel);
  border: 1px solid var(--border);
  border-radius: var(--radius);
  padding: 1rem 1.15rem 1.15rem;
  height: 100%;
}

.section-title {
  font-size: 1rem;
  font-weight: 600;
  color: var(--text);
  margin: 0 0 0.75rem;
  display: flex;
  align-items: center;
  gap: 0.35rem;
}

.kpi-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 0.75rem;
  margin-bottom: 1rem;
}
@media (max-width: 900px) {
  .kpi-grid { grid-template-columns: 1fr; }
}

.kpi-tile {
  background: var(--main-panel);
  border: 1px solid var(--border);
  border-radius: var(--radius);
  padding: 1rem 1.1rem;
  border-left: 4px solid var(--accent, var(--brand-blue));
}
.kpi-tile .label {
  font-size: 0.8rem;
  font-weight: 500;
  color: var(--text-muted);
  text-transform: uppercase;
  letter-spacing: 0.04em;
}
.kpi-tile .value {
  font-size: clamp(1.1rem, 1.8vw, 1.55rem);
  font-weight: 700;
  color: var(--text);
  line-height: 1.2;
  margin-top: 0.25rem;
}

section.main h2, section.main h3 {
  font-size: 0.95rem !important;
  margin-top: 0.15rem !important;
  margin-bottom: 0.3rem !important;
  padding-top: 0 !important;
}

section.main [data-testid="stVerticalBlock"] > div {
  gap: 0.3rem !important;
}

section.main div[data-testid="stHorizontalBlock"] {
  gap: 0.45rem !important;
  flex-wrap: wrap !important;
}

section.main [data-testid="stVerticalBlockBorderWrapper"]:has(.tsf-chart-area-root) {
  background: var(--chart-area-bg) !important;
  border: 1px solid var(--border) !important;
  border-radius: var(--radius);
  padding: 0.2rem 0.35rem 0.35rem;
}

section.main [data-testid="stVerticalBlockBorderWrapper"]:has(.tsf-chart-area-root)
  [data-testid="stVegaLiteChart"],
section.main [data-testid="stVerticalBlockBorderWrapper"]:has(.tsf-chart-area-root)
  [data-testid="stDataFrame"] {
  background: var(--chart-area-bg) !important;
}

.chart-panel {
  text-align: center;
}
.chart-panel .total-pill {
  display: inline-block;
  margin-top: 0.5rem;
  padding: 0.35rem 1rem;
  background: var(--surface-muted);
  border-radius: 999px;
  font-weight: 600;
  color: var(--text);
  font-size: 0.95rem;
}

[data-testid="stSidebar"],
[data-testid="stSidebar"] > div:first-child,
[data-testid="stSidebarContent"] {
  background: var(--sidebar-bg) !important;
}
[data-testid="stSidebar"] {
  border-right: 1px solid #f5b8b8;
  min-width: 15.5rem !important;
  max-width: 16.5rem !important;
  width: 16rem !important;
  transform: translateX(0) !important;
  visibility: visible !important;
  padding-left: 0.35rem !important;
  padding-right: 0.35rem !important;
}

/* Keep control panel always visible — hide collapse / expand toggles */
[data-testid="stSidebarCollapseButton"],
[data-testid="collapsedControl"],
[data-testid="stSidebarCollapsedControl"],
[data-testid="stHeader"] [data-testid="stToolbar"] button:first-child,
button[kind="headerNoPadding"] {
  display: none !important;
  pointer-events: none !important;
}

[data-testid="stSidebar"] .stMarkdown h2 {
  font-size: 1rem !important;
  color: var(--brand-navy) !important;
  margin-top: 0 !important;
}

[data-testid="stDataFrame"] {
  border-radius: 10px;
  overflow: hidden;
  border: 1px solid var(--border);
  background: var(--main-panel) !important;
}

[data-testid="stVegaLiteChart"],
[data-testid="stVegaLiteChart"] > div,
[data-testid="stVegaLiteChart"] canvas,
[data-testid="stVegaLiteChart"] svg {
  background: var(--chart-area-bg) !important;
}

section.main hr {
  border-color: var(--border);
  margin: 0.75rem 0;
}

section.main div[data-testid="column"] {
  background: var(--main-panel) !important;
}

@media (max-width: 768px) {
  div[data-testid="column"] {
    min-width: 100% !important;
    flex: 1 1 100% !important;
  }
}

.stSuccess {
  border-radius: 10px;
  border-left: 4px solid var(--success);
}
</style>
        """,
        unsafe_allow_html=True,
    )


def render_hero() -> None:
    st.markdown(
        """
<div class="dashboard-hero">
  <h1>RMS/WMS Reconciliation Dashboard</h1>
  <p>Operations Monitoring &amp; Validation Center</p>
</div>
        """,
        unsafe_allow_html=True,
    )


def render_context_bar(environment: str, display_curr: str, display_prev: str) -> None:
    st.markdown(
        f"""
<div class="context-bar">
  <span class="badge badge-env">{environment}</span>
  <span class="badge badge-date">VDATE: {display_curr}</span>
  <span class="badge badge-date">VDATE−1: {display_prev}</span>
</div>
        """,
        unsafe_allow_html=True,
    )

def kpi_tile(label: str, value: int | str, accent: str) -> str:
    return f"""
<div class="kpi-tile" style="--accent: {accent};">
  <div class="label">{label}</div>
  <div class="value">{value:,}</div>
</div>
"""


def reconciliation_badge(rms_total: int, wdw_total: int) -> str:
    if rms_total == wdw_total:
        return '<span class="badge badge-ok">TSF totals aligned</span>'
    delta = abs(rms_total - wdw_total)
    return f'<span class="badge badge-warn">Δ {delta} TSF mismatch (RMS {rms_total} vs WDW {wdw_total})</span>'


@st.cache_resource(show_spinner=False)
def get_connection(user: str, password: str, dsn: str):
    return oracledb.connect(user=user, password=password, dsn=dsn)


@st.cache_data(ttl=120, show_spinner=False)
def fetch_by_wms_kpis(
    _conn, date_str: str, date_str_prev: str
) -> tuple[int, int, int]:
    cursor = _conn.cursor()
    cursor.execute(
        """
        select count(*) from tsfhead t, tsfdetail s
        where t.tsf_no = s.tsf_no
        and t.tsf_type = 'SR'
        and trunc(t.create_date) = TO_DATE(:d, 'YYYY-MM-DD')
        and t.from_loc = '998'
        """,
        d=date_str_prev,
    )
    line_count = cursor.fetchone()[0]

    cursor.execute(
        """
        SELECT COUNT(DISTINCT t.tsf_no) AS BY_TSF_COUNT
        FROM tsfhead t
        JOIN tsfdetail d ON t.tsf_no = d.tsf_no
        WHERE t.tsf_type = 'SR'
        AND t.create_date >= TO_DATE(:d_prev, 'YYYY-MM-DD')
        AND t.create_date < TO_DATE(:d_curr, 'YYYY-MM-DD')
        AND t.from_loc = '998'
        """,
        d_prev=date_str_prev,
        d_curr=date_str,
    )
    transfer_count = cursor.fetchone()[0]

    cursor.execute(
        """
        select count(*) from tsfdetail td, tsfhead th
        where td.tsf_no = th.tsf_no
        and from_loc_type = 'W'
        and from_loc = '998'
        and TRUNC(td.LAST_UPDATE_DATETIME) = TO_DATE(:d, 'YYYY-MM-DD')
        and cancelled_qty <> 0
        """,
        d=date_str_prev,
    )
    cancel_count = cursor.fetchone()[0]
    cursor.close()
    return line_count, transfer_count, cancel_count


VDATE_ENTITY_COUNT_SQL = {
    "PO": {
        "rms": """
            select count(*) from ordhead t
            where trunc(t.written_date) = TO_DATE(:d, 'YYYY-MM-DD')
            and t.location = '201' and t.status = 'A'
        """,
        "wdw": """
            select count(*) from ordhead t
            where trunc(t.written_date) = TO_DATE(:d, 'YYYY-MM-DD')
            and t.location = '201' and t.status = 'A'
            and exists (
                select 1 from po_detail@WD_WDPR_WMS16_wdw.WDW.DISNEY.COM p
                where p.po_nbr = t.order_no
            )
        """,
    },
    "ASN": {
        "rms": """
            select count(*) from shipment shp
            where shp.to_loc = 200
            and trunc(shp.ship_date) = TO_DATE(:d, 'YYYY-MM-DD')
            and shp.asn is not null
        """,
        "wdw": """
            select count(*) from shipment shp
            where shp.to_loc = 200
            and trunc(shp.ship_date) = TO_DATE(:d, 'YYYY-MM-DD')
            and shp.asn is not null
            and exists (
                select 1 from asn@wd_rmsdas_wms16_wdw.wdw.disney.com a
                where a.asn_nbr = shp.asn
            )
        """,
    },
    "TSF": {
        "rms": """
            select count(*) from tsfhead t
            where t.tsf_type = 'SR'
            and trunc(t.create_date) = TO_DATE(:d, 'YYYY-MM-DD')
            and t.from_loc_type = 'W'
            and t.from_loc in ('201', '301')
        """,
        "wdw": """
            select count(*) from stock_order@WD_WDPR_WMS16_WDW.WDW.DISNEY.COM w
            where w.distro_nbr in (
                select t.tsf_no from tsfhead t
                where t.tsf_type = 'SR'
                and trunc(t.create_date) = TO_DATE(:d, 'YYYY-MM-DD')
                and t.from_loc_type = 'W'
                and t.from_loc in ('201', '301')
            )
        """,
    },
    "ITEM": {
        "rms": """
            select count(*) from item_master im
            where trunc(im.create_datetime) = TO_DATE(:d, 'YYYY-MM-DD')
            and im.item_level = im.tran_level
        """,
        "wdw": """
            select count(*) from item_master im
            where trunc(im.create_datetime) = TO_DATE(:d, 'YYYY-MM-DD')
            and im.item_level = im.tran_level
            and exists (
                select 1 from item_master@wd_rmsdas_wms16_wdw.wdw.disney.com w
                where w.item_id = im.item
            )
        """,
    },
}

# All RMS rows created on VDATE (same filters as reconciliation counts).
VDATE_FULL_EXPORT_SQL = {
    "PO": """
        select t.order_no, t.location, t.status, t.written_date
        from ordhead t
        where trunc(t.written_date) = TO_DATE(:d, 'YYYY-MM-DD')
        and t.location = '201' and t.status = 'A'
        order by t.order_no
    """,
    "ASN": """
        select shp.asn, shp.ship_date, shp.to_loc, shp.shipment
        from shipment shp
        where shp.to_loc = 200
        and trunc(shp.ship_date) = TO_DATE(:d, 'YYYY-MM-DD')
        and shp.asn is not null
        order by shp.ship_date, shp.asn
    """,
    "TSF": """
        select t.tsf_no, t.from_loc, t.create_date, t.tsf_type, t.from_loc_type
        from tsfhead t
        where t.tsf_type = 'SR'
        and trunc(t.create_date) = TO_DATE(:d, 'YYYY-MM-DD')
        and t.from_loc_type = 'W'
        and t.from_loc in ('201', '301')
        order by t.from_loc, t.tsf_no
    """,
    "ITEM": """
        select im.item, im.item_level, im.tran_level, im.create_datetime
        from item_master im
        where trunc(im.create_datetime) = TO_DATE(:d, 'YYYY-MM-DD')
        and im.item_level = im.tran_level
        order by im.item
    """,
}

MAX_EXPORT_ROWS = 10_000


@st.cache_data(ttl=120, show_spinner=False)
def fetch_vdate_full_export(_conn, date_str: str, entity: str) -> tuple[pd.DataFrame, bool]:
    query = VDATE_FULL_EXPORT_SQL[entity]
    cursor = _conn.cursor()
    cursor.execute(query, d=date_str)
    rows = cursor.fetchmany(MAX_EXPORT_ROWS + 1)
    columns = [col[0] for col in cursor.description]
    cursor.close()
    truncated = len(rows) > MAX_EXPORT_ROWS
    df = pd.DataFrame(rows[:MAX_EXPORT_ROWS], columns=columns)
    return df, truncated


def render_export_downloads(
    df: pd.DataFrame, file_prefix: str, entity: str, truncated: bool = False
) -> None:
    if df.empty:
        st.info(f"No {entity} records in RMS for this VDATE.")
        return
    cap = f"{len(df):,} row(s)"
    if truncated:
        cap += f" (export capped at {MAX_EXPORT_ROWS:,}; narrow date or use SQL for full pull)"
    st.caption(cap)
    st.dataframe(df, use_container_width=True, hide_index=True)
    col_x, col_y = st.columns(2)
    base = f"{file_prefix}_{entity}_VDATE"
    col_y.download_button(
        "Download CSV",
        df.to_csv(index=False),
        file_name=f"{base}.csv",
        mime="text/csv",
        use_container_width=True,
        key=f"csv_{base}",
    )
    try:
        buffer = io.BytesIO()
        df.to_excel(buffer, index=False, engine="openpyxl")
        buffer.seek(0)
        col_x.download_button(
            "Download Excel",
            buffer.getvalue(),
            file_name=f"{base}.xlsx",
            mime="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            use_container_width=True,
            key=f"xlsx_{base}",
        )
    except ImportError:
        col_x.caption("Install `openpyxl` for Excel export.")


@st.cache_data(ttl=120, show_spinner=False)
def fetch_vdate_entity_counts(_conn, date_str: str) -> pd.DataFrame:
    """RMS created on VDATE vs records found in WDW (same rules as gap drilldown)."""
    cursor = _conn.cursor()
    rows = []
    for entity, queries in VDATE_ENTITY_COUNT_SQL.items():
        cursor.execute(queries["rms"], d=date_str)
        rms_count = int(cursor.fetchone()[0])
        cursor.execute(queries["wdw"], d=date_str)
        wdw_count = int(cursor.fetchone()[0])
        rows.append(
            {
                "Entity": entity,
                "RMS": rms_count,
                "WDW": wdw_count,
                "Gap": max(rms_count - wdw_count, 0),
                "Aligned": rms_count == wdw_count,
            }
        )
    cursor.close()
    return pd.DataFrame(rows)


def build_rms_wdw_bar_chart(entity: str, rms: int, wdw: int) -> alt.Chart:
    df = pd.DataFrame({"System": ["RMS", "WDW"], "Count": [rms, wdw]})
    return (
        alt.Chart(df)
        .mark_bar(size=42)
        .encode(
            x=alt.X("System:N", title=None, axis=alt.Axis(labelAngle=0)),
            y=alt.Y("Count:Q", title="Record count"),
            color=alt.Color(
                "System:N",
                scale=alt.Scale(domain=["RMS", "WDW"], range=["#0066cc", "#5ba3e8"]),
                legend=None,
            ),
            tooltip=["System", "Count"],
        )
        .properties(title=f"{entity} — RMS vs WDW (VDATE)", height=175, background=MAIN_PANEL_COLOR)
        .configure_view(strokeWidth=0, fill=MAIN_PANEL_COLOR)
        .configure_title(fontSize=11, fontWeight=600, anchor="start", color="#1e293b")
    )


def render_entity_comparison_panel(entity: str, rms: int, wdw: int, aligned: bool) -> None:
    with st.container(border=True):
        st.markdown(
            '<span class="tsf-chart-area-root" aria-hidden="true"></span>',
            unsafe_allow_html=True,
        )
        if aligned:
            st.success(f"{entity}: aligned (RMS {rms:,} / WDW {wdw:,})")
        else:
            st.error(f"{entity}: discrepancy (RMS {rms:,} vs WDW {wdw:,})")
        st.altair_chart(
            build_rms_wdw_bar_chart(entity, rms, wdw),
            use_container_width=True,
            key=f"cmp_chart_{entity.lower()}",
        )


def _discrepancy_email_body(
    environment: str,
    date_str: str,
    display_date: str,
    summary: pd.DataFrame,
) -> str:
    bad = summary[~summary["Aligned"]]
    host_label = os.getenv("MAIL_HOSTNAME", "")
    if not host_label and hasattr(os, "uname"):
        host_label = os.uname().nodename  # e.g. ip-10-182-53-129 on EC2
    lines = [
        "RMS/WMS reconciliation discrepancies detected.",
        f"Environment: {environment}",
        f"VDATE: {display_date} ({date_str})",
    ]
    if host_label:
        lines.append(f"Host: {host_label}")
    lines.extend(
        [
            "AWS RHEL9 / wdprapps SMTP",
            "",
            "Entity | RMS | WDW | Gap",
            "-------|-----|-----|----",
        ]
    )
    for _, row in bad.iterrows():
        lines.append(f"{row['Entity']} | {row['RMS']} | {row['WDW']} | {row['Gap']}")
    return "\n".join(lines)


def _snail_relay_smtp_url(smtp_host: str) -> str:
    """URL for s-nail -S smtp=smtp://... (EC2: smtp://relay.disney.com:25)."""
    relay = (os.getenv("SMTP_SNAIL_RELAY") or os.getenv("SMTP_MTA_URL") or "").strip()
    if relay:
        return relay if relay.startswith("smtp://") else f"smtp://{relay}"
    host = smtp_host.strip().strip('"').strip("'")
    port = (os.getenv("SMTP_PORT") or "25").strip()
    return f"smtp://{host}:{port}"


def _snail_settings(smtp_host: str) -> list[str]:
    """s-nail -S flags that match the working RHEL9 relay command."""
    settings = [f"smtp={_snail_relay_smtp_url(smtp_host)}"]
    smtp_auth = (os.getenv("SNAIL_SMTP_AUTH") or "none").strip()
    if smtp_auth:
        settings.append(f"smtp-auth={smtp_auth}")
    ssl_verify = (os.getenv("SNAIL_SSL_VERIFY") or "ignore").strip()
    if ssl_verify:
        settings.append(f"ssl-verify={ssl_verify}")
    extra = (os.getenv("SNAIL_EXTRA_SETTINGS") or "").strip()
    if extra:
        settings.extend(part.strip() for part in extra.split(",") if part.strip())
    return settings


def _send_discrepancy_email_snail(
    mail_from: str,
    mail_to: str,
    subject: str,
    body: str,
    smtp_host: str,
) -> tuple[bool, str]:
    # SECURITY-REVIEW: subprocess to s-nail; no credentials in command (relay on EC2).
    snail_bin = os.getenv("S_NAIL_BIN", "") or shutil.which("s-nail") or shutil.which("mail")
    if not snail_bin:
        return False, "s-nail not found on PATH"

    host_clean = smtp_host.strip().strip('"').strip("'")
    cmd: list[str] = [snail_bin, "-r", mail_from, "-s", subject]
    for setting in _snail_settings(host_clean):
        cmd.extend(["-S", setting])
    cmd.append(mail_to)

    try:
        proc = subprocess.run(
            cmd,
            input=body,
            text=True,
            capture_output=True,
            timeout=60,
            check=False,
        )
    except subprocess.TimeoutExpired:
        return False, "s-nail timed out after 60s"
    except OSError as exc:
        return False, f"s-nail failed to start: {exc}"

    if proc.returncode != 0:
        err = (proc.stderr or proc.stdout or "").strip()
        return False, f"s-nail exit {proc.returncode}: {err[:500]}"
    return True, f"Alert email sent via s-nail to {mail_to}"


def _send_discrepancy_email_smtp(
    mail_from: str,
    mail_to: str,
    subject: str,
    body: str,
    smtp_host: str,
) -> tuple[bool, str]:
    smtp_port = int(os.getenv("SMTP_PORT", "25"))
    smtp_user = os.getenv("SMTP_USER", "")
    smtp_password = os.getenv("SMTP_PASSWORD", "")
    use_tls = os.getenv("SMTP_USE_TLS", "true").lower() in ("1", "true", "yes")

    msg = MIMEMultipart()
    msg["From"] = mail_from
    msg["To"] = mail_to
    msg["Subject"] = subject
    msg.attach(MIMEText(body, "plain"))

    try:
        with smtplib.SMTP(smtp_host, smtp_port, timeout=30) as server:
            if use_tls:
                server.starttls()
            if smtp_user and smtp_password:
                server.login(smtp_user, smtp_password)
            server.sendmail(mail_from, [mail_to], msg.as_string())
        return True, f"Alert email sent via SMTP to {mail_to}"
    except Exception as exc:
        return False, f"SMTP email failed: {exc}"


def send_discrepancy_email(
    environment: str,
    date_str: str,
    display_date: str,
    summary: pd.DataFrame,
) -> tuple[bool, str]:
    mail_to = os.getenv("ALERT_EMAIL_TO", "")
    mail_from = os.getenv(
        "ALERT_EMAIL_FROM",
        "WDPR.SIMBA-OR.Server-Latest@disney.com",
    )
    smtp_host = os.getenv("SMTP_HOST", "relay.disney.com")

    if not mail_to:
        return False, "Email skipped: set ALERT_EMAIL_TO in .env"

    subject = f"[RMS/WDW] Discrepancies on {display_date} ({environment})"
    body = _discrepancy_email_body(environment, date_str, display_date, summary)

    backend = os.getenv("MAIL_BACKEND", "auto").lower()
    if backend in ("snail", "s-nail"):
        ok, msg = _send_discrepancy_email_snail(
            mail_from, mail_to, subject, body, smtp_host
        )
        if ok:
            return ok, msg
        ok_smtp, msg_smtp = _send_discrepancy_email_smtp(
            mail_from, mail_to, subject, body, smtp_host
        )
        if ok_smtp:
            return True, f"{msg_smtp} (after s-nail failed: {msg[:120]})"
        return False, f"{msg} | SMTP fallback: {msg_smtp}"
    if backend == "smtp":
        return _send_discrepancy_email_smtp(
            mail_from, mail_to, subject, body, smtp_host
        )

    # auto: s-nail on Linux EC2, else SMTP (e.g. local Windows dev)
    if sys.platform != "win32" and (shutil.which("s-nail") or shutil.which("mail")):
        ok, msg = _send_discrepancy_email_snail(
            mail_from, mail_to, subject, body, smtp_host
        )
        if ok:
            return ok, msg
        ok_smtp, msg_smtp = _send_discrepancy_email_smtp(
            mail_from, mail_to, subject, body, smtp_host
        )
        if ok_smtp:
            return True, msg_smtp
        return False, f"s-nail: {msg} | SMTP: {msg_smtp}"
    return _send_discrepancy_email_smtp(
        mail_from, mail_to, subject, body, smtp_host
    )


def maybe_send_discrepancy_alert(
    environment: str,
    date_str: str,
    display_date: str,
    summary: pd.DataFrame,
    alerts_enabled: bool,
) -> None:
    if not alerts_enabled or summary["Aligned"].all():
        return
    alert_id = f"{environment}|{date_str}|" + "|".join(
        f"{row['Entity']}:{row['RMS']}:{row['WDW']}"
        for _, row in summary.iterrows()
        if not row["Aligned"]
    )
    if st.session_state.get("last_discrepancy_alert_id") == alert_id:
        st.info("Discrepancy email already sent for this result (this session).")
        return
    ok, message = send_discrepancy_email(environment, date_str, display_date, summary)
    if ok:
        st.session_state["last_discrepancy_alert_id"] = alert_id
        st.success(message)
    else:
        st.warning(message)


# TSF drilldown uses the same rules as the donut charts (stock_order vs tsfhead).
TSF_RMS_WDW_GAP_SQL = """
    select
        t.tsf_no,
        t.from_loc as rms_warehouse,
        'Missing in WDW stock_order' as gap_reason
    from tsfhead t
    where t.tsf_type = 'SR'
    and trunc(t.create_date) = TO_DATE(:d, 'YYYY-MM-DD')
    and t.from_loc_type = 'W'
    and t.from_loc in ('201', '301')
    and not exists (
        select 1
        from stock_order@WD_WDPR_WMS16_WDW.WDW.DISNEY.COM w
        where w.distro_nbr = t.tsf_no
    )
    order by t.from_loc, t.tsf_no
"""

DRILLDOWN_QUERIES = {
    "PO": """
        select order_no from ordhead t
        where trunc(t.written_date) = TO_DATE(:d, 'YYYY-MM-DD')
        and t.location = '201' and status = 'A'
        and not exists (
            select 1 from po_detail@WD_WDPR_WMS16_wdw.WDW.DISNEY.COM
            where po_nbr = t.order_no
        )
    """,
    "ASN": """
        select * from shipment shp
        where to_loc = 200 and trunc(ship_date) = TO_DATE(:d, 'YYYY-MM-DD')
        and not exists (
            select 1 from asn@wd_rmsdas_wms16_wdw.wdw.disney.com
            where asn_nbr = shp.asn
        ) and ASN is not null
        order by ship_date
    """,
    "TSF": TSF_RMS_WDW_GAP_SQL,
    "ITEM": """
        select * from item_master im
        where trunc(im.create_datetime) = TO_DATE(:d, 'YYYY-MM-DD')
        and im.item_level = im.tran_level
        and not exists (
            select 1 from item_master@wd_rmsdas_wms16_wdw.wdw.disney.com
            where item_id = im.item
        )
    """,
}

DRILLDOWN_SUCCESS = {
    "PO": "No PO missing in WDW from RMS",
    "ASN": "No ASN missing in WDW from RMS",
    "TSF": "No TSF gaps between RMS tsfhead and WDW stock_order (same logic as charts)",
    "ITEM": "No ITEM missing in WDW from RMS",
}


def run_drilldown(
    conn, date_str: str, data_type: str, success_msg: str, export_prefix: str
) -> None:
    query = DRILLDOWN_QUERIES[data_type]
    if not success_msg:
        success_msg = f"✅ {DRILLDOWN_SUCCESS[data_type]} on selected date"
    with st.spinner(f"Loading {data_type} gaps…"):
        cursor = conn.cursor()
        cursor.execute(query, d=date_str)
        detail_rows = cursor.fetchmany(200)
        if detail_rows:
            columns = [col[0] for col in cursor.description]
            df_detail = pd.DataFrame(detail_rows, columns=columns)
            st.caption(f"{len(df_detail)} gap record(s) shown (max 200 — not full day extract)")
            st.dataframe(df_detail, use_container_width=True, hide_index=True)

            col_x, col_y = st.columns(2)
            col_y.download_button(
                "Download CSV",
                df_detail.to_csv(index=False),
                file_name=f"{export_prefix}_{data_type}.csv",
                mime="text/csv",
                use_container_width=True,
            )
            try:
                buffer = io.BytesIO()
                df_detail.to_excel(buffer, index=False, engine="openpyxl")
                buffer.seek(0)
                col_x.download_button(
                    "Download Excel",
                    buffer.getvalue(),
                    file_name=f"{export_prefix}_{data_type}.xlsx",
                    mime="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    use_container_width=True,
                )
            except ImportError:
                col_x.caption("Install `openpyxl` for Excel export.")
        else:
            st.success(success_msg)
        cursor.close()


inject_styles()

with st.sidebar:
    st.markdown("## Controls")
    business_date = st.date_input("Business Date", value=datetime.today().date())
    environment = st.selectbox("Environment", ["PROD", "STAGE", "LATEST"])
    send_email_alerts = st.checkbox(
        "Send email on discrepancy",
        value=True,
        help="EC2: uses s-nail + smtp.wdprapps.disney.com when MAIL_BACKEND=auto/snail",
    )
    st.divider()
    if st.button("Refresh data", type="primary", use_container_width=True):
        st.cache_data.clear()
        st.rerun()
    st.caption(f"Last loaded: {datetime.now().strftime('%H:%M:%S')}")

render_hero()

date_str = business_date.strftime("%Y-%m-%d")
date_str_prev = (business_date - timedelta(days=1)).strftime("%Y-%m-%d")
display_prev_date = (business_date - timedelta(days=1)).strftime("%d %b %Y")
display_curr_date = business_date.strftime("%d %b %Y")

render_context_bar(environment, display_curr_date, display_prev_date)

cfg = ENV_CONFIG[environment]
if not all([cfg["user"], cfg["password"], cfg["dsn"]]):
    st.error(
        f"Database credentials for **{environment}** are missing. "
        "Check your `.env` file (PROD_DB_USER, PROD_DB_PASSWORD, PROD_DB_DSN, etc.)."
    )
    st.stop()

try:
    conn = get_connection(cfg["user"], cfg["password"], cfg["dsn"])
except Exception:
    st.error("Could not connect to the database. Verify network, DSN, and credentials.")
    st.stop()

with st.spinner("Loading dashboard metrics…"):
    line_count, transfer_count, cancel_count = fetch_by_wms_kpis(
        conn, date_str, date_str_prev
    )
    entity_summary = fetch_vdate_entity_counts(conn, date_str)

st.markdown(
    f"""
<div class="section-card" style="margin-bottom: 1rem;">
  <p class="section-title">📊 BY-WMS Validation (VDATE−1)</p>
  <div class="kpi-grid">
    {kpi_tile("Line Count", line_count, "#0066cc")}
    {kpi_tile("RMS Transfers", transfer_count, "#7c3aed")}
    {kpi_tile("Order Cancellation", cancel_count, "#dc2626")}
  </div>
</div>
    """,
    unsafe_allow_html=True,
)

st.subheader(f"VDATE reconciliation — {display_curr_date}")
st.caption(
    "Counts all PO, ASN, TSF, and ITEM **created in RMS on VDATE**, compared to matching records in WDW."
)

if entity_summary["Aligned"].all():
    st.markdown(
        '<span class="badge badge-ok">All entities aligned on VDATE</span>',
        unsafe_allow_html=True,
    )
else:
    st.markdown(
        '<span class="badge badge-warn">One or more entities have discrepancies on VDATE</span>',
        unsafe_allow_html=True,
    )

st.dataframe(
    entity_summary,
    use_container_width=True,
    hide_index=True,
)

maybe_send_discrepancy_alert(
    environment,
    date_str,
    display_curr_date,
    entity_summary,
    send_email_alerts,
)

r1c1, r1c2 = st.columns(2, gap="small")
r2c1, r2c2 = st.columns(2, gap="small")
panels = [(r1c1, "PO"), (r1c2, "ASN"), (r2c1, "TSF"), (r2c2, "ITEM")]
for col, entity in panels:
    row = entity_summary.loc[entity_summary["Entity"] == entity].iloc[0]
    with col:
        render_entity_comparison_panel(
            entity,
            int(row["RMS"]),
            int(row["WDW"]),
            bool(row["Aligned"]),
        )

st.markdown("---")

with st.container(border=True):
    st.subheader(f"Download all RMS records for VDATE ({display_curr_date})")
    st.caption(
        "Full list of PO, ASN, TSF, and ITEM **created in RMS on the business date** "
        "(same scope as the reconciliation counts). Use CSV or Excel below."
    )
    export_entity = st.selectbox(
        "Entity to export",
        ["PO", "ASN", "TSF", "ITEM"],
        key="vdate_full_export_entity",
    )
    if st.button("Load export preview", key="load_vdate_export"):
        st.session_state["vdate_export_loaded"] = export_entity
    if st.session_state.get("vdate_export_loaded") == export_entity:
        with st.spinner(f"Loading all {export_entity} for VDATE…"):
            df_export, export_truncated = fetch_vdate_full_export(
                conn, date_str, export_entity
            )
        render_export_downloads(
            df_export,
            f"{environment.lower()}_vdate",
            export_entity,
            export_truncated,
        )

st.markdown("---")

with st.container(border=True):
    st.subheader(f"Gap detail only (missing in WDW) — VDATE ({display_curr_date})")
    st.caption("Shows reconciliation **gaps** only, not every record created that day.")
    data_type = st.selectbox(
        "Select entity",
        ["PO", "ASN", "TSF", "ITEM"],
        key="vdate_gap_detail",
    )
    run_drilldown(
        conn,
        date_str,
        data_type,
        f"✅ {DRILLDOWN_SUCCESS[data_type]} on VDATE",
        "vdate",
    )

