--DROP TABLE SalesFACT CASCADE CONSTRAINTS;
--DROP TABLE HireFACT CASCADE CONSTRAINTS;
--DROP TABLE TimeDIM CASCADE CONSTRAINTS;
--DROP TABLE CategoryDIM CASCADE CONSTRAINTS;
--DROP TABLE CustomerTypeDIM CASCADE CONSTRAINTS;
--DROP TABLE BranchDIM CASCADE CONSTRAINTS;
--DROP TABLE PriceScaleDIM CASCADE CONSTRAINTS;

-- TimeDIM：YYYYMM
CREATE TABLE TimeDIM AS
SELECT DISTINCT
       TO_CHAR(dt, 'YYYYMM')       AS TimeID,
       TO_NUMBER(TO_CHAR(dt,'YYYY')) AS Year,
       CASE TO_NUMBER(TO_CHAR(dt,'MM'))
            WHEN 12 THEN 'Summer'
            WHEN 1  THEN 'Summer'
            WHEN 2  THEN 'Summer'
            WHEN 3  THEN 'Autumn'
            WHEN 4  THEN 'Autumn'
            WHEN 5  THEN 'Autumn'
            WHEN 6  THEN 'Winter'
            WHEN 7  THEN 'Winter'
            WHEN 8  THEN 'Winter'
            WHEN 9  THEN 'Spring'
            WHEN 10 THEN 'Spring'
            WHEN 11 THEN 'Spring'
       END                          AS Season,
       TO_NUMBER(TO_CHAR(dt,'MM'))  AS MonthNum,
       TO_CHAR(dt,'MON')            AS MonthName
FROM (
    SELECT S.SALES_DATE AS dt FROM SALES_STG S
    UNION
    SELECT H.START_DATE  AS dt FROM HIRE_STG  H
);

ALTER TABLE TimeDIM ADD CONSTRAINT PK_TimeDIM PRIMARY KEY (TimeID);

-- CategoryDIM
CREATE TABLE CategoryDIM AS
SELECT DISTINCT
       C.CATEGORY_ID,
       C.CATEGORY_DESCRIPTION
FROM CATEGORY_STG C;

ALTER TABLE CategoryDIM ADD CONSTRAINT PK_CategoryDIM PRIMARY KEY (CATEGORY_ID);

-- CustomerTypeDIM
CREATE TABLE CustomerTypeDIM AS
SELECT DISTINCT
       C.CUSTOMER_TYPE_ID,
       C.DESCRIPTION
FROM CUSTOMERTYPE_STG C;

ALTER TABLE CustomerTypeDIM ADD CONSTRAINT PK_CustTypeDIM PRIMARY KEY (CUSTOMER_TYPE_ID);

-- BranchDIM
CREATE TABLE BranchDIM AS
SELECT
  ROW_NUMBER() OVER (ORDER BY COMPANY_BRANCH) AS BranchID,
  COMPANY_BRANCH                               AS BranchName
FROM (SELECT DISTINCT COMPANY_BRANCH FROM STAFF_STG WHERE COMPANY_BRANCH IS NOT NULL);

ALTER TABLE BranchDIM ADD CONSTRAINT PK_BranchDIM PRIMARY KEY (BranchID);

-- PriceScaleDIM
CREATE TABLE PriceScaleDIM (
  PriceScaleCode         VARCHAR2(1)   PRIMARY KEY,  
  PriceScaleDescription  VARCHAR2(30),
  LowerBound             NUMBER,                       
  UpperBound             NUMBER                        
);

INSERT INTO PriceScaleDIM VALUES ('L', 'Low (<$5,000)'     , 0   , 5000 );
INSERT INTO PriceScaleDIM VALUES ('M', 'Medium ($5,000–$10,000)', 5000 , 10000);
INSERT INTO PriceScaleDIM VALUES ('H', 'High (>$10,000)' , 10000, NULL);
COMMIT;

-- SalesFACT
CREATE TABLE SalesFACT AS
WITH BASE AS (
  SELECT
    TO_CHAR(S.SALES_DATE,'YYYYMM')   AS TimeID,
    E.CATEGORY_ID                    AS CategoryID,
    C.CUSTOMER_TYPE_ID               AS CustomerTypeID,
    B.BranchID                       AS BranchID,
    CAST(
      CASE
        WHEN S.TOTAL_SALES_PRICE <  5000 THEN 'L'
        WHEN S.TOTAL_SALES_PRICE <= 10000 THEN 'M'
        ELSE 'H'
      END AS VARCHAR2(1)
    )                                AS PriceScaleCode,
    S.SALES_ID                       AS SalesID,
    S.TOTAL_SALES_PRICE              AS SalesAmt,
    S.QUANTITY                       AS Qty
  FROM SALES_STG S
  JOIN EQUIPMENT_STG  E ON E.EQUIPMENT_ID = S.EQUIPMENT_ID
  JOIN CUSTOMER_STG   C ON C.CUSTOMER_ID  = S.CUSTOMER_ID
  JOIN STAFF_STG      ST ON ST.STAFF_ID   = S.STAFF_ID
  JOIN BranchDIM      B ON B.BranchName   = ST.COMPANY_BRANCH
)
SELECT
  TimeID, CategoryID, CustomerTypeID, BranchID, PriceScaleCode,
  SUM(SalesAmt) AS TotalSalesRevenue,
  COUNT(DISTINCT SalesID) AS NumSalesTransactions,
  SUM(Qty) AS NumEquipmentSold
FROM BASE
GROUP BY TimeID, CategoryID, CustomerTypeID, BranchID, PriceScaleCode;




ALTER TABLE SalesFACT ADD CONSTRAINT FK_Sales_Time
  FOREIGN KEY (TimeID) REFERENCES TimeDIM(TimeID);
ALTER TABLE SalesFACT ADD CONSTRAINT FK_Sales_Cat
  FOREIGN KEY (CategoryID) REFERENCES CategoryDIM(Category_ID);
ALTER TABLE SalesFACT ADD CONSTRAINT FK_Sales_CustType
  FOREIGN KEY (CustomerTypeID) REFERENCES CustomerTypeDIM(Customer_Type_ID);
ALTER TABLE SalesFACT ADD CONSTRAINT FK_Sales_Branch
  FOREIGN KEY (BranchID) REFERENCES BranchDIM(BranchID);
ALTER TABLE SalesFACT ADD CONSTRAINT FK_Sales_PriceScale
  FOREIGN KEY (PriceScaleCode) REFERENCES PriceScaleDIM(PriceScaleCode);


-- HireFACT
CREATE TABLE HireFACT AS
SELECT
  TO_CHAR(H.START_DATE,'YYYYMM')                 AS TimeID,
  E.CATEGORY_ID                                  AS CategoryID,
  C.CUSTOMER_TYPE_ID                             AS CustomerTypeID,
  B.BranchID                                     AS BranchID,
  SUM(H.TOTAL_HIRE_PRICE)                        AS TotalHireRevenue,
  COUNT(DISTINCT H.HIRE_ID)                      AS NumHireTransactions,
  SUM(H.QUANTITY)                                AS NumEquipmentHired
FROM HIRE_STG H
JOIN EQUIPMENT_STG  E   ON E.EQUIPMENT_ID  = H.EQUIPMENT_ID
JOIN CUSTOMER_STG   C   ON C.CUSTOMER_ID   = H.CUSTOMER_ID
JOIN STAFF_STG      ST  ON ST.STAFF_ID     = H.STAFF_ID
JOIN BranchDIM  B   ON B.BranchName    = ST.COMPANY_BRANCH
GROUP BY
  TO_CHAR(H.START_DATE,'YYYYMM'),
  E.CATEGORY_ID,
  C.CUSTOMER_TYPE_ID,
  B.BranchID;

ALTER TABLE HireFACT ADD CONSTRAINT FK_Hire_Time
  FOREIGN KEY (TimeID) REFERENCES TimeDIM(TimeID);
ALTER TABLE HireFACT ADD CONSTRAINT FK_Hire_Cat
  FOREIGN KEY (CategoryID) REFERENCES CategoryDIM(Category_ID);
ALTER TABLE HireFACT ADD CONSTRAINT FK_Hire_CustType
  FOREIGN KEY (CustomerTypeID) REFERENCES CustomerTypeDIM(Customer_Type_ID);
ALTER TABLE HireFACT ADD CONSTRAINT FK_Hire_Branch
  FOREIGN KEY (BranchID) REFERENCES BranchDIM(BranchID);


ALTER TABLE SalesFACT
  ADD CONSTRAINT PK_SalesFACT
  PRIMARY KEY (TimeID, CategoryID, CustomerTypeID, BranchID, PriceScaleCode);

ALTER TABLE HireFACT
  ADD CONSTRAINT PK_HireFACT
  PRIMARY KEY (TimeID, CategoryID, CustomerTypeID, BranchID);

ALTER TABLE TimeDIM        MODIFY (Year NOT NULL, Season NOT NULL, MonthNum NOT NULL, MonthName NOT NULL);
ALTER TABLE CategoryDIM    MODIFY (Category_Description NOT NULL);
ALTER TABLE CustomerTypeDIM MODIFY (Description NOT NULL);
ALTER TABLE BranchDIM      MODIFY (BranchName NOT NULL);

ALTER TABLE SalesFACT MODIFY (TotalSalesRevenue     DEFAULT 0 NOT NULL,
                              NumSalesTransactions  DEFAULT 0 NOT NULL,
                              NumEquipmentSold      DEFAULT 0 NOT NULL);
ALTER TABLE HireFACT  MODIFY (TotalHireRevenue      DEFAULT 0 NOT NULL,
                              NumHireTransactions   DEFAULT 0 NOT NULL,
                              NumEquipmentHired     DEFAULT 0 NOT NULL);

ALTER TABLE TimeDIM ADD CONSTRAINT CK_TimeDIM_Season
  CHECK (Season IN ('Summer','Autumn','Winter','Spring'));

CREATE INDEX IX_Sales_Time       ON SalesFACT(TimeID);
CREATE INDEX IX_Sales_Cat        ON SalesFACT(CategoryID);
CREATE INDEX IX_Sales_Cust       ON SalesFACT(CustomerTypeID);
CREATE INDEX IX_Sales_Branch     ON SalesFACT(BranchID);
CREATE INDEX IX_Sales_PriceScale ON SalesFACT(PriceScaleCode);

CREATE INDEX IX_Hire_Time        ON HireFACT(TimeID);
CREATE INDEX IX_Hire_Cat         ON HireFACT(CategoryID);
CREATE INDEX IX_Hire_Cust        ON HireFACT(CustomerTypeID);
CREATE INDEX IX_Hire_Branch      ON HireFACT(BranchID);