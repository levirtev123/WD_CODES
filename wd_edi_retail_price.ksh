#----------------------------------------------------------
# Name:        EDI Retail Price 
# Description: Updates wd_edi_export_price to include price changes in the EDI file
# 


#!/bin/ksh
# wd_edi_retail_price.ksh

#usage

sqlplus -s $UP << EOF

whenever sqlerror exit 1

BEGIN
MERGE INTO wd_edi_export_price s1 
USING 
    (SELECT 
 order_no, location, item, min(selling_retail) as selling_retail , min(price_change_date) as price_change_date  
FROM (                                     
SELECT oh.order_no, ol.location, ol.item, rfr.selling_retail, action_date AS price_change_date
    FROM ordhead oh
        INNER JOIN ordloc ol ON oh.order_no = ol.order_no
        INNER JOIN rpm_future_retail rfr ON ol.item = rfr.item AND ol.location = rfr.location
    WHERE oh.status = 'A'
        AND (rfr.action_date <= oh.not_before_date and oh.not_before_date > (select vdate from period)) 
        AND ol.unit_retail <> rfr.selling_retail
        AND max_hier_level = 'IL'
        AND rfr.action_date > (select vdate from period)
                                         
UNION ALL
    
SELECT oh.order_no, ol.location, ol.item, rfr.selling_retail, action_date AS price_change_date
    FROM ordhead oh
        INNER JOIN ordloc ol ON oh.order_no = ol.order_no
        INNER JOIN item_master im ON ol.item = im.item
        INNER JOIN rpm_future_retail rfr ON im.item_parent = rfr.item AND ol.location = rfr.location
    WHERE oh.status = 'A'
        AND (rfr.action_date <= oh.not_before_date and oh.not_before_date > (select vdate from period)) 
        AND ol.unit_retail <> rfr.selling_retail
        AND max_hier_level = 'PL'
        AND rfr.action_date > (select vdate from period)

UNION ALL
                                         
SELECT oh.order_no, ol.location, ol.item, rfr.selling_retail, action_date AS price_change_date
    FROM ordhead oh
        INNER JOIN ordloc ol ON oh.order_no = ol.order_no
        INNER JOIN item_master im ON ol.item = im.item
        INNER JOIN rpm_future_retail rfr ON im.item_parent = rfr.item AND ol.location = rfr.location AND im.DIFF_1 = rfr.DIFF_ID
    WHERE oh.status = 'A'
        AND (rfr.action_date <= oh.not_before_date and oh.not_before_date > (select vdate from period)) 
        AND ol.unit_retail <> rfr.selling_retail
        AND max_hier_level = 'DL'
        AND rfr.action_date > (select vdate from period))
GROUP BY  order_no, location, item) s2 ON (s1.order_no = s2.order_no AND s1.item = s2.item AND s1.location = s2.location) 
WHEN MATCHED THEN UPDATE 
    SET s1.new_retail = s2.selling_retail, 
        s1.price_change_date = s2.price_change_date   
WHEN NOT MATCHED THEN 
    INSERT (order_no, location, item, new_retail, price_change_date) 
    VALUES (s2.order_no, s2.location, s2.item, s2.selling_retail, s2.price_change_date);
COMMIT;
END;
/

EOF

exit $?
