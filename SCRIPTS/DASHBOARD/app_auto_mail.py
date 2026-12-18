from __future__ import annotations

import io
import os
import sys
import time
from datetime import datetime, timedelta
from pathlib import Path

import altair as alt
import oracledb
import pandas as pd
import streamlit as st
from dotenv import load_dotenv

# EC2: ensure imports work when Streamlit cwd is not the app folder
_APP_DIR = Path(__file__).resolve().parent
if str(_APP_DIR) not in sys.path:
    sys.path.insert(0, str(_APP_DIR))

try:
    import reconcile_lib as lib
except ModuleNotFoundError:
    st.set_page_config(page_title="RMS/WDW Reconciliation", layout="wide")
    st.error(
        "Missing **reconcile_lib.py**. Copy it into the same folder as app.py on the "
        f"server, then restart Streamlit.\n\n"
        f"Expected path: `{_APP_DIR / 'reconcile_lib.py'}`"
    )
    st.stop()

# ---------------------------------------------------------------
# Application bootstrap
# ---------------------------------------------------------------

MAIN_PANEL_COLOR = "#e8eef5"

st.set_page_config(
    page_title="RMS/WDW Reconciliation",
    page_icon="📊",
    layout="wide",
    initial_sidebar_state="expanded",
)

load_dotenv()

# 0 = no background rerun (recommended on EC2; use cron for unattended mail)
_dash_refresh = int(os.getenv("DASHBOARD_AUTO_REFRESH_SECONDS", "0") or "0")
DASHBOARD_CACHE_TTL = max(
    60, _dash_refresh if _dash_refresh > 0 else int(os.getenv("DASHBOARD_CACHE_TTL", "300"))
)

# ---------------------------------------------------------------
# Environment credentials (.env per PROD / STAGE / LATEST)
# ---------------------------------------------------------------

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

# ---------------------------------------------------------------
# Oracle thick client initialization
# ---------------------------------------------------------------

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


# ---------------------------------------------------------------
# Global CSS (main panel, sidebar, charts, dataframes)
# ---------------------------------------------------------------

def inject_styles() -> None:
    st.markdown(
        """
<style>
/* System fonts only — avoids slow/blocked Google Fonts fetch on EC2 */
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

/* st.dataframe (Streamlit ≥1.29) renders on a canvas — do NOT force backgrounds on
   inner nodes; that hid all cell text. Match panel color via [theme] in .streamlit/config.toml. */
[data-testid="stDataFrame"] {
  border-radius: 10px;
  border: 1px solid var(--border);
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


# ---------------------------------------------------------------
# Dashboard chrome (hero, context bar, KPI tiles, badges)
# ---------------------------------------------------------------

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
  <span class="badge badge-date">Business Date: {display_curr}</span>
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

# ---------------------------------------------------------------
# Database connection (cached session + reconnect on idle timeout)
# ---------------------------------------------------------------

@st.cache_resource(show_spinner=False)
def _open_oracle_connection(user: str, password: str, dsn: str):
    return oracledb.connect(user=user, password=password, dsn=dsn)


def get_connection(user: str, password: str, dsn: str):
    """Return a live connection; drop and reopen if Oracle closed the idle session."""
    conn = _open_oracle_connection(user, password, dsn)
    timeout_ms = int(os.getenv("ORACLE_CALL_TIMEOUT_MS", "120000"))
    try:
        conn.call_timeout = timeout_ms
    except Exception:
        pass
    if os.getenv("ORACLE_SKIP_PING", "false").lower() not in ("1", "true", "yes"):
        try:
            conn.ping()
        except oracledb.Error:
            _open_oracle_connection.clear()
            conn = _open_oracle_connection(user, password, dsn)
            try:
                conn.call_timeout = timeout_ms
            except Exception:
                pass
    return conn


def clear_oracle_connection_cache() -> None:
    _open_oracle_connection.clear()


def invalidate_dashboard_cache() -> None:
    """Clear query + DB session cache when environment or business date changes."""
    st.cache_data.clear()
    clear_oracle_connection_cache()
    st.session_state.pop("vdate_export_loaded", None)
    st.session_state.pop("vdate_gap_loaded", None)


# ---------------------------------------------------------------
# BY-WMS validation KPIs (business date − 1)
# ---------------------------------------------------------------

def _run_by_wms_kpis(
    conn, date_str: str, date_str_prev: str
) -> tuple[int, int, int]:
    cursor = conn.cursor()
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


@st.cache_data(ttl=DASHBOARD_CACHE_TTL, show_spinner=False)
def load_dashboard_metrics(
    date_str: str, date_str_prev: str, environment: str
) -> tuple[tuple[int, int, int], pd.DataFrame, float]:
    """One cached load for KPIs + reconciliation (avoids blocking the UI on extra round-trips)."""
    cfg = ENV_CONFIG[environment]
    user, password, dsn = cfg["user"], cfg["password"], cfg["dsn"]
    if not all([user, password, dsn]):
        raise ValueError(f"Missing credentials for {environment}")
    t0 = time.perf_counter()
    load_by_wms = os.getenv("DASHBOARD_LOAD_BY_WMS", "true").lower() in (
        "1",
        "true",
        "yes",
    )
    if load_by_wms:
        conn = get_connection(user, password, dsn)
        kpis = _run_by_wms_kpis(conn, date_str, date_str_prev)
    else:
        kpis = (0, 0, 0)
    summary = lib.fetch_vdate_entity_summary_standalone(
        date_str, str(user), str(password), str(dsn)
    )
    return kpis, summary, time.perf_counter() - t0


# ---------------------------------------------------------------
# Download all entities — full-day RMS extract SQL (per entity)
# ---------------------------------------------------------------

VDATE_FULL_EXPORT_SQL = {
    "PO": """
        select t.order_no, t.location, t.status, t.written_date
        from ordhead t
        where trunc(t.written_date) = TO_DATE(:d, 'YYYY-MM-DD')
        and t.location = '201'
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
        where trunc(t.create_date) = TO_DATE(:d, 'YYYY-MM-DD')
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


# ---------------------------------------------------------------
# Cached data loaders + export preview UI
# ---------------------------------------------------------------

@st.cache_data(ttl=DASHBOARD_CACHE_TTL, show_spinner=False)
def fetch_vdate_full_export(
    date_str: str, entity: str, environment: str
) -> tuple[pd.DataFrame, bool]:
    cfg = ENV_CONFIG[environment]
    conn = get_connection(cfg["user"], cfg["password"], cfg["dsn"])
    query = VDATE_FULL_EXPORT_SQL[entity]
    cursor = conn.cursor()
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
        st.info(f"No {entity} records in RMS for this Business Date.")
        return
    cap = f"{len(df):,} row(s)"
    if truncated:
        cap += f" (export capped at {MAX_EXPORT_ROWS:,}; narrow date or use SQL for full pull)"
    st.caption(cap)
    st.dataframe(
        df,
        use_container_width=True,
        hide_index=True,
        height=min(420, max(160, 36 + len(df) * 36)),
    )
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


# ---------------------------------------------------------------
# Graphical representation — RMS vs WDW bar charts per entity
# ---------------------------------------------------------------

def build_rms_wdw_bar_chart(entity: str, rms: int, wdw: int) -> alt.Chart:
    df = pd.DataFrame({"System": ["RMS", "WDW"], "Count": [rms, wdw]})
    return (
        alt.Chart(df)
        .mark_bar(size=42)
        .encode(
            x=alt.X("System:N", title=None, axis=alt.Axis(labelAngle=0)),
            y=alt.Y("Count:Q", title="Count"),
            color=alt.Color(
                "System:N",
                scale=alt.Scale(domain=["RMS", "WDW"], range=["#0066cc", "#5ba3e8"]),
                legend=None,
            ),
            tooltip=["System", "Count"],
        )
        .properties(title=f"{entity}(RMS vs WDW)", height=175, background=MAIN_PANEL_COLOR)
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
            st.success(f"{entity}(RMS {rms:,} / WDW {wdw:,})")
        else:
            st.error(f"{entity}(RMS {rms:,} vs WDW {wdw:,})")
        st.altair_chart(
            build_rms_wdw_bar_chart(entity, rms, wdw),
            use_container_width=True,
            key=f"cmp_chart_{entity.lower()}",
        )


# ---------------------------------------------------------------
# Discrepancy email alerts (shared with alert_checker.py / cron)
# ---------------------------------------------------------------

def maybe_send_discrepancy_alert(
    environment: str,
    date_str: str,
    display_date: str,
    summary: pd.DataFrame,
) -> None:
    # Cron sends mail when the UI is closed; skip s-nail here unless explicitly enabled.
    if os.getenv("DASHBOARD_SEND_EMAIL_ON_LOAD", "false").lower() not in (
        "1",
        "true",
        "yes",
    ):
        return
    status, ok, message = lib.try_send_discrepancy_alert(
        environment, date_str, display_date, summary
    )
    if status == "aligned":
        return
    if status == "skipped_duplicate":
        st.info(message)
        return
    if ok:
        st.success(message)
    else:
        st.warning(message)


# ---------------------------------------------------------------
# Discrepancies detail — gap drilldown SQL and export
# ---------------------------------------------------------------

# TSF drilldown uses the same rules as the charts (stock_order vs tsfhead).
TSF_RMS_WDW_GAP_SQL = """
    select
        t.tsf_no,
        t.from_loc as rms_warehouse,
        'Missing in WDW ' as Reason
    from tsfhead t
    where trunc(t.create_date) = TO_DATE(:d, 'YYYY-MM-DD')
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
        and t.location = '201' and status <> 'D'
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
    "TSF":TSF_RMS_WDW_GAP_SQL,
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
    "TSF": "No TSF missing in WDW from RMS",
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
            st.dataframe(
                df_detail,
                use_container_width=True,
                hide_index=True,
                height=min(420, max(160, 36 + len(df_detail) * 36)),
            )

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


# ---------------------------------------------------------------
# Main dashboard layout
# ---------------------------------------------------------------

# --- Sidebar controls ---
inject_styles()

with st.sidebar:
    st.markdown("SIMBA 🦁")
    business_date = st.date_input(
        "Business Date",
        value=datetime.today().date(),
        key="dashboard_business_date",
        on_change=invalidate_dashboard_cache,
    )
    environment = st.selectbox(
        "Environment",
        ["PROD", "STAGE", "LATEST"],
        key="dashboard_environment",
        on_change=invalidate_dashboard_cache,
    )
    st.divider()
    if st.button("Refresh data", type="primary", use_container_width=True):
        invalidate_dashboard_cache()
        st.rerun()
    if _dash_refresh > 0:
       # st.caption(
         #   f"Cache refresh: {_dash_refresh}s — use Refresh data to reload sooner"
        #)
     st.caption(f"Last loaded: {datetime.now().strftime('%H:%M:%S')}")

# --- Header and context (shown before DB queries) ---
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

# --- Load metrics (cached; parallel WDW counts on cold load) ---
metrics_placeholder = st.empty()
with metrics_placeholder.container():
    with st.spinner("Loading dashboard metrics…"):
        try:
            (line_count, transfer_count, cancel_count), entity_summary, query_sec = (
                load_dashboard_metrics(date_str, date_str_prev, environment)
            )
        except oracledb.InterfaceError:
            clear_oracle_connection_cache()
            (line_count, transfer_count, cancel_count), entity_summary, query_sec = (
                load_dashboard_metrics(date_str, date_str_prev, environment)
            )
        except Exception as exc:
            st.error(f"Could not load metrics: {exc}")
            st.stop()
#with st.sidebar:
    #st.caption(f"DB load: {query_sec:.1f}s")

# --- BY-WMS validation KPIs ---
st.markdown(
    f"""
<div class="section-card" style="margin-bottom: 1rem;">
  <p class="section-title">BY-WMS Validation </p>
  <div class="kpi-grid">
    {kpi_tile("Line Count", line_count, "#0066cc")}
    {kpi_tile("RMS Transfers", transfer_count, "#7c3aed")}
    {kpi_tile("Order Cancellation", cancel_count, "#dc2626")}
  </div>
</div>
    """,
    unsafe_allow_html=True,
)

# --- Data reconciliation summary table ---
st.subheader(f"Data Reconciliation RMS VS WDW")
st.caption(
    ""
)

if entity_summary["Aligned"].all():
    st.markdown(
        '<span class="badge badge-ok">All entities aligned </span>',
        unsafe_allow_html=True,
    )
else:
    st.markdown(
        '<span class="badge badge-warn">One or more entities have discrepancies are found</span>',
        unsafe_allow_html=True,
    )

st.dataframe(
    entity_summary,
    use_container_width=True,
    hide_index=True,
    height=min(260, max(140, 36 + len(entity_summary) * 44)),
)

# --- Graphical representation (PO / ASN / TSF / ITEM) ---
st.subheader(f"Graphical Representation: RMS vs WDW")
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

# Email after main UI is painted (s-nail can take several seconds on PROD)
maybe_send_discrepancy_alert(
    environment,
    date_str,
    display_curr_date,
    entity_summary,
)

st.markdown("---")

# ---------------------------------------------------------------
# Download all entities (full-day RMS extract)
# ---------------------------------------------------------------

with st.container(border=True):
    st.subheader(f"Download all RMS records({display_curr_date})")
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
                date_str, export_entity, environment
            )
        render_export_downloads(
            df_export,
            f"{environment.lower()}_vdate",
            export_entity,
            export_truncated,
        )

st.markdown("---")

# ---------------------------------------------------------------
# Discrepancies detail (missing in WDW)
# ---------------------------------------------------------------

with st.container(border=True):
    st.subheader(f"Discrepancies Detail ({display_curr_date})")
    st.caption("Shows reconciliation **Discrepancies** only")
    data_type = st.selectbox(
        "Select entity",
        ["PO", "ASN", "TSF", "ITEM"],
        key="vdate_gap_detail",
    )
    if st.button("Load discrepancy detail", key="load_vdate_gap", use_container_width=True):
        st.session_state["vdate_gap_loaded"] = data_type
    if st.session_state.get("vdate_gap_loaded") == data_type:
        conn = get_connection(cfg["user"], cfg["password"], cfg["dsn"])
        run_drilldown(
            conn,
            date_str,
            data_type,
            f"✅ {DRILLDOWN_SUCCESS[data_type]}",
            "vdate",
        )

