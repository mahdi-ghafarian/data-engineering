CREATE OR ALTER VIEW int.intervention_prism_s2
AS
/*
===============================================================================
View: int.intervention_prism_s2
===============================================================================

Purpose: 
    Transform PRISM intervention records into ALMP-aligned fields.

Source:
    int.intervention_prism_s1

Processing:
    1. Retrieve intervention records from S1.
    2. Map PRISM interventions to ALMP intervention codes.
    3. Validate intervention end dates based on dates and statuses.
    4. Derive intervention titles, outcomes, and essential skills.
    5. Apply ALMP field types, defaults, and NULL values.

Notes:
    - No reporting-period filtering is applied in this view.
    - Unmapped intervention codes remain NULL for downstream validation.
    - No synthetic action plans or hierarchy identifiers are generated.
    - Classification and status mappings require business validation.
===============================================================================
*/


/*
  source:
  ----------------------------------------------------------
  Retrieves all intervention records and fields from S1.
  No filtering or transformation is applied at this stage.
 */

WITH source AS
(
    SELECT i.*
    FROM int.intervention_prism_s1 AS i
),


/*
  classified:
  ----------------------------------------------------------
  This stage adds two calculated columns:
    1. mapped_intervention_code
    2. valid_end_date
    
  Maps PRISM interventions to ALMP intervention codes using
  prioritized business rules based on intervention type,
  contract, service provider, and subprogram.
  Also validates intervention end dates against start dates
  and eligible PRISM statuses.
  Unmapped intervention codes and invalid end dates remain NULL.
 */

classified AS
(
    SELECT s.*,
    
            /*
            Intervention Code Mapping
            ----------------------------------------------------------
            Map PRISM interventions to ALMP codes using
            prioritized, mutually exclusive classification rules.
            Unmatched interventions receive NULL.

            111 - Job search assistance
            112 - Counselling/Case management
            113 - Unassisted services
            114 - Other-employment assistance services

            211 - Occupational skills training
            212 - Short-term training
            213 - Literacy, essential skills, language training and adult basic education
            214 - Apprenticeship
            215 - Other-skills Development
            221 - (Targeted) Wage subsidies
            222 - Job creation partnership
            223 - Self-employment assistance
            224 - (Targeted) Earnings supplements

            311 - Fee payer
            ----------------------------------------------------------
            */

           CASE
             -- Step 1. Client action plans: highest priority.
             WHEN s.intervention_type = 'ict_actionplan' THEN '112'

             -- Step 2. Specific contract overrides (OTHER categories).
             WHEN s.contract_number IN  ('CSA-25-00003502') THEN '114'
             WHEN s.contract_number IN ('CSA-25-00003659', 'CSA-25-00003660') THEN '215'

             -- Step 3. Provider override: supersedes general program mapping (OTHER categories).
             WHEN s.service_provider_name IN
                  ('Saskatoon Trades and Skills Centre Inc.', 'Regina Trades and Skills Centre Inc.') THEN '215'

             -- Step 4. General program rules, ordered by intervention code.
             -- This is reached only if none of the overrides matched.
             
             -- 111: Job Search Assistance
             WHEN s.contract_type_name = 'Employability Assistance for Persons with Disabilities'
              AND s.subprogram_type_name = 'Employability Assistance for Persons with Disabilities' THEN '111'
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram_type_name = 'Newcomer Employability Supports' THEN '111'
             WHEN s.contract_type_name = 'Workforce Development'
              AND s.subprogram_type_name IN ('CES ECB','CES TIOW') THEN '111'

             -- 112: Counselling / Case Management
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram_type_name IN ('Gateway and Settlement Supports','Settlement Advisor','Credential Recognition Grant') THEN '112'
             WHEN s.contract_type_name = 'Workforce Development'
              AND s.subprogram_type_name IN ('Career and Employment Services','CES CRG') THEN '112'

             -- 114: Other Employment Assistance Services
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram_type_name IN ('FQR Federal Projects','FQR Provincial Projects') THEN '114'
             WHEN s.contract_type_name = 'Workforce Development'
              AND s.subprogram_type_name = 'CES TVP' THEN '114'

             -- 213: Literacy / Essential Skills / Language / Adult Basic Education
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram_type_name IN ('Conversation Circles','English for Employment','Language Programs','Stage 1 and 2 English') THEN '213'

             -- 221: Targeted Wage Subsidies
             WHEN s.contract_type_name = 'Workforce Development'
              AND s.subprogram_type_name = 'Tariff Support' THEN '221'

             -- 222: Job Creation Partnerships
             WHEN s.contract_type_name = 'Workforce Development'
              AND s.subprogram_type_name = 'RPEP' THEN '222'

             -- 223: Self-Employment Assistance
             WHEN s.contract_type_name = 'Workforce Development'
              AND s.subprogram_type_name = 'Self-Employment' THEN '223'

             -- Step 5. Unmapped interventions
             ELSE NULL
                  
           END AS mapped_intervention_code,

            /*
            Intervention End Date Validation
            ----------------------------------------------------------
            Set end date only when dates are valid and the
            intervention has an eligible closure status.
            Otherwise, return NULL.
            */
           CASE
             WHEN s.intervention_type = 'ict_serviceplan'
              AND s.intervention_status_code = 802500003
              AND s.intervention_start_date IS NOT NULL
              AND s.contract_end_date >= s.intervention_start_date
             THEN s.contract_end_date
             WHEN s.intervention_end_date IS NOT NULL
              AND s.intervention_start_date IS NOT NULL
              AND s.intervention_end_date >= s.intervention_start_date
              AND ((s.intervention_type = 'ict_actionplan' AND s.intervention_status_code IN (802500001,802500002))
                OR (s.intervention_type = 'ict_serviceplan' AND s.intervention_status_code IN (802500001,802500002)))
             THEN s.intervention_end_date
             ELSE NULL
           END AS valid_end_date
    FROM source AS s
)

/*
  derived:
  ----------------------------------------------------------
  Calculates ALMP intervention title, outcome, and essential
  skills values using the classified records.
  Outcome mapping depends on a valid intervention end date.
  These fields are derived from PRISM attributes and statuses.
 */

, derived AS (
    -- Intervention Title
    SELECT c.*,
    CAST(CASE
      WHEN c.intervention_type = 'ict_actionplan' THEN 'Job Search and Career Planning'
      WHEN c.contract_type_name IS NOT NULL AND c.subprogram_type_name IS NOT NULL
        THEN CASE WHEN c.contract_type_name = c.subprogram_type_name THEN c.contract_type_name
                  ELSE c.contract_type_name + ' - ' + c.subprogram_type_name END
      ELSE NULL END AS varchar(150)) AS interventionTitle ,
    
    -- Intervention Outcome
    CAST(CASE
      WHEN c.valid_end_date IS NULL THEN NULL
      WHEN c.intervention_type = 'ict_actionplan' AND c.intervention_status_code = 802500002 THEN 1
      WHEN c.intervention_type = 'ict_actionplan' AND c.intervention_status_code = 802500001 THEN 3
      WHEN c.intervention_type = 'ict_serviceplan' AND c.intervention_status_code = 802500001 THEN 1
      WHEN c.intervention_type = 'ict_serviceplan' AND c.intervention_status_code = 802500002 THEN 3
      WHEN c.intervention_type = 'ict_serviceplan' AND c.intervention_status_code = 802500003 THEN 6
      ELSE NULL END AS int) AS interventionOutcome ,
    
    -- Intervention Essential Skills
    CAST(CASE
      WHEN c.mapped_intervention_code = '213'
       AND c.contract_type_name = 'Newcomer Settlement'
       AND c.subprogram_type_name IN ('Conversation Circles','English for Employment','Language Programs','Stage 1 and 2 English')
       THEN CASE WHEN c.intervention_status_code = 802500001 THEN 1
                 WHEN c.intervention_status_code IN (802500000,802500002,802500003) THEN 2
                 ELSE NULL END
      ELSE NULL END AS int) AS interventionEssentialSkills
    FROM classified AS c
)

/* 
  Final ALMP output: 
  ----------------------------------------------------------
  typed fields, defaults, and source metadata.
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
-- Apply the original S1 source eligibility rules only after S2 transformations.
WHERE c.is_almp_source_eligible = 1;
