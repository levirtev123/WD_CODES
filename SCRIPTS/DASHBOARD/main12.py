from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from sqlalchemy import create_engine, text

app = FastAPI()

# MySQL connection
DB_URL = "mysql+pymysql://user:password@localhost:3306/yourdb"
engine = create_engine(DB_URL)

class QueryRequest(BaseModel):
    query: str

@app.post("/run-query")
def run_query(request: QueryRequest):
    try:
        with engine.connect() as conn:
            result = conn.execute(text(request.query))

            # Fetch column names
            columns = result.keys()

            # Convert rows to list of dict
            data = [dict(zip(columns, row)) for row in result.fetchall()]

            return {
                "columns": list(columns),
                "data": data
            }

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
