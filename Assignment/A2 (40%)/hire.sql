 -- 数值不合法：数量<=0
SELECT COUNT(*) AS rows_qty_le_zero
FROM HIRE_STG
WHERE QUANTITY <= 0;

-- 数值不合法：单价<=0
SELECT COUNT(*) AS rows_unit_le_zero
FROM HIRE_STG
WHERE UNIT_HIRE_PRICE <= 0;

-- 数值不合法：总价<=0
SELECT COUNT(*) AS rows_unit_le_zero
FROM HIRE_STG
WHERE TOTAL_HIRE_PRICE <= 0;

SELECT HIRE_ID,
       START_DATE, END_DATE,
       UNIT_HIRE_PRICE, QUANTITY,
       TOTAL_HIRE_PRICE,
       ROUND(
         (CASE WHEN TRUNC(START_DATE) = TRUNC(END_DATE)
               THEN 0.5
               ELSE (END_DATE - START_DATE)
          END) * UNIT_HIRE_PRICE * QUANTITY
       , 2) AS expected_total,
       (TOTAL_HIRE_PRICE -
        ROUND(
          (CASE WHEN TRUNC(START_DATE) = TRUNC(END_DATE)
                THEN 0.5
                ELSE (END_DATE - START_DATE)
           END) * UNIT_HIRE_PRICE * QUANTITY
        , 2)) AS diff
FROM HIRE_STG
WHERE ABS(
        TOTAL_HIRE_PRICE -
        ROUND(
          (CASE WHEN TRUNC(START_DATE) = TRUNC(END_DATE)
                THEN 0.5
                ELSE (END_DATE - START_DATE)
           END) * UNIT_HIRE_PRICE * QUANTITY
        , 2)
      ) > 0.01
