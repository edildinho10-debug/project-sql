USE final_project;

# ============================================================
# 1. Список клиентов с непрерывной историей за год
#    (каждый месяц без пропусков с 01.06.2015 по 01.06.2016)
#    средний чек, средняя сумма покупок за месяц,
#    количество всех операций по клиенту за период
# ============================================================

SELECT
    t.ID_client,
    COUNT(*)                          AS total_operations,
    ROUND(SUM(t.Sum_payment), 2)      AS total_sum,
    ROUND(AVG(t.Sum_payment), 2)      AS avg_check,
    ROUND(SUM(t.Sum_payment) / 12, 2) AS avg_monthly_sum
FROM transactions_info t
JOIN (
    SELECT ID_client
    FROM (
        SELECT
            ID_client,
            DATE_FORMAT(STR_TO_DATE(date_new, '%d/%m/%Y'), '%Y-%m') AS mnth
        FROM transactions_info
        WHERE STR_TO_DATE(date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
        GROUP BY ID_client, DATE_FORMAT(STR_TO_DATE(date_new, '%d/%m/%Y'), '%Y-%m')
    ) monthly
    GROUP BY ID_client
    HAVING COUNT(DISTINCT mnth) = 12
) c ON t.ID_client = c.ID_client
WHERE STR_TO_DATE(t.date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY t.ID_client
ORDER BY total_sum DESC;


# ============================================================
# 2. Информация в разрезе месяцев:
#    a) средняя сумма чека в месяц
#    b) среднее количество операций в месяц
#    c) среднее количество клиентов, которые совершали операции
#    d) доля от общего количества операций за год
#       и доля в месяц от общей суммы операций
# ============================================================

SELECT
    ma.mnth                                              AS month,
    ma.avg_check,
    ROUND(ma.total_ops / ma.unique_clients, 2)           AS avg_ops_per_client,
    ma.unique_clients,
    ma.total_ops,
    ROUND(ma.total_ops   * 100.0 / t.grand_ops,  2)     AS pct_ops_of_year,
    ROUND(ma.monthly_sum * 100.0 / t.grand_sum,  2)     AS pct_sum_of_year
FROM (
    SELECT
        DATE_FORMAT(STR_TO_DATE(date_new, '%d/%m/%Y'), '%Y-%m') AS mnth,
        COUNT(*)                   AS total_ops,
        COUNT(DISTINCT ID_client)  AS unique_clients,
        ROUND(AVG(Sum_payment), 2) AS avg_check,
        SUM(Sum_payment)           AS monthly_sum
    FROM transactions_info
    WHERE STR_TO_DATE(date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY DATE_FORMAT(STR_TO_DATE(date_new, '%d/%m/%Y'), '%Y-%m')
) ma
CROSS JOIN (
    SELECT
        COUNT(*)         AS grand_ops,
        SUM(Sum_payment) AS grand_sum
    FROM transactions_info
    WHERE STR_TO_DATE(date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
) t
ORDER BY ma.mnth;


# ============================================================
# 2e. % соотношение M/F/NA в каждом месяце
#     с их долей затрат
# ============================================================

SELECT
    gm.mnth                                              AS month,
    gm.gender,
    gm.ops_count,
    ROUND(gm.ops_count * 100.0 / mt.month_ops, 2)       AS pct_clients,
    ROUND(gm.total_sum * 100.0 / mt.month_sum, 2)       AS pct_spending
FROM (
    SELECT
        DATE_FORMAT(STR_TO_DATE(t.date_new, '%d/%m/%Y'), '%Y-%m') AS mnth,
        COALESCE(c.Gender, 'NA')                                    AS gender,
        COUNT(*)                                                     AS ops_count,
        SUM(t.Sum_payment)                                           AS total_sum
    FROM transactions_info t
    LEFT JOIN customer_info c ON t.ID_client = c.Id_client
    WHERE STR_TO_DATE(t.date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY
        DATE_FORMAT(STR_TO_DATE(t.date_new, '%d/%m/%Y'), '%Y-%m'),
        COALESCE(c.Gender, 'NA')
) gm
JOIN (
    SELECT
        DATE_FORMAT(STR_TO_DATE(t.date_new, '%d/%m/%Y'), '%Y-%m') AS mnth,
        COUNT(*)          AS month_ops,
        SUM(Sum_payment)  AS month_sum
    FROM transactions_info t
    WHERE STR_TO_DATE(t.date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY DATE_FORMAT(STR_TO_DATE(t.date_new, '%d/%m/%Y'), '%Y-%m')
) mt ON gm.mnth = mt.mnth
ORDER BY gm.mnth, gm.gender;


# ============================================================
# 3. Возрастные группы клиентов с шагом 10 лет
#    (и отдельно клиенты без данных о возрасте)
#    сумма и количество операций за весь период
# ============================================================

SELECT
    age_group,
    COUNT(*)                    AS total_operations,
    ROUND(SUM(Sum_payment), 2)  AS total_sum
FROM (
    SELECT
        t.Sum_payment,
        CASE
            WHEN c.Age IS NULL  THEN 'Нет данных'
            WHEN c.Age < 20     THEN 'до 20'
            WHEN c.Age < 30     THEN '20-29'
            WHEN c.Age < 40     THEN '30-39'
            WHEN c.Age < 50     THEN '40-49'
            WHEN c.Age < 60     THEN '50-59'
            WHEN c.Age < 70     THEN '60-69'
            ELSE '70+'
        END AS age_group
    FROM transactions_info t
    LEFT JOIN customer_info c ON t.ID_client = c.Id_client
    WHERE STR_TO_DATE(t.date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
) ag
GROUP BY age_group
ORDER BY age_group;


# ============================================================
# 3. Возрастные группы клиентов — поквартально
#    средние показатели и % от квартала
# ============================================================

SELECT
    g.yr                                                AS year,
    g.qtr                                               AS quarter,
    g.age_group,
    g.ops,
    g.avg_payment,
    g.sum_payment,
    ROUND(g.sum_payment * 100.0 / qt.q_sum, 2)         AS pct_sum,
    ROUND(g.ops         * 100.0 / qt.q_ops, 2)         AS pct_ops
FROM (
    SELECT
        YEAR(STR_TO_DATE(t.date_new, '%d/%m/%Y'))       AS yr,
        QUARTER(STR_TO_DATE(t.date_new, '%d/%m/%Y'))    AS qtr,
        CASE
            WHEN c.Age IS NULL  THEN 'Нет данных'
            WHEN c.Age < 20     THEN 'до 20'
            WHEN c.Age < 30     THEN '20-29'
            WHEN c.Age < 40     THEN '30-39'
            WHEN c.Age < 50     THEN '40-49'
            WHEN c.Age < 60     THEN '50-59'
            WHEN c.Age < 70     THEN '60-69'
            ELSE '70+'
        END                                              AS age_group,
        COUNT(*)                                         AS ops,
        ROUND(AVG(t.Sum_payment), 2)                    AS avg_payment,
        ROUND(SUM(t.Sum_payment), 2)                    AS sum_payment
    FROM transactions_info t
    LEFT JOIN customer_info c ON t.ID_client = c.Id_client
    WHERE STR_TO_DATE(t.date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY
        YEAR(STR_TO_DATE(t.date_new, '%d/%m/%Y')),
        QUARTER(STR_TO_DATE(t.date_new, '%d/%m/%Y')),
        age_group
) g
JOIN (
    SELECT
        YEAR(STR_TO_DATE(date_new, '%d/%m/%Y'))         AS yr,
        QUARTER(STR_TO_DATE(date_new, '%d/%m/%Y'))      AS qtr,
        SUM(Sum_payment)                                 AS q_sum,
        COUNT(*)                                         AS q_ops
    FROM transactions_info
    WHERE STR_TO_DATE(date_new, '%d/%m/%Y') BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY
        YEAR(STR_TO_DATE(date_new, '%d/%m/%Y')),
        QUARTER(STR_TO_DATE(date_new, '%d/%m/%Y'))
) qt ON g.yr = qt.yr AND g.qtr = qt.qtr
ORDER BY g.yr, g.qtr, g.age_group;
