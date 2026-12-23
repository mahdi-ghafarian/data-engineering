DECLARE @PERIOD AS VARCHAR (3) = 'P9';

--can be P3, P6, P9, P12
DECLARE @FISCALYEAR AS VARCHAR (9) = '2026-2027';

--Example: 2021-2022
DECLARE @p_Start_StartDate AS VARCHAR (23) =
    CAST (
        CAST (
            CAST (substring(@FISCALYEAR, 1, 4) AS INT) - 1
            AS VARCHAR (4)
        ) + '-04-01 00:00:00.001'
        AS DATETIME
    );

DECLARE @p_Start_EndDate AS VARCHAR (23) =
    CASE
        WHEN @PERIOD = 'P3' THEN
            CAST ((substring(@FISCALYEAR, 1, 4) + '-06-30 23:59:59') AS DATETIME)
        WHEN @PERIOD = 'P6' THEN
            CAST ((substring(@FISCALYEAR, 1, 4) + '-09-30 23:59:59') AS DATETIME)
        WHEN @PERIOD = 'P9' THEN
            CAST ((substring(@FISCALYEAR, 1, 4) + '-12-31 23:59:59') AS DATETIME)
        WHEN @PERIOD = 'P12' THEN
            CAST ((substring(@FISCALYEAR, 6, 4) + '-03-31 23:59:59') AS DATETIME)
        WHEN @PERIOD = 'P14' THEN
            CAST ((substring(@FISCALYEAR, 6, 4) + '-03-31 23:59:59') AS DATETIME)
        ELSE NULL
    END;

DECLARE @p_End_StartDate AS VARCHAR (23) =
    CASE
        WHEN @PERIOD = 'P3' THEN
            CAST ((substring(@FISCALYEAR, 1, 4) + '-04-01 00:00:00.001') AS DATETIME)
        WHEN @PERIOD = 'P6' THEN
            CAST ((substring(@FISCALYEAR, 1, 4) + '-07-01 00:00:00.001') AS DATETIME)
        WHEN @PERIOD = 'P9' THEN
            CAST ((substring(@FISCALYEAR, 1, 4) + '-10-01 00:00:00.001') AS DATETIME)
        WHEN @PERIOD = 'P12' THEN
            CAST ((substring(@FISCALYEAR, 6, 4) + '-01-01 00:00:00.001') AS DATETIME)
        WHEN @PERIOD = 'P14' THEN
            CAST ((substring(@FISCALYEAR, 1, 4) + '-04-01 00:00:00.001') AS DATETIME)
        ELSE NULL
    END;


SELECT DISTINCT
    ClientID,
    ActionPlanID,
    InterventionID,
    SocialInsuranceNumber,
    ProgramSessionID,
    InterventionTitle,
    InterventionLocation,
    InterventionStartDate,
    InterventionEndDate,
    EnrollmentStatus,
    InterventionOutcome,
    InterventionOutcomeDetail,
    InterventionRelatedNOC,
    NOCVersion,
    InterventionLanguageOfService,
    InterventionEssentialSkills,
    InterventionCredential,
    InterventionCode,
    Intervention_Program_Category,
    Intervention_Service_Provider,
    Intervention_Program_Name

FROM (
    (
        SELECT DISTINCT

            CASE
                WHEN (substring(C.ict_clientid, 0, 9) = 'ICT-CLT-')
                    THEN '12304560'
                ELSE ''
            END + substring(C.ict_clientid, 9, 6) AS ClientID,

            CASE
                WHEN (substring(AP.ict_name, 0, 9) = 'ICT-ACP-')
                    THEN '12307890'
                ELSE ''
            END + substring(AP.ict_name, 9, 6) AS ActionPlanID,

            CASE
                WHEN (substring(AP.ict_name, 0, 9) = 'ICT-ACP-')
                    THEN '12307890'
                ELSE ''
            END + substring(AP.ict_name, 9, 6) AS InterventionID,

            C.ict_sin AS SocialInsuranceNumber,

            AP.ict_name AS ProgramSessionID,

            'Job Search and Career Planning' AS InterventionTitle,

            --externalOfficeCode
            NULL AS InterventionLocation,

            CAST (year(AP.ict_actionplanstartdate) AS VARCHAR (4))
            + '-'
            + CASE
                WHEN (month(AP.ict_actionplanstartdate) < 10)
                    THEN '0' + CAST (month(AP.ict_actionplanstartdate) AS VARCHAR (1))
                ELSE CAST (month(AP.ict_actionplanstartdate) AS VARCHAR (2))
              END
            + '-'
            + CASE
                WHEN (day(AP.ict_actionplanstartdate) < 10)
                    THEN '0' + CAST (day(AP.ict_actionplanstartdate) AS VARCHAR (1))
                ELSE CAST (day(AP.ict_actionplanstartdate) AS VARCHAR (2))
              END AS InterventionStartDate,

            CASE
                WHEN (AP.ict_closuredate IS NULL)
                    OR (AP.ict_actionplanstartdate > AP.ict_closuredate)
                    OR (AP.ict_closuredate >= @p_Start_EndDate)
                    OR (NOT (AP.ict_actionplanstatus IN (802500002, 802500001)))
                    THEN NULL
                ELSE
                    CAST (year(AP.ict_closuredate) AS VARCHAR (4))
                    + '-'
                    + CASE
                        WHEN (month(AP.ict_closuredate) < 10)
                            THEN '0' + CAST (month(AP.ict_closuredate) AS VARCHAR (1))
                        ELSE CAST (month(AP.ict_closuredate) AS VARCHAR (2))
                      END
                    + '-'
                    + CASE
                        WHEN (day(AP.ict_closuredate) < 10)
                            THEN '0' + CAST (day(AP.ict_closuredate) AS VARCHAR (1))
                        ELSE CAST (day(AP.ict_closuredate) AS VARCHAR (2))
                      END
            END AS InterventionEndDate,

            NULL AS EnrollmentStatus,

            CASE
                WHEN (AP.ict_closuredate IS NULL)
                    OR (AP.ict_actionplanstartdate > AP.ict_closuredate)
                    OR (AP.ict_closuredate >= @p_Start_EndDate)
                    THEN NULL

                WHEN AP.ict_actionplanstatus = 802500002 THEN /*802500002 - Completed*/
                    '1' /*1 - Complete*/

                WHEN AP.ict_actionplanstatus = 802500001 THEN /*802500001 - Incomplete*/
                    '3'

                ELSE /*3 - Incomplete*/
                    NULL
            END AS InterventionOutcome,

            NULL AS InterventionOutcomeDetail,

            NULL AS InterventionRelatedNOC,

            NULL AS NOCVersion,

            2 AS InterventionLanguageOfService,

            NULL AS InterventionEssentialSkills,

            /*Always NULL for Client Data*/
            8 AS InterventionCredential,

            112 AS InterventionCode,

            'Career and Employment Services' AS Intervention_Program_Category,

            'ICT Career Services' AS Intervention_Service_Provider,

            'Job Search and Career Planning' AS Intervention_Program_Name

        FROM contact AS C

            INNER JOIN ict_actionplan AS AP
                ON C.contactid = AP.ict_client

        WHERE
            C.ict_sin IS NOT NULL

            AND C.ict_sin <> '000000000'

            AND C.ict_clientid IS NOT NULL

            AND AP.ict_actionplanstartdate IS NOT NULL

            AND C.statecode = 0

            AND (
                (
                    (AP.modifiedon >= @p_End_StartDate
                     AND AP.modifiedon <= @p_Start_EndDate)

                    OR (AP.ict_actionplanstartdate >= @p_Start_StartDate
                        AND AP.ict_actionplanstartdate <= @p_Start_EndDate)

                    OR (AP.ict_closuredate >= @p_End_StartDate
                        AND AP.ict_closuredate <= @p_Start_EndDate)
                )
                AND AP.ict_actionplanstartdate <= @p_Start_EndDate
            )

            AND AP.ict_actionplanstatus IS NOT NULL

    )
) AS DATA_REPORT;