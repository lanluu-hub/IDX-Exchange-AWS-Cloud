-- Week 12: PropertyLite data sanitization
-- Reuses the Week 4 synthetic listing ID convention.

CREATE DATABASE IF NOT EXISTS propertylite_clean;

CREATE TABLE propertylite_clean.rets_property (
    L_ListingID VARCHAR(20) PRIMARY KEY,
    L_City VARCHAR(50),
    L_Keyword2 INT,
    LM_Dec_3 DECIMAL(4,1),
    LM_Int2_3 INT,
    L_SystemPrice INT,
    L_Status VARCHAR(50)
);

INSERT INTO propertylite_clean.rets_property (
    L_ListingID,
    L_City,
    L_Keyword2,
    LM_Dec_3,
    LM_Int2_3,
    L_SystemPrice,
    L_Status
)
SELECT
    CONCAT('R', 100000 + ROW_NUMBER() OVER (ORDER BY id)),
    L_City,
    L_Keyword2,
    LM_Dec_3,
    LM_Int2_3,
    L_SystemPrice,
    L_Status
FROM propertylite_raw.rets_property;