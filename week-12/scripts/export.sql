-- Export sanitized PropertyLite records as JSON Lines.

SELECT JSON_OBJECT(
    'L_ListingID', L_ListingID,
    'L_City', L_City,
    'L_Keyword2', L_Keyword2,
    'LM_Dec_3', LM_Dec_3,
    'LM_Int2_3', LM_Int2_3,
    'L_SystemPrice', L_SystemPrice,
    'L_Status', L_Status
)
FROM propertylite_clean.rets_property
ORDER BY L_ListingID;