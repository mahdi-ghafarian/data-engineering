CREATE OR ALTER VIEW int.intervention_prism_s2
AS
/* ALMP-aligned PRISM intervention projection based on int.intervention_prism_s1.
   No reporting-period filter: submission selection applies the as-of cutoff.
   No synthetic parent action plans or technical hierarchy IDs.
   Contract type and provider names are already resolved in S1; no duplicate joins.
   GUID fields use _guid and sit next to their corresponding text fields.
   Unmapped intervention codes remain NULL and must fail submission validation.
   Status mappings and program classifications are inherited from Steph's
   historical extracts and require business approval before release.
*/
WITH source_rows AS
(
    SELECT i.*
    FROM int.intervention_prism_s1 AS i
),

/*
===========================================================
LMTA INTERVENTION CODES
Schema Version: 1.5
===========================================================
111 - Job search assistance
112 - Counselling/Case management
113 - Unassisted services
114 - Other-employment assistance services

211 - Occupational skills training
212 - Short-term training
213 - Literacy, essential skills, language training 
      and adult basic education
214 - Apprenticeship
215 - Other-skills Development
221 - (Targeted) Wage subsidies
222 - Job creation partnership
223 - Self-employment assistance
224 - (Targeted) Earnings supplements

311 - Fee payer
===========================================================
*/

classified AS
(
    SELECT s.*,
           CASE
             WHEN s.intervention_type = 'ict_actionplan' THEN '112'
             WHEN s.contract_number = 'CSA-25-00003502' THEN '114'
             WHEN s.contract_number IN ('CSA-25-00003659', 'CSA-25-00003660') THEN '215'
             WHEN s.service_provider_name IN
                  ('Saskatoon Trades and Skills Centre Inc.', 'Regina Trades and Skills Centre Inc.') THEN '215'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram_name = 'Tariff Support' THEN '221'
             WHEN s.contract_type_name = 'Employability Assistance for Persons with Disabilities'
              AND s.subprogram_name = 'Employability Assistance for Persons with Disabilities' THEN '111'
             WHEN s.contract_type_name = 'Newcomer Settlement' AND s.subprogram_name = 'Newcomer Employability Supports' THEN '111'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram_name IN ('CES ECB','CES TIOW') THEN '111'
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram_name IN ('Conversation Circles','English for Employment','Language Programs','Stage 1 and 2 English') THEN '213'
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram_name IN ('FQR Federal Projects','FQR Provincial Projects') THEN '114'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram_name = 'CES TVP' THEN '114'
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram_name IN ('Gateway and Settlement Supports','Settlement Advisor') THEN '112'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram_name = 'Career and Employment Services' THEN '112'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram_name = 'RPEP' THEN '222'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram_name = 'Self-Employment' THEN '223'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram_name = 'CES CRG' THEN '112'
             WHEN s.contract_type_name = 'Newcomer Settlement' AND s.subprogram_name = 'Credential Recognition Grant' THEN '112'
             ELSE NULL
           END AS mapped_intervention_code,
           CASE
             WHEN s.intervention_end_date IS NOT NULL
              AND s.intervention_start_date IS NOT NULL
              AND s.intervention_end_date >= s.intervention_start_date
              AND ((s.intervention_type = 'ict_actionplan' AND s.intervention_status_code IN (802500001,802500002))
                OR (s.intervention_type = 'ict_serviceplan' AND s.intervention_status_code IN (802500001,802500002,802500003)))
             THEN s.intervention_end_date
             ELSE NULL
           END AS valid_end_date
    FROM source_rows AS s
)
SELECT
    CAST(c.source_system AS varchar(50)) AS source_system,
    c.client_id,
    c.intervention_type,
    c.intervention_id AS source_intervention_id,
    c.intervention_guid,
    LEFT(c.intervention_id,30) AS interventionID,
    CAST(c.mapped_intervention_code AS varchar(3)) AS interventionCode,
    CAST(CASE
      WHEN c.intervention_type = 'ict_actionplan' THEN 'Job Search and Career Planning'
      WHEN c.contract_type_name IS NOT NULL AND c.subprogram_name IS NOT NULL
        THEN CASE WHEN c.contract_type_name = c.subprogram_name THEN c.contract_type_name
                  ELSE c.contract_type_name + ' - ' + c.subprogram_name END
      ELSE NULL END AS varchar(150)) AS interventionTitle,
    CAST(c.intervention_start_date AS date) AS interventionStartDate,
    CAST(c.valid_end_date AS date) AS interventionEndDate,
    CAST(CASE
      WHEN c.valid_end_date IS NULL THEN NULL
      WHEN c.intervention_type = 'ict_actionplan' AND c.intervention_status_code = 802500002 THEN 1
      WHEN c.intervention_type = 'ict_actionplan' AND c.intervention_status_code = 802500001 THEN 3
      WHEN c.intervention_type = 'ict_serviceplan' AND c.intervention_status_code = 802500001 THEN 1
      WHEN c.intervention_type = 'ict_serviceplan' AND c.intervention_status_code = 802500002 THEN 3
      WHEN c.intervention_type = 'ict_serviceplan' AND c.intervention_status_code = 802500003 THEN 6
      ELSE NULL END AS int) AS interventionOutcome,
    CAST(NULL AS decimal(18,2)) AS interventionCost,
    CAST(NULL AS int) AS interventionCostCategory,
    CAST(NULL AS varchar(150)) AS interventionCostCategoryComment,
    CAST(NULL AS varchar(5)) AS interventionRelatedNOC,
    CAST(NULL AS varchar(4)) AS interventionRelatedNOCVersion,
    CAST(2 AS int) AS interventionLanguageOfService,
    CAST(CASE
      WHEN c.mapped_intervention_code = '213'
       AND c.contract_type_name = 'Newcomer Settlement'
       AND c.subprogram_name IN ('Conversation Circles','English for Employment','Language Programs','Stage 1 and 2 English')
       THEN CASE WHEN c.intervention_status_code = 802500001 THEN 1
                 WHEN c.intervention_status_code IN (802500000,802500002,802500003) THEN 2
                 ELSE NULL END
      ELSE NULL END AS int) AS interventionEssentialSkills,
    CAST(8 AS int) AS interventionCredential,
    CAST(NULL AS varchar(100)) AS sysComment,
    c.contract_number,
    c.contract_title,
    c.contract_type_guid,
    c.contract_type_name,
    c.service_provider_guid,
    c.service_provider_name,
    c.subprogram_guid,
    c.subprogram_name,
    c.intervention_status_code,
    c.intervention_status_label,
    c.intervention_closure_reason_code,
    c.intervention_closure_reason_label,
    c.intervention_response_outcome_code,
    c.intervention_response_outcome_label,
    c.intervention_response_received_date,
    c.intervention_created_date,
    c.intervention_modified_date
FROM classified AS c;
