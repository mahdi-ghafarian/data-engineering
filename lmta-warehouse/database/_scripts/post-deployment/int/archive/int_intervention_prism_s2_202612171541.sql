CREATE OR ALTER VIEW int.intervention_prism_s2
AS
/* ALMP-aligned PRISM intervention projection based on int.intervention_prism_s1.
   No reporting-period filter: submission selection applies the as-of cutoff.
   No synthetic parent action plans or technical hierarchy IDs.
   Unmapped intervention codes remain NULL and must fail submission validation.
   Status mappings and program classifications are inherited from Steph's
   historical extracts and require business approval before release.
*/
WITH source_rows AS
(
    SELECT i.*,
           NULLIF(TRIM(typ.pcm_name), '') AS contract_type_name,
           NULLIF(TRIM(ac.name), '') AS service_provider_name
    FROM int.intervention_prism_s1 AS i
    LEFT JOIN stg.prism_ctr_pcm_contracttype AS typ
      ON typ.pcm_contracttypeid = i.contract_type_id
     AND i.intervention_type = 'ict_serviceplan'
    LEFT JOIN stg.prism_ctr_account AS ac
      ON ac.accountid = i.service_provider_id
     AND i.intervention_type = 'ict_serviceplan'
),
classified AS
(
    SELECT s.*,
           CASE
             WHEN s.intervention_type = 'ict_actionplan' THEN '112'
             WHEN s.contract_number IN ('CSA-25-00003659', 'CSA-25-00003660') THEN '215'
             WHEN s.contract_number = 'CSA-25-00003502' THEN '114'
             WHEN s.service_provider_name IN
                  ('Saskatoon Trades and Skills Centre Inc.', 'Regina Trades and Skills Centre Inc.') THEN '215'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram = 'Tariff Support' THEN '221'
             WHEN s.contract_type_name = 'Employability Assistance for Persons with Disabilities'
              AND s.subprogram = 'Employability Assistance for Persons with Disabilities' THEN '111'
             WHEN s.contract_type_name = 'Newcomer Settlement' AND s.subprogram = 'Newcomer Employability Supports' THEN '111'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram IN ('CES ECB','CES TIOW') THEN '111'
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram IN ('Conversation Circles','English for Employment','Language Programs','Stage 1 and 2 English') THEN '213'
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram IN ('FQR Federal Projects','FQR Provincial Projects') THEN '114'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram = 'CES TVP' THEN '114'
             WHEN s.contract_type_name = 'Newcomer Settlement'
              AND s.subprogram IN ('Gateway and Settlement Supports','Settlement Advisor') THEN '112'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram = 'Career and Employment Services' THEN '112'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram = 'RPEP' THEN '222'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram = 'Self-Employment' THEN '223'
             WHEN s.contract_type_name = 'Workforce Development' AND s.subprogram = 'CES CRG' THEN '112'
             WHEN s.contract_type_name = 'Newcomer Settlement' AND s.subprogram = 'Credential Recognition Grant' THEN '112'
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
    c.intervention_guid,
    c.intervention_id AS source_intervention_id,
    CAST(CASE
      WHEN c.intervention_type = 'ict_actionplan'
       AND c.intervention_id LIKE 'ICT-ACP-[0-9][0-9][0-9][0-9][0-9][0-9]'
       AND LEN(c.intervention_id) = 14
        THEN '12307890' + RIGHT(c.intervention_id,6)
      WHEN c.intervention_type = 'ict_serviceplan'
       AND c.intervention_id LIKE 'ICT-CSP-[0-9][0-9][0-9][0-9][0-9][0-9]'
       AND LEN(c.intervention_id) = 14
        THEN '12309870' + RIGHT(c.intervention_id,6)
      ELSE NULL END AS varchar(30)) AS interventionID,
    CAST(c.mapped_intervention_code AS varchar(3)) AS interventionCode,
    CAST(CASE
      WHEN c.intervention_type = 'ict_actionplan' THEN 'Job Search and Career Planning'
      WHEN c.contract_type_name IS NOT NULL AND c.subprogram IS NOT NULL
        THEN CASE WHEN c.contract_type_name = c.subprogram THEN c.contract_type_name
                  ELSE c.contract_type_name + ' - ' + c.subprogram END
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
       AND c.subprogram IN ('Conversation Circles','English for Employment','Language Programs','Stage 1 and 2 English')
       THEN CASE WHEN c.intervention_status_code = 802500001 THEN 1
                 WHEN c.intervention_status_code IN (802500000,802500002,802500003) THEN 2
                 ELSE NULL END
      ELSE NULL END AS int) AS interventionEssentialSkills,
    CAST(8 AS int) AS interventionCredential,
    CAST(NULL AS varchar(100)) AS sysComment,
    c.contract_number,
    c.contract,
    c.subprogram,
    c.contract_type_id,
    c.contract_type_name,
    c.service_provider_id,
    c.service_provider_name,
    c.subprogram_id,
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
