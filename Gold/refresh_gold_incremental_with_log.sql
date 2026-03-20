CREATE OR REPLACE PROCEDURE ECOMMERCE.GOLD.REFRESH_GOLD_INCREMENTAL_WITH_LOG(BATCH_ID_PARAM VARCHAR)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
BEGIN
    -- ZABEZPIECZENIE: Sprawdzenie czy dany batch już był w Gold
    IF (EXISTS (SELECT 1 FROM ECOMMERCE.GOLD.GOLD_BATCH_LOG WHERE BATCH_ID = :BATCH_ID_PARAM AND STATUS = 'SUCCESS')) THEN
        RETURN 'Skip: Batch ' || :BATCH_ID_PARAM || ' already processed in Gold.';
    END IF;

    MERGE INTO ECOMMERCE.GOLD.DAILY_CATEGORY_PERFORMANCE target
    USING (
        -- Przygotowaie zagregowanych danych TYLKO dla rekordów z konkretnego batcha
        SELECT 
            CAST(f.EVENT_TIME AS DATE) AS REPORT_DATE,
            NVL(p.CATEGORY_L1, 'Unknown') AS CATEGORY_L1,
            NVL(p.CATEGORY_L2, 'Unknown') AS CATEGORY_L2,
            NVL(p.BRAND, 'Generic') AS BRAND,
            COUNT(CASE WHEN f.EVENT_TYPE = 'view' THEN 1 END) AS BATCH_VIEWS,
            COUNT(CASE WHEN f.EVENT_TYPE = 'cart' THEN 1 END) AS BATCH_CARTS,
            COUNT(CASE WHEN f.EVENT_TYPE = 'purchase' THEN 1 END) AS BATCH_PURCHASES,
            SUM(CASE WHEN f.EVENT_TYPE = 'purchase' THEN f.PRICE ELSE 0 END) AS BATCH_REVENUE
        FROM ECOMMERCE.SILVER.FACT_EVENTS f
        LEFT JOIN ECOMMERCE.SILVER.DIM_PRODUCTS p ON f.PRODUCT_ID = p.PRODUCT_ID
        WHERE f._SOURCE_BATCH_ID = :BATCH_ID_PARAM -- FILTR: Przetwarzanie tylko nowy batch
        GROUP BY 1, 2, 3, 4
    ) source
    ON  target.REPORT_DATE = source.REPORT_DATE 
    AND target.CATEGORY_L1 = source.CATEGORY_L1
    AND target.CATEGORY_L2 = source.CATEGORY_L2
    AND target.BRAND       = source.BRAND

    -- JEŚLI ISTNIEJE: Dodanie liczby z nowego batcha do starych (Akumulacja)
    WHEN MATCHED THEN
        UPDATE SET 
            target.TOTAL_VIEWS     = target.TOTAL_VIEWS + source.BATCH_VIEWS,
            target.TOTAL_CARTS     = target.TOTAL_CARTS + source.BATCH_CARTS,
            target.TOTAL_PURCHASES = target.TOTAL_PURCHASES + source.BATCH_PURCHASES,
            target.REVENUE         = target.REVENUE + source.BATCH_REVENUE,
            target.CONVERSION_RATE = ROUND(
                ((target.TOTAL_PURCHASES + source.BATCH_PURCHASES) / 
                NULLIF(target.TOTAL_VIEWS + source.BATCH_VIEWS, 0)) * 100, 2),
            target._LAST_UPDATE    = CURRENT_TIMESTAMP()

    -- JEŚLI NIE ISTNIEJE: Wstawienie nowego wiersza
    WHEN NOT MATCHED THEN
        INSERT (REPORT_DATE, CATEGORY_L1, CATEGORY_L2, BRAND, TOTAL_VIEWS, TOTAL_CARTS, TOTAL_PURCHASES, REVENUE, CONVERSION_RATE)
        VALUES (
            source.REPORT_DATE, source.CATEGORY_L1, source.CATEGORY_L2, source.BRAND,
            source.BATCH_VIEWS, source.BATCH_CARTS, source.BATCH_PURCHASES, source.BATCH_REVENUE,
            ROUND((source.BATCH_PURCHASES / NULLIF(source.BATCH_VIEWS, 0)) * 100, 2)
        );
    
    INSERT INTO ECOMMERCE.GOLD.GOLD_BATCH_LOG (BATCH_ID, STATUS)
    VALUES (:BATCH_ID_PARAM, 'SUCCESS');

    RETURN 'Success: Gold updated with batch ' || :BATCH_ID_PARAM;
END;
$$;