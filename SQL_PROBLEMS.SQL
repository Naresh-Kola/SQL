CREATE OR REPLACE TABLE orders (
    order_id    INT          NOT NULL,
    customer_id INT          NOT NULL,
    status      VARCHAR(20)  CHECK (status IN ('active', 'pending', 'shipped', 'delivered', 'returned')),
    amount      NUMBER(10,2) CHECK (amount > 0),
    order_date  DATE,
    ship_date   DATE,
    event_data  VARIANT,

    -- Cross-column logic
    CONSTRAINT chk_ship_after_order CHECK (ship_date >= order_date),

    -- Required JSON fields
    CONSTRAINT chk_evt_type    CHECK (event_data:type::STRING IS NOT NULL),
    CONSTRAINT chk_evt_source  CHECK (event_data:source::STRING IS NOT NULL),

    -- VARIANT type enforcement
    CONSTRAINT chk_evt_meta_obj CHECK (event_data:metadata IS NULL OR IS_OBJECT(event_data:metadata)),
    CONSTRAINT chk_evt_tags_arr CHECK (event_data:tags IS NULL OR IS_ARRAY(event_data:tags)),

    -- Malformed value rejection
    CONSTRAINT chk_evt_amount  CHECK (event_data:amount IS NULL
                                    OR TRY_CAST(event_data:amount::STRING AS NUMBER) IS NOT NULL)
);

ALTER TABLE orders SET ERROR_LOGGING = TRUE;
-- 5 rows: 3 valid, 2 with constraint violations
INSERT INTO orders SELECT
10, 200, 'shipped', 99.99, '2026-02-01', '2026-02-03',
       PARSE_JSON('{"type":"api","source":"mobile","amount":99.99}')
UNION ALL SELECT
11, 201, 'INVALID', 50.00, '2026-02-01', NULL,
       PARSE_JSON('{"type":"web","source":"checkout"}')
UNION ALL SELECT
12, 202, 'pending', -5.00, '2026-02-02', NULL,
       PARSE_JSON('{"type":"api","source":"pos"}')
UNION ALL SELECT
13, 203, 'delivered', 149.99, '2026-02-03', '2026-02-05',
    PARSE_JSON('{"type":"web","source":"checkout","metadata":{"device":"iphone"}}')
UNION ALL SELECT
14, 204, 'returned', 25.00, '2026-02-04', '2026-02-06',
       PARSE_JSON('{"type":"api","source":"returns"}');

-- Result: 3 rows inserted (ids 10, 13, 14)
-- 2 rows captured in error table (ids 11, 12)


select * from error_table(orders);

-- Order 11: Fixed STATUS from INVALID to pending
INSERT INTO SQL.PROBLEMS.ORDERS SELECT 11, 201, 'pending', 50.00, '2026-02-01'::DATE, NULL, PARSE_JSON('{"source":"checkout","type":"web"}');

-- Order 12: Fixed AMOUNT from -5.00 to 5.00
INSERT INTO SQL.PROBLEMS.ORDERS SELECT 12, 202, 'pending', 5.00, '2026-02-02'::DATE, NULL, PARSE_JSON('{"source":"pos","type":"api"}');

SELECT * FROM SQL.PROBLEMS.ORDERS;


CREATE NOTIFICATION INTEGRATION IF NOT EXISTS orders_error_email_int
  TYPE = EMAIL
  ENABLED = TRUE
  ALLOWED_RECIPIENTS = ('190040236ece@gmail.com');


  CALL SYSTEM$START_USER_EMAIL_VERIFICATION('190040236ece@gmail.com');




-- Create Employee Table
CREATE or replace TABLE maintable_JPZ8X (
    ID INT PRIMARY KEY,
    Name VARCHAR(100),
    DivisionID INT,
    ManagerID INT NULL,
    Salary INT
);

-- Insert Employee Data
INSERT INTO maintable_JPZ8X (ID, Name, DivisionID, ManagerID, Salary) VALUES
(356, 'Daniel Smith', 100, 133, 40000),
(122, 'Arnold Sully', 101, NULL, 60000),
(467, 'Lisa Roberts', 100, NULL, 80000),
(112, 'Mary Dial', 105, 467, 65000),
(775, 'Dennis Front', 103, NULL, 90000),
(111, 'Larry Weis', 104, 35534, 75000),
(222, 'Mark Red', 102, 133, 86000),
(577, 'Robert Night', 105, 12353, 76000),
(133, 'Susan Wall', 105, 577, 110000);



-- Create Division Table
CREATE or replace TABLE cb_companydivisions (
    ID INT PRIMARY KEY,
    DivisionName VARCHAR(100)
);

-- Insert Division Data
INSERT INTO cb_companydivisions (ID, DivisionName) VALUES
(100, 'Accounting'),
(101, 'IT'),
(102, 'Sales'),
(103, 'Marketing'),
(104, 'Engineering'),
(105, 'Customer Support');



SELECT --T3.ID,T3.NAME AS EMPLOYEE, T2.DIVISIONNAME,T1.NAME AS MANAGERNAME, T3.SALARY
T1.*,T2.*,T3.*
FROM maintable_JPZ8X T1
INNER JOIN cb_companydivisions T2
ON T1.DIVISIONID = T2.ID
RIGHT JOIN maintable_JPZ8X T3
ON T3.MANAGERID = T1.ID ;
QUALIFY row_number() over(order by t3.salary desc) = 2

-- Create Table
CREATE OR REPLACE TABLE sample_table (
    Col1   VARCHAR(10),
    Col2   VARCHAR(10),
    Amount NUMBER(10, 2)
);

-- Insert Data
INSERT INTO sample_table (Col1, Col2, Amount) VALUES
    ('A',  'B',   100),
    ('B',  'A',   40),
    ('A',  'C',   30),
    (NULL, 'A',   25),
    ('A',  NULL,  30),
    ('C',  'A',   15);


SELECT * FROM sample_table;
SELECT A.COL1, A.COL2, SUM(B.AMOUNT) AS AMOUNT
FROM SAMPLE_TABLE A
JOIN SAMPLE_TABLE B
  ON EQUAL_NULL(A.COL1, B.COL1) AND EQUAL_NULL(A.COL2, B.COL2)
  OR (A.COL1 IS NOT NULL AND A.COL2 IS NOT NULL AND B.COL1 IS NOT NULL AND B.COL2 IS NOT NULL
      AND A.COL1 = B.COL2 AND A.COL2 = B.COL1)
WHERE A.COL1 IS NULL OR A.COL2 IS NULL OR A.COL1 <= A.COL2
GROUP BY A.COL1, A.COL2;

/*
EXPLANATION:
-----------
Goal: Sum amounts for mirrored pairs (e.g., ('A','B') and ('B','A') = 140),
      but keep rows with NULLs separate (don't treat (NULL,'A') and ('A',NULL) as a pair).

How it works:

1. SELF-JOIN (SAMPLE_TABLE A JOIN SAMPLE_TABLE B):
   - Joins the table to itself to find matching/mirrored rows.

2. JOIN CONDITION (two parts connected by OR):
   a) EQUAL_NULL(A.COL1, B.COL1) AND EQUAL_NULL(A.COL2, B.COL2)
      - Matches exact same rows (NULL-safe equality using EQUAL_NULL).
      - EQUAL_NULL treats NULL = NULL as TRUE, unlike regular '=' which returns NULL.
   
   b) A.COL1 IS NOT NULL AND A.COL2 IS NOT NULL AND B.COL1 IS NOT NULL AND B.COL2 IS NOT NULL
      AND A.COL1 = B.COL2 AND A.COL2 = B.COL1
      - Matches mirrored pairs ONLY when both columns are non-NULL.
      - This ensures (NULL,'A') is NOT paired with ('A',NULL).

3. WHERE CLAUSE:
   - A.COL1 IS NULL OR A.COL2 IS NULL --> Keeps all rows containing NULLs as-is.
   - A.COL1 <= A.COL2 --> For non-NULL pairs, keeps only the alphabetically ordered version
     (e.g., keeps ('A','B') but filters out ('B','A') to avoid duplicates).

4. GROUP BY A.COL1, A.COL2:
   - Aggregates the matched amounts per unique pair.

Result:
  ('A','B') + ('B','A') = 100 + 40 = 140
  ('A','C') + ('C','A') = 30 + 15 = 45
  (NULL,'A') stays alone = 25
  ('A',NULL) stays alone = 30
*/



Write a SQL query using LEFT JOIN on all three tables and return the total count of rows in the result set. What is the count?

Hint: Think carefully about how NULLs behave in join conditions — NULL = NULL is never true in SQL.

CREATE or replace TABLE customers (
  customer_id INT PRIMARY KEY,
  name        VARCHAR(50)
);

CREATE or replace TABLE orders (
  order_id    INT PRIMARY KEY,
  customer_id INT
);

CREATE or replace TABLE order_items (
  item_id  INT PRIMARY KEY,
  order_id INT,
  product  VARCHAR(50)
);

INSERT INTO customers VALUES (1,'Alice'),(2,'Bob'),(3,'Carol'),(4,'Dave');

INSERT INTO orders VALUES (101,1),(102,2),(103,NULL),(104,3),(105,NULL);

INSERT INTO order_items VALUES
  (1001,101,'Pen'),(1002,101,'Notebook'),
  (1003,102,'Stapler'),(1004,NULL,'Eraser'),
  (1005,104,'Ruler'),(1006,NULL,'Marker');


  select * from customers;

  select * from orders;

  select * from order_items;


  select count(*)
  from customers c 
  left join orders o 
  on equal_null(c.customer_id,o.customer_id)
  left join order_items oi 
  on equal_null(o.order_id,oi.order_id);



Write a SQL query to return the user_id and their longest consecutive streak of days. Return only the user(s) with the maximum streak.

Hint: Classic approach — use ROW_NUMBER() and date subtraction to group consecutive days into streak groups, then count.


CREATE or replace TABLE user_activity (
  user_id       INT,
  activity_date DATE
);

INSERT INTO user_activity VALUES
  (1, '2024-01-01'), (1, '2024-01-02'), (1, '2024-01-03'),
  (1, '2024-01-05'), (1, '2024-01-06'),
  (2, '2024-01-01'), (2, '2024-01-02'), (2, '2024-01-03'),
  (2, '2024-01-04'), (2, '2024-01-05'),
  (3, '2024-01-10'), (3, '2024-01-12'), (3, '2024-01-13'),
  (4, '2024-01-07'), (4, '2024-01-08'), (4, '2024-01-09'),
  (4, '2024-01-10'), (4, '2024-01-11');


  select * from user_activity;


WITH streaks AS (
  SELECT
    user_id,
    DATEADD('day', -ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY activity_date), activity_date) AS grp
  FROM user_activity
),
streak_counts AS (
  SELECT user_id, COUNT(*) AS streak_len
  FROM streaks
  GROUP BY user_id, grp
),
max_streaks AS (
  SELECT user_id, MAX(streak_len) AS longest_streak
  FROM streak_counts
  GROUP BY user_id
)
SELECT user_id, longest_streak
FROM max_streaks
WHERE longest_streak = (SELECT MAX(longest_streak) FROM max_streaks);



Find employees with consecutive login days

The employee_logins table records one login row per employee per day. Some employees have gaps in their login history. Your task is to identify employees who have logged in for at least 3 consecutive days and return their name along with the streak details.

CREATE or replace TABLE employees (
  emp_id   INT PRIMARY KEY,
  emp_name VARCHAR(50)
);

CREATE or replace TABLE employee_logins (
  emp_id     INT,
  login_date DATE
);

INSERT INTO employees VALUES
  (1, 'Alice'), (2, 'Bob'), (3, 'Carol'),
  (4, 'Dave'),  (5, 'Eve');

INSERT INTO employee_logins VALUES
  (1, '2024-03-01'), (1, '2024-03-02'), (1, '2024-03-03'), (1, '2024-03-05'),
  (2, '2024-03-01'), (2, '2024-03-03'), (2, '2024-03-04'),
  (3, '2024-03-10'), (3, '2024-03-11'), (3, '2024-03-12'), (3, '2024-03-13'),
  (4, '2024-03-07'), (4, '2024-03-09'),
  (5, '2024-03-01'), (5, '2024-03-02');


  SELECT * FROM employee_logins;

WITH cte AS (
  SELECT
    emp_id,
    login_date,
    DATEADD('day', -ROW_NUMBER() OVER (PARTITION BY emp_id ORDER BY login_date), login_date) AS grp
  FROM employee_logins
),
cte1 AS (
  SELECT emp_id, COUNT(*) AS streak_len
  FROM cte
  GROUP BY emp_id, grp
)
SELECT e.emp_id, e.emp_name, c.streak_len
FROM cte1 c
JOIN employees e ON e.emp_id = c.emp_id
WHERE c.streak_len >= 3;




CREATE TABLE table_a (
  id  INT,
  val INT
);

CREATE TABLE table_b (
  id  INT,
  val INT
);

INSERT INTO table_a VALUES (1, 1), (2, 1), (3, 2), (4, NULL);

INSERT INTO table_b VALUES (1, 1), (2, 1), (3, 1), (4, NULL), (5, 2);


select a.*,b.*
from table_a a
inner join table_b b
on a.id= b.id;

select a.*,b.*
from table_a a
left join table_b b
on a.id= b.id;


select a.*,b.*
from table_a a
inner join table_b b
on a.val= b.val
order by a.id


CREATE OR REPLACE TABLE customer (
  id   INT PRIMARY KEY,
  name VARCHAR(50)
);

CREATE OR REPLACE TABLE product (
  id   INT PRIMARY KEY,
  name VARCHAR(50)
);

CREATE OR REPLACE TABLE orders (
  id          INT PRIMARY KEY,
  customer_id INT,
  product_id  INT
);

INSERT INTO customer VALUES (1,'john'),(2,'max'),(3,'bill'),(4,'sam');

INSERT INTO product VALUES (1,'iphone'),(2,'samsung'),(3,'xiaomi');

INSERT INTO orders VALUES (1,3,1),(2,1,2),(3,1,1),(4,2,3);

Q1: Find customers who bought minimum one product — return their name.
Q2: Find customers who never bought any product — use a LEFT JOIN approach.
Q3: Find customers who bought both iphone and samsung but never bought xiaomi.

;
SELECT C.NAME,COUNT(*)
FROM CUSTOMER C
INNER JOIN ORDERS O
ON C.ID = O.CUSTOMER_ID
GROUP BY C.NAME
;

SELECT C.NAME
FROM CUSTOMER C
LEFT JOIN ORDERS O
ON C.ID = O.CUSTOMER_ID
WHERE O.CUSTOMER_ID IS NULL;


SELECT id FROM (
  SELECT C.id FROM CUSTOMER C
  JOIN ORDERS O ON C.ID = O.CUSTOMER_ID
  JOIN PRODUCT P ON O.PRODUCT_ID = P.ID
  WHERE P.NAME = 'samsung'
  INTERSECT
  SELECT C.id FROM CUSTOMER C
  JOIN ORDERS O ON C.ID = O.CUSTOMER_ID
  JOIN PRODUCT P ON O.PRODUCT_ID = P.ID
  WHERE P.NAME = 'iphone'
) both_bought
WHERE id NOT IN (
  SELECT O.CUSTOMER_ID FROM ORDERS O
  JOIN PRODUCT P ON P.ID = O.PRODUCT_ID
  WHERE P.NAME = 'xiaomi'
);

SELECT C.id, C.name
FROM CUSTOMER C
WHERE EXISTS (
  SELECT 1 FROM ORDERS O JOIN PRODUCT P ON O.PRODUCT_ID = P.ID
  WHERE O.CUSTOMER_ID = C.ID AND P.NAME = 'iphone'
)
AND EXISTS (
  SELECT 1 FROM ORDERS O JOIN PRODUCT P ON O.PRODUCT_ID = P.ID
  WHERE O.CUSTOMER_ID = C.ID AND P.NAME = 'samsung'
)
AND NOT EXISTS (
  SELECT 1 FROM ORDERS O JOIN PRODUCT P ON O.PRODUCT_ID = P.ID
  WHERE O.CUSTOMER_ID = C.ID AND P.NAME = 'xiaomi'
);


-- Create Table
CREATE OR REPLACE TABLE recharge_history (
    user_id INT,
    recharge_date DATE,
    expired_date DATE
);

-- Sample Data
INSERT INTO recharge_history VALUES
(101, '2025-01-01', '2025-01-29'),
(101, '2025-01-29', '2025-02-26'),

(102, '2025-01-01', '2025-01-29'),
(102, '2025-01-30', '2025-02-27'),

(103, '2025-01-01', '2025-01-29'),
(103, '2025-02-05', '2025-03-05'),

(104, '2025-01-10', '2025-04-04'),
(104, '2025-04-04', '2025-06-28'),

(105, '2025-01-15', '2025-03-12'),
(105, '2025-03-12', '2025-05-07'),

(106, '2025-01-20', '2025-02-17'),
(106, '2025-02-15', '2025-03-15');

(107, '2025-01-01', '2025-01-29'),
(107, '2025-01-31', '2025-02-28'),

--EXPECTED_OUPTUT

+---------+---------------+--------------+
| user_id | recharge_date | expired_date |
+---------+---------------+--------------+
| 101     | 2025-01-01    | 2025-01-29   |
| 102     | 2025-01-01    | 2025-01-29   |
| 104     | 2025-01-10    | 2025-04-04   |
| 105     | 2025-01-15    | 2025-03-12   |
+---------+---------------+--------------+


--
;
WITH next_recharge AS (
  SELECT 
    user_id,
    recharge_date,
    expired_date,
    LEAD(recharge_date) OVER (PARTITION BY user_id ORDER BY recharge_date) AS next_recharge_date
  FROM recharge_history
)
SELECT user_id
FROM next_recharge
WHERE next_recharge_date IS NOT NULL
  AND DATEDIFF(DAY, expired_date, next_recharge_date) BETWEEN 0 AND 1
QUALIFY ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY recharge_date) = 1;

-- NOT EXISTS approach: exclude entire user_id if any gap > 1 day or overlap exists
WITH bad_users AS (
  SELECT DISTINCT A.user_id
  FROM recharge_history A
  JOIN recharge_history B
    ON A.user_id = B.user_id
    AND B.recharge_date > A.recharge_date
  WHERE NOT (DATEDIFF(DAY, A.expired_date, B.recharge_date) BETWEEN 0 AND 1)
)
SELECT T1.user_id, T1.recharge_date, T1.expired_date
FROM recharge_history T1
WHERE NOT EXISTS (SELECT 1 FROM bad_users B WHERE B.user_id = T1.user_id)
QUALIFY ROW_NUMBER() OVER (PARTITION BY T1.user_id ORDER BY T1.recharge_date) = 1;

CREATE OR REPLACE TABLE members (
    member_id     VARCHAR(10)   NOT NULL,
    member_name   VARCHAR(100)  NOT NULL,
    plan_type     VARCHAR(20),
    state_cd      VARCHAR(2),
    enroll_dt     DATE,
    term_dt       DATE
);

INSERT INTO members VALUES
    ('M001', 'Alice Johnson',   'MEDICAID', 'NY', '2022-01-01', NULL),
    ('M002', 'Brian Smith',     'CHIP',     'NY', '2021-06-15', NULL),
    ('M003', 'Carol Davis',     'MEDICAID', 'NJ', '2023-03-01', NULL),
    ('M004', 'David Lee',       'MEDICARE', 'NY', '2020-09-01', NULL),
    ('M005', 'Eva Martinez',    'MEDICAID', 'CT', '2022-11-01', NULL);


CREATE OR REPLACE TABLE claims (
    claim_id      VARCHAR(10)   NOT NULL,
    member_id     VARCHAR(10)   NOT NULL,
    claim_dt      DATE          NOT NULL,
    claim_year    NUMBER(4)     NOT NULL,
    claim_amt     NUMBER(10,2)  NOT NULL,
    claim_status  VARCHAR(20)   NOT NULL,
    service_type  VARCHAR(30)
);

INSERT INTO claims VALUES
    ('C001', 'M001', '2024-01-10', 2024, 1500.00, 'APPROVED',  'INPATIENT'),
    ('C002', 'M001', '2024-03-22', 2024,  320.50, 'APPROVED',  'OUTPATIENT'),
    ('C003', 'M001', '2023-11-05', 2023,  800.00, 'APPROVED',  'PHARMACY'),
    ('C004', 'M002', '2024-02-14', 2024, 2200.00, 'DENIED',    'INPATIENT'),
    ('C005', 'M002', '2024-06-30', 2024,  450.75, 'APPROVED',  'OUTPATIENT'),
    ('C006', 'M004', '2023-07-19', 2023, 5100.00, 'APPROVED',  'INPATIENT'),
    ('C007', 'M004', '2024-08-01', 2024, 3300.00, 'APPROVED',  'INPATIENT'),
    ('C008', 'M004', '2024-09-15', 2024,  980.00, 'PENDING',   'OUTPATIENT');

-- Note: M003 (Carol Davis) and M005 (Eva Martinez) have NO claims at all


Select * from members;

select * from claims;


-- ERROR: Unsupported subquery type — correlated subquery in FROM clause
SELECT m.member_id,
       m.member_name,
       lc.last_claim_dt
FROM   members m,
       lateral (SELECT claim_dt AS last_claim_dt
        FROM   claims c
        WHERE  c.member_id = m.member_id   
        ) lc;


CREATE OR REPLACE TABLE contacts AS
SELECT column1 AS id, PARSE_JSON(column2) AS data
FROM VALUES
    (1, '{"name":"John","phones":[{"type":"home","numbers":["555-1234","555-5678"]},{"type":"work","numbers":["555-9999"]}]}'),
    (2, '{"name":"Jane","phones":[{"type":"mobile","numbers":["555-0000"]}]}');

select * from contacts;

SELECT
    c.id,
    c.data:name::STRING AS name,
    f1.value:type::STRING AS phone_type,
    f2.value::STRING AS phone_number
FROM contacts c,
     LATERAL FLATTEN(INPUT => c.data:phones) f1,        -- 1st level: phones array
     LATERAL FLATTEN(INPUT => f1.value:numbers) f2;     -- 2nd level: numbers within each phone


CREATE OR REPLACE TABLE products (
    product_id INT,
    name VARCHAR(50)
);

INSERT INTO products VALUES
    (1, 'Widget'),
    (2, 'Gadget'),
    (3, 'Doohickey');

CREATE OR REPLACE TABLE sales (
    product_id INT,
    qty INT
);

INSERT INTO sales VALUES
    (1, 10),
    (1, 5),
    (2, 20),
    (2, 8),
    (3, 15);

SELECT p.product_id, p.name, stats.total_sold
FROM products p, LATERAL (
    SELECT SUM(qty) AS total_sold
    FROM sales
    WHERE product_id = p.product_id
) stats;


CREATE OR REPLACE TABLE customers (
    customer_id INT,
    name VARCHAR(50)
);

INSERT INTO customers VALUES
    (1, 'Alice'),
    (2, 'Bob'),
    (3, 'Charlie');

CREATE OR REPLACE TABLE orders (
    order_id INT,
    customer_id INT,
    total NUMBER(10,2)
);

INSERT INTO orders VALUES
    (101, 1, 250.00),
    (102, 1, 450.00),
    (103, 1, 120.00),
    (104, 1, 800.00),
    (105, 2, 300.00),
    (106, 2, 950.00),
    (107, 2, 175.00),
    (108, 2, 620.00),
    (109, 3, 410.00),
    (110, 3, 90.00);

SELECT c.customer_id, top_o.*
FROM customers c, LATERAL (
    SELECT order_id, total
    FROM orders
    WHERE customer_id = c.customer_id
) top_o
qualify row_number() over(partition by customer_id order by top_o.total ) <= 3;


identify products that have been sold but have no record in the Products table and also calculate how many times each missing product have been sold.

-- Products table (master catalog)
CREATE OR REPLACE TABLE Products (
    product_id   INT,
    product_name VARCHAR(100),
    category     VARCHAR(50),
    price        DECIMAL(10,2)
);

INSERT INTO Products VALUES
    (1,  'Laptop',      'Electronics', 999.99),
    (2,  'Headphones',  'Electronics', 149.99),
    (3,  'Desk Chair',  'Furniture',   299.99),
    (4,  'Notebook',    'Stationery',  4.99),
    (5,  'Coffee Mug',  'Kitchen',     12.99);

-- Sales table (actual transactions)
CREATE OR REPLACE TABLE Sales (
    sale_id    INT,
    product_id INT,
    quantity   INT,
    sale_date  DATE
);

INSERT INTO Sales VALUES
    (1,  1,  2,  '2024-01-05'),   -- Laptop        ✓ exists
    (2,  2,  1,  '2024-01-06'),   -- Headphones    ✓ exists
    (3,  7,  3,  '2024-01-07'),   -- product_id 7  ✗ MISSING
    (4,  3,  1,  '2024-01-08'),   -- Desk Chair    ✓ exists
    (5,  9,  2,  '2024-01-09'),   -- product_id 9  ✗ MISSING
    (6,  7,  1,  '2024-01-10'),   -- product_id 7  ✗ MISSING (again)
    (7,  5,  4,  '2024-01-11'),   -- Coffee Mug    ✓ exists
    (8,  12, 1,  '2024-01-12');   -- product_id 12 ✗ MISSING


SELECT 
S.PRODUCT_ID,COUNT(*) AS CN
FROM  PRODUCTS P
RIGHT JOIN SALES S
ON P.PRODUCT_ID = S.PRODUCT_ID
WHERE P.PRODUCT_ID IS NULL 
GROUP BY S.PRODUCT_ID
ORDER BY CN DESC;



CREATE OR REPLACE TABLE StudentMarks (
    student_id   INT,
    student_name VARCHAR(50),
    subject      VARCHAR(50),
    marks        INT
);

INSERT INTO StudentMarks VALUES
    (1, 'Alice', 'Math',     90),
    (1, 'Alice', 'Science',  85),
    (1, 'Alice', 'English',  78),
    (1, 'Alice', 'History',  70),
    (2, 'Bob',   'Math',     60),
    (2, 'Bob',   'Science',  88),
    (2, 'Bob',   'English',  92),
    (2, 'Bob',   'History',  75),
    (3, 'Carol', 'Math',     55),
    (3, 'Carol', 'Science',  72),
    (3, 'Carol', 'English',  68),
    (3, 'Carol', 'History',  80);



    WITH ranked_marks AS (
    -- Step 1: Rank each student's subjects by marks (highest first)
    SELECT
        student_id,
        student_name,
        subject,
        marks,
        DENSE_RANK() OVER (
            PARTITION BY student_id
            ORDER BY     marks DESC
        ) AS subject_rank
    FROM  StudentMarks
    WHERE marks IS NOT NULL          -- guard against dirty data
      AND   marks BETWEEN 0 AND 100  -- sanity check on valid range
)

-- Step 2: Keep only top-2 ranked subjects, sum per student
SELECT
    student_id,
    student_name,
    SUM(marks)                  AS top2_total,
    COUNT(*)                     AS subjects_counted,  -- audit: should be 2
    LISTAGG(subject, ', ')
        WITHIN GROUP (ORDER BY marks DESC)
                                 AS top2_subjects      -- transparency col
FROM  ranked_marks
WHERE subject_rank <= 2
GROUP BY
    student_id,
    student_name
ORDER BY
    student_id;



/*
Write an SQL query to find the percentage of immediate orders in 
the first orders of all customers, rounded to 2 decimal places.

The first order of a customer is the order with the earliest order
date that customer made. It is guaranteed that a customer has exactly one first order.

If the preferred delivery date of the customer is the same as 
the order date then the order is called immediate otherwise it's called scheduled.
*/

-- 𝐓𝐚𝐛𝐥𝐞 
CREATE TABLE Delivery (
 delivery_id INT PRIMARY KEY,
 customer_id INT NOT NULL,
 order_date DATE NOT NULL,
 customer_pref_delivery_date DATE NOT NULL
);

-- 𝐈𝐧𝐬𝐞𝐫𝐭 𝐭𝐡𝐞 𝐝𝐚𝐭𝐚 
INSERT INTO Delivery (delivery_id, customer_id, order_date, customer_pref_delivery_date) VALUES
(1, 1, '2019-08-01', '2019-08-02'),(2, 2, '2019-08-02', '2019-08-02'),
(3, 1, '2019-08-11', '2019-08-12'),(4, 3, '2019-08-24', '2019-08-24'),
(5, 3, '2019-08-21', '2019-08-22'),(6, 2, '2019-08-11', '2019-08-13'),
(7, 4, '2019-08-09', '2019-08-09');


SELECT * FROM DELIVERY;

WITH CTE AS
(
    SELECT *,DENSE_RANK() OVER(PARTITION BY CUSTOMER_ID ORDER BY ORDER_DATE ASC) AS RN FROM DELIVERY
)
SELECT ROUND((SUM(CASE WHEN ORDER_DATE = CUSTOMER_PREF_DELIVERY_DATE THEN 1 ELSE 0 END ) / COUNT(*)) * 100,2) AS PERCEN  FROM CTE
WHERE RN = 1;



--
CREATE OR REPLACE TABLE CustomerPurchases (
    purchase_id   INT,
    customer_id   INT,
    customer_name VARCHAR(50),
    purchase_date DATE,
    amount        DECIMAL(10,2)
);

INSERT INTO CustomerPurchases VALUES
    -- Alice: purchases in ALL 4 quarters ✓
    (1,  1, 'Alice', '2024-01-15', 120.00),  -- Q1
    (2,  1, 'Alice', '2024-04-10', 200.00),  -- Q2
    (3,  1, 'Alice', '2024-07-22', 180.00),  -- Q3
    (4,  1, 'Alice', '2024-10-05', 250.00),  -- Q4

    -- Bob: missing Q3 ✗
    (5,  2, 'Bob',   '2024-02-18', 90.00),   -- Q1
    (6,  2, 'Bob',   '2024-05-30', 150.00),  -- Q2
    (7,  2, 'Bob',   '2024-11-11', 300.00),  -- Q4

    -- Carol: purchases in ALL 4 quarters ✓ (multiple in some)
    (8,  3, 'Carol', '2024-03-05', 60.00),   -- Q1
    (9,  3, 'Carol', '2024-06-19', 110.00),  -- Q2
    (10, 3, 'Carol', '2024-06-25', 75.00),   -- Q2 again (still counts as Q2)
    (11, 3, 'Carol', '2024-08-14', 200.00),  -- Q3
    (12, 3, 'Carol', '2024-12-01', 400.00),  -- Q4

    -- David: only Q1 and Q2 ✗
    (13, 4, 'David', '2024-01-30', 50.00),   -- Q1
    (14, 4, 'David', '2024-05-05', 80.00),   -- Q2

    -- Eve: purchases in ALL 4 quarters ✓
    (15, 5, 'Eve',   '2024-02-28', 95.00),   -- Q1
    (16, 5, 'Eve',   '2024-04-30', 130.00),  -- Q2
    (17, 5, 'Eve',   '2024-09-15', 175.00),  -- Q3
    (18, 5, 'Eve',   '2024-11-20', 220.00);  -- Q4


    SELECT * FROM CustomerPurchases;
WITH CTE AS
(
    SELECT CUSTOMER_ID,
    CASE WHEN MONTH(PURCHASE_DATE) BETWEEN 1 AND 3 THEN 'Q1'
    WHEN MONTH(PURCHASE_DATE) BETWEEN 4 AND 6 THEN 'Q2'
    WHEN MONTH(PURCHASE_DATE) BETWEEN 7 AND 9 THEN 'Q3'
    ELSE 'Q4' END AS QUATER
    FROM CUSTOMERPURCHASES
)
SELECT DISTINCT CUSTOMER_ID FROM CTE
QUALIFY COUNT(DISTINCT QUATER) OVER(PARTITION BY CUSTOMER_ID) >= 4;


WITH CTE AS
(
    SELECT CUSTOMER_ID,
    YEAR(PURCHASE_DATE) AS YEAR,
    QUARTER(PURCHASE_DATE) AS QUARTER,
    FROM CUSTOMERPURCHASES
)
SELECT DISTINCT CUSTOMER_ID FROM CTE
QUALIFY COUNT(DISTINCT QUARTER) OVER(PARTITION BY CUSTOMER_ID) >= 4;


CREATE OR REPLACE TABLE Users (
    user_id  INT,
    name     VARCHAR(100)
);

INSERT INTO Users VALUES
    (1,  'alice'),       -- all lowercase
    (2,  'BOB'),         -- all uppercase
    (3,  'cArOl'),       -- random mixed case
    (4,  'DAVID'),       -- all uppercase
    (5,  'eVE'),         -- mixed case
    (6,  'frank'),       -- all lowercase
    (7,  'GRACE'),       -- all uppercase
    (8,  'hENRY');       -- mixed case


    SELECT * FROM USERS;

    SELECT USER_ID,CONCAT(UPPER(LEFT(NAME,1)),LOWER(SUBSTR(NAME,2))) AS NAME FROM USERS;



MERGE INTO FACETS_CORE_TARGET.FID_IHT_DOWNCODE_GP_REPLICATE_ARCH AS target
    USING
    (
    SELECT * FROM STREAM_FID_IHT_DOWNCODE_GP_REPLICATE_ARCH
    QUALIFY ROW_NUMBER() OVER(PARTITION BY LINE_SEQ, ICM_PRODUCT, CLAIM_ID, CREATE_DTM ORDER BY SOURCE_UPDATE_TMSTP DESC)=1
    ) AS source
    ON EQUAL_NULL(target.LINE_SEQ, source.LINE_SEQ) AND EQUAL_NULL(target.ICM_PRODUCT, source.ICM_PRODUCT) AND EQUAL_NULL(target.CLAIM_ID, source.CLAIM_ID) AND EQUAL_NULL(target.CREATE_DTM, source.CREATE_DTM) AND target.DELETED_IND = 'N'
    WHEN MATCHED AND METADATA$ACTION = 'DELETE' AND METADATA$ISUPDATE = 'FALSE' THEN
        UPDATE SET target.DELETED_IND = 'Y', target.UPDATE_TMSTP = CURRENT_TIMESTAMP
    WHEN MATCHED AND METADATA$ACTION = 'INSERT' AND METADATA$ISUPDATE = 'TRUE' THEN
        UPDATE SET target.REC_LINE_STATUS = source.REC_LINE_STATUS, target.REC_HCPCS = source.REC_HCPCS, target.CREATE_DTM = source.CREATE_DTM, target.LOAD_DATE = source.LOAD_DATE, target.SUB_HCPCS = source.SUB_HCPCS, target.REASON1_ID = source.REASON1_ID, target.SOURCE_UPDATE_TMSTP = source.SOURCE_UPDATE_TMSTP, target.UPDATE_TMSTP = CURRENT_TIMESTAMP , target.DELETED_IND = 'N', target.PROCEDURE_REC_FLAG = source.PROCEDURE_REC_FLAG , target.MODIFIER_REC_FLAG = source.MODIFIER_REC_FLAG
    WHEN MATCHED AND METADATA$ACTION = 'INSERT' AND METADATA$ISUPDATE = 'FALSE' THEN
        UPDATE SET target.REC_LINE_STATUS = source.REC_LINE_STATUS, target.REC_HCPCS = source.REC_HCPCS, target.CREATE_DTM = source.CREATE_DTM, target.LOAD_DATE = source.LOAD_DATE, target.SUB_HCPCS = source.SUB_HCPCS, target.REASON1_ID = source.REASON1_ID, target.SOURCE_UPDATE_TMSTP = source.SOURCE_UPDATE_TMSTP, target.UPDATE_TMSTP = CURRENT_TIMESTAMP , target.DELETED_IND = 'N', target.PROCEDURE_REC_FLAG = source.PROCEDURE_REC_FLAG , target.MODIFIER_REC_FLAG = source.MODIFIER_REC_FLAG
    WHEN NOT MATCHED THEN
        INSERT (REC_LINE_STATUS, CLAIM_ID, LINE_SEQ, REC_HCPCS, ICM_PRODUCT, CREATE_DTM, LOAD_DATE, SUB_HCPCS, REASON1_ID, SOURCE_UPDATE_TMSTP, SOURCE_INSERT_TMSTP ,SOURCE_SYSTEM_CODE, INSERT_TMSTP, UPDATE_TMSTP, PROCEDURE_REC_FLAG, MODIFIER_REC_FLAG)
        VALUES (source.REC_LINE_STATUS, source.CLAIM_ID, source.LINE_SEQ, source.REC_HCPCS, source.ICM_PRODUCT, source.CREATE_DTM, source.LOAD_DATE, source.SUB_HCPCS, source.REASON1_ID, source.SOURCE_UPDATE_TMSTP, source.SOURCE_UPDATE_TMSTP, 'FID', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, source.PROCEDURE_REC_FLAG, source.MODIFIER_REC_FLAG)






























