CREATE OR ALTER VIEW int.action_plan_prism
AS

/*==============================================================================
    PURPOSE
        Produce one ALMP-aligned Action Plan per synthetic PRISM Action Plan.

    SOURCE
        int.action_plan_def_prism

    RESULT PRECEDENCE
        1. Latest intervention response outcome
        2. Latest intervention closure reason
        3. NULL if no defensible result

    LATEST INTERVENTION
        Highest intervention_sequence within each Action Plan.

    LIFECYCLE
        Preserve existing action_plan_status and dates.

    NOTE
        Code 8 is not inferred from entering another program; unresolved outcomes stay NULL.
        Other mandatory ALMP fields remain NULL pending source mappings.
==============================================================================*/

WITH latest_intervention AS
(
    SELECT
        d.client_id,
        d.action_plan_id,
        d.action_plan_sequence,
        d.action_plan_start_date,
        d.action_plan_end_date,
        d.action_plan_status,
        d.intervention_sequence,
        d.intervention_type,
        d.intervention_guid,
        d.intervention_end_date,
        d.effective_intervention_end_date,
        d.intervention_closure_reason_label,

        ROW_NUMBER() OVER
        (
            PARTITION BY
                d.client_id,
                d.action_plan_id
            ORDER BY
                d.intervention_sequence DESC,
                d.intervention_guid DESC
        ) AS rn

    FROM int.action_plan_def_prism AS d
),

/*==============================================================================
    Retrieve the original PRISM response and closure codes.
==============================================================================*/

intervention_outcomes AS
(
    SELECT
        CAST('ict_actionplan' AS varchar(100))
            AS intervention_type,

        CAST(ict_actionplanid AS varchar(100))
            AS intervention_guid,

        ict_responseoutcome
            AS response_outcome_code,

        ict_closurereason
            AS closure_reason_code

    FROM stg.prism_clt_ict_actionplan

    UNION ALL

    SELECT
        CAST('ict_serviceplan' AS varchar(100))
            AS intervention_type,

        CAST(ict_serviceplanid AS varchar(100))
            AS intervention_guid,

        ict_responseoutcome
            AS response_outcome_code,

        ict_closurereason
            AS closure_reason_code

    FROM stg.prism_ctr_ict_serviceplan
),

/*==============================================================================
    Attach source codes to the latest intervention.
==============================================================================*/

source_results AS
(
    SELECT
        l.*,

        o.response_outcome_code,
        o.closure_reason_code

    FROM latest_intervention AS l

    LEFT JOIN intervention_outcomes AS o
        ON o.intervention_type = l.intervention_type
       AND o.intervention_guid = l.intervention_guid

    WHERE l.rn = 1
),

/*==============================================================================
    Map PRISM response outcomes to ALMP result codes.

    Source: ict_responseoutcome
==============================================================================*/

response_mapping AS
(
    SELECT
        s.*,

        CASE s.response_outcome_code

            WHEN 802500000 THEN 2  -- Employed - Full Time
            WHEN 802500001 THEN 2  -- Employed - Part Time
            WHEN 802500002 THEN 3  -- Self-Employed
            WHEN 802500003 THEN 3  -- Started a new business
            WHEN 802500004 THEN 2  -- Returned to seasonal job
            WHEN 802500005 THEN 4  -- Enrolled in school
            WHEN 802500006 THEN NULL  -- Alternative employment program
            WHEN 802500007 THEN NULL  -- Training for new business
            WHEN 802500008 THEN NULL  -- New training program/service
            WHEN 802500009 THEN 1  -- Unemployed, available
            WHEN 802500010 THEN 6  -- Not in labour force
            WHEN 802500011 THEN 5  -- Disengaged
            WHEN 802500012 THEN 5  -- Could not be reached

            ELSE NULL

        END AS response_result_code

    FROM source_results AS s
),

/*==============================================================================
    Map PRISM closure reasons to ALMP result codes.

    Source: ict_closurereason
==============================================================================*/

closure_mapping AS
(
    SELECT
        r.*,

        CASE r.closure_reason_code

            WHEN 802500000 THEN 2  -- Returning to seasonal job
            WHEN 802500001 THEN 2  -- Employed
            WHEN 802500002 THEN 4  -- Enrolled in school
            WHEN 802500003 THEN NULL -- Alternative program is not new Action Plan
            WHEN 802500004 THEN NULL -- Not proof of labour force exit
            WHEN 802500005 THEN NULL -- Not proof of labour force exit
            WHEN 802500006 THEN 5  -- Moving out of catchment
            WHEN 802500007 THEN 5  -- Moving out of province
            WHEN 802500008 THEN 5  -- No access to services
            WHEN 802500009 THEN NULL -- Job ready does not establish unemployment
            WHEN 802500010 THEN NULL -- Not proof of labour force exit
            WHEN 802500011 THEN 5  -- Unable to contact
            WHEN 802500012 THEN 3  -- Starting a new business
            WHEN 802500013 THEN 5  -- Disengaged
            WHEN 802500014 THEN NULL -- Training is not new Action Plan
            WHEN 802500015 THEN 5  -- Other
            WHEN 802500016 THEN 5  -- Unknown
            WHEN 802500017 THEN 5  -- CRG - Ineligible
            WHEN 802500018 THEN 5  -- No evidence of progress
            WHEN 802500019 THEN 5  -- CRG - Reimbursed

            ELSE NULL

        END AS closure_result_code

    FROM response_mapping AS r
),

/*==============================================================================
    Apply result precedence.
==============================================================================*/

resolved_results AS
(
    SELECT
        c.*,

        COALESCE
        (
            c.response_result_code,
            c.closure_result_code
        ) AS resolved_result_code,

        CASE
            WHEN c.response_result_code IS NOT NULL
                THEN CAST('Response Outcome' AS varchar(30))

            WHEN c.closure_result_code IS NOT NULL
                THEN CAST('Closure Reason' AS varchar(30))

            ELSE CAST('Unresolved' AS varchar(30))
        END AS result_source

    FROM closure_mapping AS c
)

/*==============================================================================
    Final ALMP-aligned Action Plan projection.
==============================================================================*/

SELECT

    /* Source identity */

    CAST('PRISM' AS varchar(50))
        AS source_system,

    CAST(r.client_id AS varchar(100))
        AS client_id,

    CAST(r.action_plan_id AS varchar(120))
        AS action_plan_id,

    CAST(r.action_plan_sequence AS bigint)
        AS action_plan_sequence,

    /* Business Action Plan ID:
       Avoid silently truncating IDs longer than 30 characters. */

    CASE
        WHEN LEN(r.action_plan_id) <= 30
            THEN CAST(r.action_plan_id AS varchar(30))
        ELSE CAST(NULL AS varchar(30))
    END AS actionPlanID,

    /* Agreement and funding */

    CAST(NULL AS varchar(9))
        AS agreementNumber,

    CAST(NULL AS int)
        AS actionPlanFundingSource,

    /* Education */

    CAST(NULL AS int)
        AS educationLevel,

    CAST(NULL AS varchar(150))
        AS educationLevelComment,

    /* Provincial office */

    CAST(NULL AS varchar(15))
        AS provincialOfficeCode,

    /* Previous employment */

    CAST(NULL AS int)
        AS actionPlanPreviousEmployment,

    CAST(NULL AS int)
        AS actionPlanPreviousMultipleEmployment,

    CAST(NULL AS varchar(100))
        AS actionPlanPreviousEmployerName,

    CAST(NULL AS varchar(5))
        AS actionPlanPreviousEmploymentNOC,

    CAST(NULL AS varchar(4))
        AS actionPlanPreviousEmploymentNOCVersion,

    CAST(NULL AS varchar(6))
        AS actionPlanPreviousEmploymentNAICS,

    CAST(NULL AS varchar(4))
        AS actionPlanPreviousEmploymentNAICSVersion,

    CAST(NULL AS date)
        AS actionPlanPreviousEmploymentDate,

    CAST(NULL AS decimal(18,2))
        AS actionPlanPreviousEmploymentPayRate,

    CAST(NULL AS decimal(5,1))
        AS actionPlanPreviousEmploymentHours,

    /* Target employment */

    CAST(NULL AS varchar(6))
        AS actionPlanTargetNAICS,

    CAST(NULL AS varchar(4))
        AS actionPlanTargetNAICSVersion,

    CAST(NULL AS int)
        AS actionPlanPrecariousEmployment,

    /* Action Plan dates */

    CAST(r.action_plan_start_date AS date)
        AS actionPlanStartDate,

    CASE
        WHEN r.action_plan_status = 'Closed'
            THEN CAST(r.action_plan_end_date AS date)
        ELSE NULL
    END AS actionPlanEndDate,

    /* Action Plan result */

    CASE
        WHEN r.action_plan_status = 'Closed'
            THEN CAST(r.resolved_result_code AS int)
        ELSE NULL
    END AS actionPlanResultCode,

    /* Provisional: latest intervention closure or effective end date. */

    CASE
        WHEN r.action_plan_status = 'Closed' AND r.resolved_result_code IS NOT NULL
            THEN CAST(COALESCE(r.intervention_end_date, r.effective_intervention_end_date) AS date)
        ELSE NULL
    END AS actionPlanResultDate,

    /* System comment */

    CAST(NULL AS varchar(100))
        AS sysComment,

    /* Technical / validation fields */

    CAST(r.action_plan_status AS varchar(20))
        AS action_plan_status,

    CAST(r.intervention_sequence AS bigint)
        AS latest_intervention_sequence,

    CAST(r.intervention_type AS varchar(100))
        AS latest_intervention_type,

    CAST(r.intervention_guid AS varchar(100))
        AS latest_intervention_guid,

    CAST(r.response_outcome_code AS int)
        AS latest_response_outcome_code,

    CAST(r.closure_reason_code AS int)
        AS latest_closure_reason_code,

    CAST(r.result_source AS varchar(30))
        AS result_source,

    CAST(r.effective_intervention_end_date AS date)
        AS latest_effective_intervention_end_date

FROM resolved_results AS r;