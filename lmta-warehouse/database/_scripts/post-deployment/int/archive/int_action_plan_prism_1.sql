CREATE OR ALTER VIEW int.action_plan_prism
AS

/*==============================================================
    PURPOSE
        Transform PRISM synthetic action plans into an
        ALMP-aligned action-plan dataset.

    SOURCE
        int.action_plan_def_prism

    GRAIN
        One row per client_id + action_plan_id.

    RESULT RULE
        For Closed plans, use the closure reason from the
        intervention with the highest intervention_sequence.

        If no recognized result exists, assign code 5.

    NOTE
        Canonical bigint hierarchy IDs are assigned downstream.
==============================================================*/

WITH source_data AS
(
    SELECT
        d.client_id,
        d.action_plan_id,
        d.action_plan_sequence,
        d.action_plan_start_date,
        d.action_plan_end_date,
        d.action_plan_status,
        d.intervention_sequence,
        d.intervention_guid,
        d.intervention_end_date,
        d.effective_intervention_end_date,
        d.intervention_closure_reason_label
    FROM int.action_plan_def_prism AS d
),

/*==============================================================
    1. Select the latest intervention in each action plan.
==============================================================*/

ranked_interventions AS
(
    SELECT
        s.*,

        ROW_NUMBER() OVER
        (
            PARTITION BY
                s.client_id,
                s.action_plan_id

            ORDER BY
                s.intervention_sequence DESC,
                s.intervention_guid DESC
        ) AS rn

    FROM source_data AS s
),

/*==============================================================
    2. Normalize the latest intervention's closure reason.
==============================================================*/

latest_intervention AS
(
    SELECT
        r.*,

        LOWER
        (
            TRIM(r.intervention_closure_reason_label)
        ) AS closure_reason

    FROM ranked_interventions AS r

    WHERE r.rn = 1
),

/*==============================================================
    3. Map PRISM closure reasons to ALMP result codes.

    Accepted values:
        1 = Unemployed but available for work
        2 = Employed
        3 = Self-employed
        4 = Returned to school
        5 = Unspecified
        6 = Not in labour force
        7 = Work-sharing
        8 = Starting a new action plan

    IMPORTANT:
        Source labels below require verification against
        actual PRISM choice values.
==============================================================*/

mapped_results AS
(
    SELECT
        l.*,

        CASE

            WHEN l.closure_reason IN
            (
                'unemployed',
                'unemployed but available for work',
                'unemployed - available for work'
            )
                THEN 1

            WHEN l.closure_reason IN
            (
                'employed',
                'employment',
                'found employment'
            )
                THEN 2

            WHEN l.closure_reason IN
            (
                'self-employed',
                'self employed',
                'self-employment'
            )
                THEN 3

            WHEN l.closure_reason IN
            (
                'returned to school',
                'return to school',
                'returned to education'
            )
                THEN 4

            WHEN l.closure_reason IN
            (
                'unspecified',
                'unable to contact',
                'could not be reached'
            )
                THEN 5

            WHEN l.closure_reason IN
            (
                'not in labour force',
                'not in the labour force'
            )
                THEN 6

            WHEN l.closure_reason IN
            (
                'work-sharing',
                'work sharing'
            )
                THEN 7

            WHEN l.closure_reason IN
            (
                'starting a new action plan',
                'new action plan'
            )
                THEN 8

            ELSE 5

        END AS mapped_result_code

    FROM latest_intervention AS l
),

/*==============================================================
    4. Build the ALMP action-plan projection.
==============================================================*/

final_action_plans AS
(
    SELECT

        /*------------------------------------------------------
            Source identifiers
        ------------------------------------------------------*/

        CAST(
            'PRISM' AS varchar(50)
        ) AS source_system,

        CAST(
            m.client_id AS varchar(100)
        ) AS client_id,

        CAST(
            m.action_plan_id AS varchar(120)
        ) AS action_plan_id,

        CAST(
            m.action_plan_sequence AS bigint
        ) AS action_plan_sequence,

        CAST(
            LEFT(m.action_plan_id, 30) AS varchar(30)
        ) AS actionPlanID,

        /*------------------------------------------------------
            Agreement and funding
        ------------------------------------------------------*/

        CAST(NULL AS varchar(9))
            AS agreementNumber,

        CAST(NULL AS int)
            AS actionPlanFundingSource,

        /*------------------------------------------------------
            Education
        ------------------------------------------------------*/

        CAST(NULL AS int)
            AS educationLevel,

        CAST(NULL AS varchar(150))
            AS educationLevelComment,

        /*------------------------------------------------------
            Provincial office
        ------------------------------------------------------*/

        CAST(NULL AS varchar(15))
            AS provincialOfficeCode,

        /*------------------------------------------------------
            Previous employment
        ------------------------------------------------------*/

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

        /*------------------------------------------------------
            Target employment
        ------------------------------------------------------*/

        CAST(NULL AS varchar(6))
            AS actionPlanTargetNAICS,

        CAST(NULL AS varchar(4))
            AS actionPlanTargetNAICSVersion,

        CAST(NULL AS int)
            AS actionPlanPrecariousEmployment,

        /*------------------------------------------------------
            Action-plan dates
        ------------------------------------------------------*/

        CAST(
            m.action_plan_start_date AS date
        ) AS actionPlanStartDate,

        CASE
            WHEN m.action_plan_status = 'Closed'
                THEN CAST(
                    m.action_plan_end_date AS date
                )
            ELSE NULL
        END AS actionPlanEndDate,

        /*------------------------------------------------------
            Action-plan result
        ------------------------------------------------------*/

        CASE
            WHEN m.action_plan_status = 'Closed'
                THEN CAST(
                    m.mapped_result_code AS int
                )
            ELSE NULL
        END AS actionPlanResultCode,

        CASE
            WHEN m.action_plan_status = 'Closed'
                THEN CAST(
                    m.action_plan_end_date AS date
                )
            ELSE NULL
        END AS actionPlanResultDate,

        /*------------------------------------------------------
            System comment
        ------------------------------------------------------*/

        CAST(NULL AS varchar(100))
            AS sysComment,

        /*------------------------------------------------------
            Technical validation columns
        ------------------------------------------------------*/

        CAST(
            m.action_plan_status AS varchar(20)
        ) AS action_plan_status,

        CAST(
            m.intervention_sequence AS bigint
        ) AS latest_intervention_sequence,

        CAST(
            m.intervention_guid AS varchar(100)
        ) AS latest_intervention_guid,

        CAST(
            m.intervention_closure_reason_label
            AS varchar(500)
        ) AS latest_intervention_closure_reason,

        CAST(
            m.intervention_end_date AS date
        ) AS latest_intervention_end_date,

        CAST(
            m.effective_intervention_end_date AS date
        ) AS latest_effective_intervention_end_date

    FROM mapped_results AS m
)

SELECT *
FROM final_action_plans;