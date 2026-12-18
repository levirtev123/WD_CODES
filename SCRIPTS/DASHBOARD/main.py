from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import oracledb
import pandas as pd
from dotenv import load_dotenv
import os

load_dotenv()


app = FastAPI()

# ✅ Enable CORS (needed for React)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ✅ Your TNS connection string (cleaned and formatted)
dsn = """
(DESCRIPTION_LIST=
    (DESCRIPTION=
        (CONNECT_TIMEOUT=5)
        (TRANSPORT_CONNECT_TIMEOUT=3)
        (ADDRESS_LIST=
            (LOAD_BALANCE=on)
            (ADDRESS=(PROTOCOL=TCP)(HOST=latest.simba-db-a.wdprapps.disney.com)(PORT=1541))
        )
        (CONNECT_DATA=(SERVICE_NAME=sbarmsdsvc.wdw.disney.com))
    )
    (DESCRIPTION=
        (CONNECT_TIMEOUT=5)
        (TRANSPORT_CONNECT_TIMEOUT=3)
        (ADDRESS_LIST=
            (LOAD_BALANCE=on)
            (ADDRESS=(PROTOCOL=TCP)(HOST=latest.simba-db-b.wdprapps.disney.com)(PORT=1541))
        )
        (CONNECT_DATA=(SERVICE_NAME=sbarmsdsvc.wdw.disney.com))
    )
)
"""

# ✅ Get credentials securely
DB_USER = os.getenv("DB_USER")
DB_PASSWORD = os.getenv("DB_PASSWORD")


class QueryRequest(BaseModel):
    query: str


@app.post("/run-query")
def run_query(request: QueryRequest):
    try:
        # ✅ Allow only SELECT queries (security)
        if not request.query.lower().strip().startswith("select"):
            raise HTTPException(status_code=400, detail="Only SELECT queries are allowed")

        # ✅ Connect to Oracle
        connection = oracledb.connect(user=DB_USER, password=DB_PASSWORD, dsn=dsn)
        cursor = connection.cursor()

        cursor.execute(request.query)

        columns = [col[0] for col in cursor.description]
        rows = cursor.fetchall()

        # Convert to JSON
        data = []
        for row in rows:
            data.append(dict(zip(columns, row)))

        cursor.close()
        connection.close()

        return {"columns": columns, "data": data}

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


# ✅ Test endpoint
@app.get("/test-db")
def test_db():
    try:
        connection = oracledb.connect(user=DB_USER, password=DB_PASSWORD, dsn=dsn)
        cursor = connection.cursor()

        cursor.execute("SELECT 1 FROM dual")
        result = cursor.fetchone()

        cursor.close()
        connection.close()

        return {"status": "Connected", "result": result}

    except Exception as e:
        return {"error": str(e)}