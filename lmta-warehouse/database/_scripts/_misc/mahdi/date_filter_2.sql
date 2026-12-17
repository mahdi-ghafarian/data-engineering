/* ============================================================
   LMTA - PRISM INTERVENTION REPORTING
   Annual / Quarterly / Monthly

   Fiscal year: April 1 to March 31

   Fiscal quarters:
     Q1 = April - June
     Q2 = July - September
     Q3 = October - December
     Q4 = January - March

   Fiscal months:
      1 = April
      2 = May
      3 = June
      4 = July
      5 = August
      6 = September
      7 = October
      8 = November
      9 = December
     10 = January
     11 = February
     12 = March

   Date filtering:
     Include interventions started, modified, or ended
     during the selected reporting period.

   End date is exclusive.
   ============================================================ */


/* ============================================================
   1. REPORTING PARAMETERS
   ============================================================ */

DECLARE @Frequency VARCHAR(10) = 'QUARTERLY';
DECLARE @FiscalYear VARCHAR(9) = '2026-2027';
DECLARE @FiscalQuarter INT = 3;
DECLARE @FiscalMonth INT = NULL;


/* ============================================================
   2. VALIDATE PARAMETERS
   ============================================================ */

DECLARE @FiscalStartYear INT =
    TRY_CONVERT(INT, LEFT(@FiscalYear, 4));

IF @Frequency IS NULL
   OR @Frequency NOT IN ('ANNUAL', 'QUARTERLY', 'MONTHLY')
BEGIN
    THROW 50001, 'Invalid reporting frequency.', 1;
END;

IF @FiscalStartYear IS NULL
   OR @FiscalStartYear NOT BETWEEN 1 AND 9998
   OR @FiscalYear <> CONCAT(
       @FiscalStartYear,
       '-',
       @FiscalStartYear + 1
   )
BEGIN
    THROW 50002, 'Invalid fiscal year.', 1;
END;

IF @Frequency = 'QUARTERLY'
   AND (
       @FiscalQuarter IS NULL
       OR @FiscalQuarter NOT BETWEEN 1 AND 4
   )
BEGIN
    THROW 50003, 'Fiscal quarter must be between 1 and 4.', 1;
END;

IF @Frequency = 'MONTHLY'
   AND (
       @FiscalMonth IS NULL
       OR @FiscalMonth NOT BETWEEN 1 AND 12
   )
BEGIN
    THROW 50004, 'Fiscal month must be between 1 and 12.', 1;
END;


/* ============================================================
   3. CALCULATE FISCAL YEAR START DATE
   ============================================================ */

DECLARE @FiscalStartDate DATE =
    DATEFROMPARTS(
        @FiscalStartYear,
        4,
        1
    );


/* ============================================================
   4. CALCULATE REPORTING START DATE
   ============================================================ */

DECLARE @StartDate DATE =
    CASE

        WHEN @Frequency = 'ANNUAL'
        THEN @FiscalStartDate

        WHEN @Frequency = 'QUARTERLY'
        THEN DATEADD(
            MONTH,
            (@FiscalQuarter - 1) * 3,
            @FiscalStartDate
        )

        WHEN @Frequency = 'MONTHLY'
        THEN DATEADD(
            MONTH,
            @FiscalMonth - 1,
            @FiscalStartDate
        )

    END;


/* ============================================================
   5. CALCULATE REPORTING END DATE
   End date is exclusive.
   ============================================================ */

DECLARE @EndDate DATE =
    CASE

        WHEN @Frequency = 'ANNUAL'
        THEN DATEADD(
            YEAR,
            1,
            @StartDate
        )

        WHEN @Frequency = 'QUARTERLY'
        THEN DATEADD(
            MONTH,
            3,
            @StartDate
        )

        WHEN @Frequency = 'MONTHLY'
        THEN DATEADD(
            MONTH,
            1,
            @StartDate
        )

    END;


/* ============================================================
   6. DISPLAY SELECTED REPORTING PERIOD
   ============================================================ */

SELECT
    @Frequency AS reporting_frequency,
    @FiscalYear AS fiscal_year,
    @FiscalQuarter AS fiscal_quarter,
    @FiscalMonth AS fiscal_month,
    @StartDate AS period_start_date,
    DATEADD(DAY, -1, @EndDate) AS period_end_date;


/* ============================================================
   7. FILTER PRISM INTERVENTIONS
   ============================================================ */

SELECT
    i.client_id,
    i.intervention_type,
    i.intervention_guid,
    i.intervention_id,
    i.intervention_title,
    i.contract_number,
    i.contract,
    i.subprogram,
    i.intervention_start_date,
    i.intervention_end_date,
    i.intervention_status_code,
    i.intervention_status_label,
    i.intervention_closure_reason_code,
    i.intervention_closure_reason_label,
    i.intervention_response_outcome_code,
    i.intervention_response_outcome_label,
    i.intervention_response_received_date,
    i.intervention_created_date,
    i.intervention_modified_date

FROM int.intervention_prism_s1 AS i

WHERE
(
    -- 1. Intervention started in the reporting period
    (
        i.intervention_start_date >= @StartDate
        AND i.intervention_start_date < @EndDate
    )

    OR

    -- 2. Intervention started in the fiscal year
    --    AND was closed or modified in the reporting period
    (
        i.intervention_start_date >= @FiscalStartDate
        AND i.intervention_start_date < DATEADD(YEAR, 1, @FiscalStartDate)

        AND
        (
            (
                i.intervention_end_date >= @StartDate
                AND i.intervention_end_date < @EndDate
            )
            OR
            (
                i.intervention_modified_date >= @StartDate
                AND i.intervention_modified_date < @EndDate
            )
        )
    )
);