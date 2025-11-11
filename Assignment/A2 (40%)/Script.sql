-- Sales
-- 1) Total row
SELECT COUNT(*) AS total_rows FROM SALES_STG;

-- 2) Inconsistent counts (> 1 point deviation), screenshot before cleaning
SELECT COUNT(*)
FROM SALES_STG
WHERE ABS(TOTAL_SALES_PRICE - ROUND(UNIT_SALES_PRICE * QUANTITY, 2)) > 0.01;

-- 3) Show inconsistent line
SELECT SALES_ID,
       UNIT_SALES_PRICE, QUANTITY,
       TOTAL_SALES_PRICE,
       UNIT_SALES_PRICE * QUANTITY AS expected_total,
       (TOTAL_SALES_PRICE - ROUND(UNIT_SALES_PRICE * QUANTITY, 2)) AS diff
FROM SALES_STG
WHERE ABS(TOTAL_SALES_PRICE - ROUND(UNIT_SALES_PRICE * QUANTITY, 2)) > 0.01;

UPDATE SALES_STG
SET QUANTITY = TOTAL_SALES_PRICE / UNIT_SALES_PRICE
WHERE QUANTITY < 0
  AND UNIT_SALES_PRICE > 0
  AND TOTAL_SALES_PRICE >= 0
  AND ABS(
        TOTAL_SALES_PRICE
        - ROUND(UNIT_SALES_PRICE * ROUND(TOTAL_SALES_PRICE / UNIT_SALES_PRICE), 2)
      ) <= 0.01;

COMMIT;


-- 1) Hire total row
SELECT COUNT(*) AS total_rows FROM HIRE_STG;

-- 1) 发现日期非法（END<START）的行数（清洗前截图）
SELECT COUNT(*) AS invalid_date_rows
FROM HIRE_STG
WHERE END_DATE < START_DATE;

-- 2) 标准期望总价：同日=0.5，否则按天数
--    不一致计数（仅统计 END>=START 的合法日期行），清洗前截图
SELECT COUNT(*) AS mismatched_rows
FROM HIRE_STG
WHERE END_DATE >= START_DATE
  AND ABS(
        TOTAL_HIRE_PRICE -
        ROUND(
          (CASE WHEN TRUNC(START_DATE) = TRUNC(END_DATE)
                THEN 0.5
                ELSE (END_DATE - START_DATE)
           END) * UNIT_HIRE_PRICE * QUANTITY
        , 2)
      ) > 0.01;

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
WHERE END_DATE >= START_DATE
  AND ABS(
        TOTAL_HIRE_PRICE -
        ROUND(
          (CASE WHEN TRUNC(START_DATE) = TRUNC(END_DATE)
                THEN 0.5
                ELSE (END_DATE - START_DATE)
           END) * UNIT_HIRE_PRICE * QUANTITY
        , 2)
      ) > 0.01
FETCH FIRST 20 ROWS ONLY;








-- 5) 复核不一致（清洗后截图）
SELECT COUNT(*) AS mismatched_rows_after
FROM HIRE_STG
WHERE END_DATE >= START_DATE
  AND ABS(
        TOTAL_HIRE_PRICE -
        ROUND(
          (CASE WHEN TRUNC(START_DATE) = TRUNC(END_DATE)
                THEN 0.5
                ELSE (END_DATE - START_DATE)
           END) * UNIT_HIRE_PRICE * QUANTITY
        , 2)
      ) > 0.01;

-- 6) 抽样确认（应无返回或很少）
SELECT HIRE_ID,
       START_DATE, END_DATE,
       UNIT_HIRE_PRICE, QUANTITY,
       TOTAL_HIRE_PRICE
FROM HIRE_STG
WHERE END_DATE >= START_DATE
  AND ABS(
        TOTAL_HIRE_PRICE -
        ROUND(
          (CASE WHEN TRUNC(START_DATE) = TRUNC(END_DATE)
                THEN 0.5
                ELSE (END_DATE - START_DATE)
           END) * UNIT_HIRE_PRICE * QUANTITY
        , 2)
      ) > 0.01
FETCH FIRST 20 ROWS ONLY;
