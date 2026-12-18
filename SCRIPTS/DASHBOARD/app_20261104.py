import streamlit as st
import oracledb
import pandas as pd
from dotenv import load_dotenv
import os
import time
from datetime import timedelta
import base64
import streamlit as st
import matplotlib.pyplot as plt
import altair as alt



# ✅ Load env
load_dotenv()

#DB_USER = os.getenv("DB_USER")
#DB_PASSWORD = os.getenv("DB_PASSWORD")
#DB_DSN = os.getenv("DB_DSN")


# 1. Force python-oracledb into Thick mode by pointing to the Instant Client

try:
    oracledb.init_oracle_client(
        lib_dir="/opt/apps/oracle/product/19c/db_home1/lib"
    )
    print("Oracle Thick Mode Initialized Successfully")
except Exception as e:
    print(f"Oracle Client Initialization Error: {e}")

# ✅ Page config
st.set_page_config(page_title="Power BI Style Dashboard", layout="wide")

st.title("📊 RMS/WDW Reconciliation Dashboard")
col1, col2 = st.columns([3,1])

with col1:
    business_date = st.date_input("📅 Business Date")     
   # Auto-refresh dashboard when Business Date changes

# ✅ Convert date
date_str = business_date.strftime('%Y-%m-%d')

date_str_Prev = (
    business_date - timedelta(days=1)
).strftime('%Y-%m-%d')
with col2:
 
 environment = st.selectbox(
        "🌐 Environment",
        ["PROD", "STAGE", "LATEST"],
        index=0
    )
 ENV_CONFIG = {

    "LATEST": {
        "user": os.getenv("LATEST_DB_USER"),
        "password": os.getenv("LATEST_DB_PASSWORD"),
        "dsn": os.getenv("LATEST_DB_DSN")
    },

    "STAGE": {
        "user": os.getenv("STAGE_DB_USER"),
        "password": os.getenv("STAGE_DB_PASSWORD"),
        "dsn": os.getenv("STAGE_DB_DSN")
    },

    "PROD": {
        "user": os.getenv("PROD_DB_USER"),
        "password": os.getenv("PROD_DB_PASSWORD"),
        "dsn": os.getenv("PROD_DB_DSN")
    }
}

DB_USER = ENV_CONFIG[environment]["user"]
DB_PASSWORD = ENV_CONFIG[environment]["password"]
DB_DSN = ENV_CONFIG[environment]["dsn"]


# ✅ Connection reuse

@st.cache_resource
def get_connection(user, password, dsn):

    return oracledb.connect(
        user=user,
        password=password,
        dsn=dsn
    )


# ✅ TOP FILTER BAR
    
#st.info(
 #   f"Dashboard showing data for Business Date: {date_str} "
  #  f"(Previous Day: {date_str_Prev})"
#)


conn = get_connection(
    DB_USER,
    DB_PASSWORD,
    DB_DSN
)
cursor = conn.cursor()

    # ✅ KPI QUERIES
cursor.execute(f"""
    select count(*) from tsfhead t,tsfdetail s
    where t.tsf_no=s.tsf_no
    and t.tsf_type='SR' and trunc(t.create_date) = TO_DATE('{date_str_Prev}','YYYY-MM-DD')
    and t.from_loc='998'
    """)
line_count = cursor.fetchone()[0]

cursor.execute(f"""
    SELECT COUNT(DISTINCT t.tsf_no) AS BY_TSF_COUNT
    FROM tsfhead t
    JOIN tsfdetail d ON t.tsf_no = d.tsf_no
    WHERE t.tsf_type = 'SR' 
    AND t.create_date >= TO_DATE('{date_str_Prev}','YYYY-MM-DD')
    AND t.create_date < TO_DATE('{date_str}','YYYY-MM-DD')
    AND t.from_loc = '998'
    """)
transfer_count = cursor.fetchone()[0]

cursor.execute(f"""
    select count(*) from tsfdetail td,tsfhead th
    where td.tsf_no = th.tsf_no
    and from_loc_type = 'W'
    and from_loc = '998'
    and TRUNC(td.LAST_UPDATE_DATETIME) = TO_DATE('{date_str_Prev}','YYYY-MM-DD')
    and cancelled_qty <> 0
    """)
cancel_count = cursor.fetchone()[0]

    # ✅ KPI CARDS (Power BI style)
st.subheader("📊 BY-WMS VALIDATION")

k1, k2, k3 = st.columns(3)
k1.metric("Line Count", line_count)
k2.metric("RMS Transfers", transfer_count)
k3.metric("Order Cancellation", cancel_count)

    # ✅ WDW / RMS DATA
    

conn = get_connection(
    DB_USER,
    DB_PASSWORD,
    DB_DSN
)
cursor = conn.cursor()
cursor.execute(f"""
    select from_loc as TSF_LOC,count(*) from tsfhead where tsf_type='SR' 
    and trunc(create_date)= TO_DATE('{date_str_Prev}','YYYY-MM-DD') 
    and from_loc_type='W' and from_loc in ('201','301') group by from_loc
    """)

rows = cursor.fetchall()
cursor.close()


conn = get_connection(
    DB_USER,
    DB_PASSWORD,
    DB_DSN
)
cursor = conn.cursor()


df_wh = pd.DataFrame(rows, columns=["Warehouse", "Count"])

cursor.execute(f"""
    select ORDER_UDA1 as TSF_LOC,count(*) from stock_order@WD_WDPR_WMS16_WDW.WDW.DISNEY.COM where distro_nbr in

(select tsf_no from tsfhead where tsf_type='SR' and trunc(create_date)=TO_DATE('{date_str_Prev}','YYYY-MM-DD') and from_loc_type='W' and from_loc in ('201','301')) group by ORDER_UDA1""")

tsf_rows = cursor.fetchall()
cursor.close()

    #if tsf_rows:
df_tsf = pd.DataFrame(tsf_rows, columns=["Warehouse", "Count"])


c1, c2 = st.columns(2)
with c1:
    st.subheader("📊 TSFs RMS")
    st.dataframe(df_wh, use_container_width=True)
with c2:
    st.subheader("📊 TSFs WDW")
    st.dataframe(df_tsf, use_container_width=True)

         # ✅ KPI (optional but very useful)
    

# ✅ ================= TSFs WDW SECTION =================

chart_rms = alt.Chart(df_wh).mark_arc(
    innerRadius=50,
    outerRadius=80
).encode(
    theta="Count:Q",
    color="Warehouse:N",
    tooltip=["Warehouse", "Count"]
).properties(
    width=180,
    height=180
)
chart_wdw = alt.Chart(df_tsf).mark_arc(
    innerRadius=50,
    outerRadius=80
).encode(
    theta="Count:Q",
    color="Warehouse:N",
    tooltip=["Warehouse", "Count"]
).properties(
    width=180,
    height=180
)


c1, c2 = st.columns(2)

        # ✅ Table view
with c1:

#    st.markdown("### 📊 TSFs RMS")

    st.altair_chart(chart_rms)

    st.metric(
        "Total TSFs RMS",
        df_wh["Count"].sum()
    )
with c2:

 #   st.markdown("### 📊 TSFs WDW")

     st.altair_chart(chart_wdw)
    
     st.metric(
        "Total TSFs WDW",
        df_tsf["Count"].sum()
    )
    #else:
    #   st.warning("⚠ No TSFs WDW data found")

d1, d2 = st.columns(2)

with d1:
    # ✅ DRILLDOWN
 st.subheader("PO,ASN,ITEM Analysis RMS/WDW for VDATE-1")

 data_type = st.selectbox(
    "Select Dataset (VDATE-1)",
    ["PO", "ASN", "ITEM"],
    key="vdate_minus_1"
 )
 
 conn = get_connection(
    DB_USER,
    DB_PASSWORD,
    DB_DSN
)

 cursor = conn.cursor()

 if data_type == "PO":    
        query = f"""
       select order_no from ordhead t where t.written_date in (select (vdate-1) from period)
 and t.location='201'
 and status='A'
 and not exists (select 1 from po_detail@WD_WDPR_WMS16_wdw.WDW.DISNEY.COM where po_nbr = t.order_no)
        """

 elif data_type == "ASN":
        query = f"""
        select * from shipment shp where to_loc = 200 and trunc(ship_date) in (select (vdate-1) from period)
 and not exists (
 select 1 from asn@wd_rmsdas_wms16_wdw.wdw.disney.com where asn_nbr = shp.asn) and ASN is not null
 order by ship_date
        """


 else:
        query = f"""
        select * from item_master im where trunc(im.create_datetime) in (select (vdate-1) from period)
 and im.item_level=im.tran_level
 and not exists (select 1 from item_master@wd_rmsdas_wms16_wdw.wdw.disney.com where item_id=im.item )
        """

 cursor.execute(query)
 detail_rows = cursor.fetchmany(200)


    # ✅ Convert to dataframe safely
 if detail_rows:
        columns = [col[0] for col in cursor.description]
        df_detail = pd.DataFrame(detail_rows, columns=columns)

        st.dataframe(df_detail, use_container_width=True)

        # ✅ EXPORT OPTIONS
        st.subheader("⬇ Export")

        # Excel
        excel_file = "dashboard_export.xlsx"
        df_detail.to_excel(excel_file, index=False)

        with open(excel_file, "rb") as f:
            st.download_button(
                "Download Excel",
                f,
                file_name=excel_file
            )

        # CSV
        csv = df_detail.to_csv(index=False)

        st.download_button(
            "Download CSV",
            csv,
            file_name="dashboard_export.csv"
        )

 else:
        st.success(
    f"✅ No data found for PO, ASN, ITEM missing in WDW on VDATE-1"
 )
 cursor.close()
with d2:
# ✅ DRILLDOWN
  st.subheader("PO, ASN, ITEM Analysis RMS/WDW for VDATE")

  data_type1 = st.selectbox(
    "Select Dataset (VDATE)",
    ["PO", "ASN" , "ITEM"],
    key="vdate"
  )
  
  conn = get_connection(
    DB_USER,
    DB_PASSWORD,
    DB_DSN
)

  cursor = conn.cursor()

  if data_type1 == "PO":    
        query = f"""
       select order_no from ordhead t where t.written_date in (select (vdate) from period)
 and t.location='201'
 and status='A'
 and not exists (select 1 from po_detail@WD_WDPR_WMS16_wdw.WDW.DISNEY.COM where po_nbr = t.order_no)
        """

  elif data_type1 == "ASN":
        query = f"""
        select * from shipment shp where to_loc = 200 and trunc(ship_date) in (select (vdate) from period)
 and not exists (
 select 1 from asn@wd_rmsdas_wms16_wdw.wdw.disney.com where asn_nbr = shp.asn) and ASN is not null
 order by ship_date
        """


  else:
        query = f"""
        select * from item_master im where trunc(im.create_datetime) in (select (vdate) from period)
 and im.item_level=im.tran_level
 and not exists (select 1 from item_master@wd_rmsdas_wms16_wdw.wdw.disney.com where item_id=im.item )
        """

  cursor.execute(query)
  detail_rows = cursor.fetchmany(200)


    # ✅ Convert to dataframe safely
  if detail_rows:
        columns = [col[0] for col in cursor.description]
        df_detail = pd.DataFrame(detail_rows, columns=columns)

        st.dataframe(df_detail, use_container_width=True)

        # ✅ EXPORT OPTIONS
        st.subheader("⬇ Export")

        # Excel
        excel_file = "dashboard_export.xlsx"
        df_detail.to_excel(excel_file, index=False)

        with open(excel_file, "rb") as f:
            st.download_button(
                "Download Excel",
                f,
                file_name=excel_file
            )

        # CSV
        csv = df_detail.to_csv(index=False)

        st.download_button(
            "Download CSV",
            csv,
            file_name="dashboard_export.csv"
        )

  else:
        st.success(
    f"✅ No data found for PO, ASN, ITEM missing in WDW on VDATE"
  )
  cursor.close()

