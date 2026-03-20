CREATE OR REPLACE PROCEDURE ECOMMERCE.CONTROL.MASTER_ORCHESTRATOR()
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
    new_batch_id VARCHAR;
    step_res VARCHAR;
BEGIN
    -- 1. Inicjalizacja Batcha w Bronze
    CALL ECOMMERCE.BRONZE.LOAD_BRONZE_AND_METADATA() INTO :step_res;
    
    -- Pobieranie ID właśnie stworzonego batcha
    SELECT BATCH_ID INTO :new_batch_id 
    FROM ECOMMERCE.BRONZE.CM_BATCH_LIST 
    WHERE STATUS = 'Z' 
    ORDER BY CREATED_AT DESC LIMIT 1;

    -- Jeśli nie udało się pobrać ID, przerywanie procedury
    IF (new_batch_id IS NULL) THEN
        RETURN 'Error: Could not retrieve new BATCH_ID from CM_BATCH_LIST.';
    END IF;

    -- 2. Uruchomienie Warstwy Silver
    BEGIN
        CALL ECOMMERCE.SILVER.LOAD_SILVER_BY_BATCH(:new_batch_id) INTO :step_res;
    EXCEPTION
        WHEN OTHER THEN
            UPDATE ECOMMERCE.BRONZE.CM_BATCH_LIST 
            SET STATUS = 'F', UPDATED_AT = CURRENT_TIMESTAMP() 
            WHERE BATCH_ID = :new_batch_id;
            RETURN 'Error in Silver Layer: ' || SQLERRM;
    END;

    -- 3. Uruchomienie Warstwy Gold
    BEGIN
        CALL ECOMMERCE.GOLD.REFRESH_GOLD_INCREMENTAL_WITH_LOG(:new_batch_id) INTO :step_res;
    EXCEPTION
        WHEN OTHER THEN
            UPDATE ECOMMERCE.BRONZE.CM_BATCH_LIST 
            SET STATUS = 'F', UPDATED_AT = CURRENT_TIMESTAMP() 
            WHERE BATCH_ID = :new_batch_id;
            RETURN 'Error in Gold Layer: ' || SQLERRM;
    END;

    RETURN 'Full Pipeline Finished Successfully for Batch: ' || :new_batch_id;

EXCEPTION
    WHEN OTHER THEN
        -- Globalny fallback
        RETURN 'Critical Pipeline Failure: ' || SQLERRM;
END;
$$;