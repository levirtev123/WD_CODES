options (errors=99999999,DIRECT=FALSE,PARALLEL=FALSE,ROWS=1000000)
LOAD DATA
wdpr.wdpr_truncate_table('WD_FORECAST_BIAS');
TRAILING NULLCOLS
(
ITEM                     CHAR               TERMINATED BY ','
,LOC                     INTEGER EXTERNAL   TERMINATED BY ','
,LOC_TYPE                CHAR               TERMINATED BY ','
,BIAS                    DECIMAL EXTERNAL   TERMINATED BY ','  ":bias * 100"
)
