CREATE OR REPLACE ECOMMERCE.BRONZE.STAGE ECOMMERCE_STAGE
URL='azure://storagesnowflake.blob.core.windows.net/kontener/'
CREDENTIALS=(AZURE_SAS_TOKEN=''); 