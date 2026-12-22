CREATE OR ALTER VIEW int.intervention_prism_s2
AS

/*
================================================================================
Map PRISM interventions, derive reporting values, then shape the ALMP output.
================================================================================
*/
WITH mapped AS
(
    SELECT
        s.*,
        selected_rule.almp_intervention_code AS mapped_intervention_code,
        selected_rule.is_essential_skills AS mapped_is_essential_skills
    FROM int.intervention_prism_s1 AS s -- source
    OUTER APPLY
    (
        SELECT TOP (1)
            r.almp_intervention_code,
            r.is_essential_skills
        FROM ref.intervention_map_prism AS r
        WHERE r.is_active = 1
          AND r.intervention_type = s.intervention_type
          AND (r.effective_from IS NULL
               OR CAST(s.intervention_start_date AS date) >= r.effective_from)
          AND (r.effective_to IS NULL
               OR CAST(s.intervention_start_date AS date) <= r.effective_to)
          AND
          (
              (r.rule_type = 'ACTION_PLAN'
               AND s.intervention_type = 'ict_actionplan')
              OR
              (r.rule_type = 'CONTRACT'
               AND r.contract_number = s.contract_number)
              OR
              (r.rule_type = 'PROVIDER'
               AND (
                   (r.service_provider_guid IS NOT NULL
                    AND r.service_provider_guid = s.service_provider_guid)
                   OR
                   (r.service_provider_guid IS NULL
                    AND r.service_provider_name = s.service_provider_name)
               ))
              OR
              (r.rule_type = 'PROGRAM'
               AND r.contract_type_guid = s.contract_type_guid
               AND r.subprogram_type_guid = s.subprogram_type_guid)
          )
        ORDER BY
            r.priority,
            r.rule_type,
            r.contract_number,
            r.service_provider_name,
            r.contract_type_guid,
            r.subprogram_type_guid,
            r.almp_intervention_code
    ) AS selected_rule
),

/*
================================================================================
Derive intervention titles, validate end dates, and calculate outcomes 
and essential skills.
================================================================================
*/

derived AS
(
    SELECT
        m.*,
        v.valid_end_date,

        -- intervention title
        CAST(CASE
      WHEN m.intervention_type = 'ict_actionplan' THEN 'Job Search and Career Planning'
      WHEN m.contract_type_name IS NOT NULL AND m.subprogram_type_name IS NOT NULL
        THEN CASE WHEN m.contract_type_name = m.subprogram_type_name THEN m.contract_type_name
                  ELSE m.contract_type_name + ' - ' + m.subprogram_type_name END
      ELSE NULL END AS varchar(150)) AS interventionTitle,

        -- intervention outcome
        CAST(CASE
      WHEN v.valid_end_date IS NULL THEN NULL
      WHEN m.intervention_type = 'ict_actionplan' AND m.intervention_status_code = 802500002 THEN 1
      WHEN m.intervention_type = 'ict_actionplan' AND m.intervention_status_code = 802500001 THEN 3
      WHEN m.intervention_type = 'ict_serviceplan' AND m.intervention_status_code = 802500001 THEN 1
      WHEN m.intervention_type = 'ict_serviceplan' AND m.intervention_status_code = 802500002 THEN 3
      WHEN m.intervention_type = 'ict_serviceplan' AND m.intervention_status_code = 802500003 THEN 6
      ELSE NULL END AS int) AS interventionOutcome,

        -- essential skills
        CAST(CASE
      WHEN m.mapped_is_essential_skills = 1
       THEN CASE WHEN m.intervention_status_code = 802500001 THEN 1
                 WHEN m.intervention_status_code IN (802500000,802500002,802500003) THEN 2
                 ELSE NULL END
      ELSE NULL END AS int) AS interventionEssentialSkills
    FROM mapped AS m
    
    -- valid end date
    CROSS APPLY
    (
        SELECT CASE
            WHEN m.intervention_end_date IS NOT NULL
             AND m.intervention_start_date IS NOT NULL
             AND m.intervention_end_date >= m.intervention_start_date
             AND (
                 (m.intervention_type = 'ict_actionplan' AND m.intervention_status_code IN (802500001,802500002))
                 OR (m.intervention_type = 'ict_serviceplan' AND m.intervention_status_code IN (802500001,802500002,802500003))
             )
            THEN m.intervention_end_date
            ELSE NULL
        END AS valid_end_date
    ) AS v
)

/*
================================================================================
-- Select and format the final ALMP intervention fields, including defaults 
and source metadata.
================================================================================
*/

SELECT
CAST(c.source_system AS varchar(50)) AS source_system,
c.client_id,
c.intervention_type,
c.intervention_id AS source_intervention_id,
c.intervention_guid,
LEFT(c.intervention_id,30) AS interventionID,
CAST(c.mapped_intervention_code AS varchar(3)) AS interventionCode,
c.interventionTitle,
CAST(c.intervention_start_date AS date) AS interventionStartDate,
CAST(c.valid_end_date AS date) AS interventionEndDate,
c.interventionOutcome,
CAST(NULL AS decimal(18,2)) AS interventionCost,
CAST(NULL AS int) AS interventionCostCategory,
CAST(NULL AS varchar(150)) AS interventionCostCategoryComment,
CAST(NULL AS varchar(5)) AS interventionRelatedNOC,
CAST(NULL AS varchar(4)) AS interventionRelatedNOCVersion,
CAST(2 AS int) AS interventionLanguageOfService,
c.interventionEssentialSkills,
CAST(8 AS int) AS interventionCredential,
CAST(NULL AS varchar(100)) AS sysComment,
c.contract_number,
c.contract_title,
c.contract_type_guid,
c.contract_type_name,
c.service_provider_guid,
c.service_provider_name,
c.subprogram_type_guid,
c.subprogram_type_name,
c.intervention_status_code,
c.intervention_status_label,
c.intervention_closure_reason_code,
c.intervention_closure_reason_label,
c.intervention_response_outcome_code,
c.intervention_response_outcome_label,
c.intervention_response_received_date,
c.intervention_created_date,
c.intervention_modified_date
FROM derived AS c
