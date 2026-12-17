WITH sin_clean AS (
    SELECT
        c.ict_clientid,
        c.firstname,
        c.lastname,
        c.ict_sin,
        TRIM(c.ict_sin) AS sin
    FROM stg.prism_clt_contact AS c
    WHERE c.ict_clientid IS NOT NULL
      AND c.statecode = 0
),
sin_validation AS (
    SELECT
        c.*,
        (
            SELECT SUM(
                CASE
                    WHEN d.position % 2 = 0
                    THEN (d.digit * 2) / 10 + (d.digit * 2) % 10
                    ELSE d.digit
                END
            )
            FROM (VALUES
                (1, TRY_CONVERT(int, SUBSTRING(c.sin, 1, 1))),
                (2, TRY_CONVERT(int, SUBSTRING(c.sin, 2, 1))),
                (3, TRY_CONVERT(int, SUBSTRING(c.sin, 3, 1))),
                (4, TRY_CONVERT(int, SUBSTRING(c.sin, 4, 1))),
                (5, TRY_CONVERT(int, SUBSTRING(c.sin, 5, 1))),
                (6, TRY_CONVERT(int, SUBSTRING(c.sin, 6, 1))),
                (7, TRY_CONVERT(int, SUBSTRING(c.sin, 7, 1))),
                (8, TRY_CONVERT(int, SUBSTRING(c.sin, 8, 1))),
                (9, TRY_CONVERT(int, SUBSTRING(c.sin, 9, 1)))
            ) AS d(position, digit)
        ) AS checksum
    FROM sin_clean AS c
),
invalid_sins AS (
    SELECT
        *,
        CASE
            WHEN sin IS NULL
                THEN 'NULL SIN'
            WHEN sin = ''
                THEN 'Empty SIN'
            WHEN LEN(sin) <> 9
                THEN 'Invalid length'
            WHEN sin COLLATE Latin1_General_BIN2 LIKE '%[^0-9]%'
                THEN 'Non-numeric characters'
            WHEN sin = '000000000'
                THEN 'All zeros'
            WHEN checksum IS NULL OR checksum % 10 <> 0
                THEN 'Invalid checksum'
            ELSE NULL
        END AS invalid_reason
    FROM sin_validation
)
SELECT
    ict_clientid,
    firstname,
    lastname,
    ict_sin,
    invalid_reason
FROM invalid_sins
WHERE invalid_reason IS NOT NULL
ORDER BY invalid_reason, lastname, firstname;