CREATE OR REPLACE PROCEDURE ECOMMERCE.BRONZE.LOAD_BRONZE_AND_METADATA()
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
    today_str VARCHAR;
    next_batch_no INT;
    new_batch_id VARCHAR;
BEGIN
    -- 1. Generowanie BATCH_ID (np. 20260314@001)
    today_str := TO_VARCHAR(CURRENT_DATE(), 'YYYYMMDD');
    
    -- Sprawdzenie jaki jest ostatni numer batcha na dziś
    SELECT NVL(MAX(TO_NUMBER(SUBSTR(BATCH_ID, 10, 3))), 0) + 1 
    INTO :next_batch_no
    FROM ECOMMERCE.BRONZE.CM_BATCH_LIST 
    WHERE LOAD_DATE = CURRENT_DATE();

    new_batch_id := :today_str || '@' || LPAD(:next_batch_no, 3, '0');

    -- 2. Wpis do tabeli kontrolnej - Start (Status 'A')
    INSERT INTO ECOMMERCE.BRONZE.CM_BATCH_LIST (BATCH_ID, LOAD_DATE, STATUS, IS_LAST_BATCH)
    VALUES (:new_batch_id, CURRENT_DATE(), 'A', FALSE);

    BEGIN
        -- 3. Właściwe ładowanie danych
        INSERT INTO ECOMMERCE.BRONZE.RAW_EVENTS (
            EVENT_TIME_STR, EVENT_TYPE, PRODUCT_ID, CATEGORY_ID, 
            CATEGORY_CODE, BRAND, PRICE, USER_ID, USER_NAME, USER_SURNAME, USER_SESSION, _BATCH_ID
        )
        SELECT 
            EVENT_TIME, EVENT_TYPE, PRODUCT_ID, CATEGORY_ID, 
            CATEGORY_CODE, BRAND, PRICE, USER_ID, USER_NAME, USER_SURNAME, USER_SESSION, :new_batch_id
        FROM STAGE_TABLE;

        -- 4. Sukces - Aktualizacja tabeli kontrolnej
        -- Ustawienie starych batchy z dzisiaj na IS_LAST_BATCH = FALSE
        UPDATE ECOMMERCE.BRONZE.CM_BATCH_LIST 
        SET IS_LAST_BATCH = FALSE 
        WHERE LOAD_DATE = CURRENT_DATE();

        -- Zamykanie obecnego batch jako 'Z' i ostatni aktywny
        UPDATE ECOMMERCE.BRONZE.CM_BATCH_LIST 
        SET STATUS = 'Z', 
            IS_LAST_BATCH = TRUE,
            UPDATED_AT = CURRENT_TIMESTAMP()
        WHERE BATCH_ID = :new_batch_id;

        RETURN 'Success: Loaded batch ' || :new_batch_id;

    EXCEPTION
        WHEN OTHER THEN
            -- 5. Błąd - Status 'F'
            UPDATE ECOMMERCE.BRONZE.CM_BATCH_LIST 
            SET STATUS = 'F', 
                UPDATED_AT = CURRENT_TIMESTAMP()
            WHERE BATCH_ID = :new_batch_id;
            
            RETURN 'Error: Loading failed for batch ' || :new_batch_id || '. Details: ' || SQLERRM;
    END;
END;
$$;