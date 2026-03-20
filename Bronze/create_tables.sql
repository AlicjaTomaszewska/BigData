-- Tworzenie tabeli Bronze
CREATE OR REPLACE TABLE ECOMMERCE.BRONZE.RAW_EVENTS (
    EVENT_TIME_STR   VARCHAR,   
    EVENT_TYPE       VARCHAR,
    PRODUCT_ID       VARCHAR,   
    CATEGORY_ID      VARCHAR,
    CATEGORY_CODE    VARCHAR,
    BRAND            VARCHAR,
    PRICE            VARCHAR,
    USER_ID          VARCHAR,
    USER_NAME        VARCHAR,
    USER_SURNAME     VARCHAR,
    USER_SESSION     VARCHAR,
    
    -- Metadane
    _LOAD_TIMESTAMP  TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP(), -- Kiedy załadowano
    _SOURCE_TABLE    VARCHAR DEFAULT 'STAGE_TABLE',             -- Skąd pochodzą
    _BATCH_ID        VARCHAR DEFAULT UUID_STRING()              -- Unikalny ID paczki danych
);

-- Tabela do zarządzania batchami
CREATE OR REPLACE TABLE ECOMMERCE.BRONZE.CM_BATCH_LIST (
    BATCH_ID        VARCHAR,       -- Format: YYYYMMDD@NNN
    LOAD_DATE       DATE,          -- Data ładowania
    STATUS          CHAR(1),       -- A (Active), Z (Finished), F (Failed)
    IS_LAST_BATCH   BOOLEAN,       -- Czy to ostatni sukces na dany dzień
    CREATED_AT      TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP(),
    UPDATED_AT      TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);