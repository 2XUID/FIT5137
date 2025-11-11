WITH hire_days AS (
  SELECT HIRE_ID,
         CASE
           WHEN TRUNC(END_DATE) = TRUNC(START_DATE) THEN 0.5
           ELSE (END_DATE - START_DATE)
         END AS days
  FROM HIRE_STG
  WHERE START_DATE IS NOT NULL AND END_DATE IS NOT NULL
),
thr AS (
  SELECT
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY days) AS q1,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY days) AS q3
  FROM hire_days
  WHERE days >= 0
)
SELECT h.HIRE_ID, h.days
FROM hire_days h CROSS JOIN thr
WHERE h.days >= 0
  AND ( h.days < (thr.q1 - 1.5*(thr.q3 - thr.q1))
     OR h.days > (thr.q3 + 1.5*(thr.q3 - thr.q1)) )