CREATE OR ALTER VIEW int.intervention_prism_s1
AS
/*
==========================================================
View: int.intervention_prism_s1
==========================================================
Purpose:
    Extract and standardize intervention records from
    the PRISM Client and Contract modules for LMTA reporting.

Sources:
    1. Client Action Plans
    2. Contract Service Plans

Processing:
    - Combine both sources into a common intervention structure.
    - Enrich records with client, contract, and reference data.
    - Preserve source dates without deriving new dates.
    - Validate client, intervention, and applicable contract data.
    - Flag source eligibility using intervention_valid.
    - Retain all records, including invalid interventions.

Output:
    Provides an inclusive PRISM intervention dataset for
    downstream filtering and transformation in S2.
==========================================================
*/


-- ==========================================================
-- CTE: choice_labels
-- ==========================================================
-- Standardize PRISM choice values and their descriptive labels.
-- Remove duplicate mappings to prevent duplicate join results.
-- ==========================================================
WITH choice_labels AS
(
    SELECT LOWER(TRIM(MODULE_NAME)) AS module_name,
           LOWER(TRIM(TABLE_NAME)) AS table_name,
           LOWER(TRIM(COLUMN_NAME)) AS column_name,
           CHOICE_VALUE AS choice_value,
           MAX(LEFT(CHOICE_NAME,500)) AS choice_name
    FROM stg.prism_choice
    GROUP BY LOWER(TRIM(MODULE_NAME)), LOWER(TRIM(TABLE_NAME)),
             LOWER(TRIM(COLUMN_NAME)), CHOICE_VALUE
),

-- ==========================================================
-- CTE: intervention_source
-- ==========================================================
-- Combine Client Action Plans and Contract Service Plans into
-- a common intervention structure.
-- Enrich records with client, contract, and reference details.
-- Flag source eligibility without excluding invalid records.
-- Preserve source dates without deriving new lifecycle dates.
-- ==========================================================
intervention_source AS
(
    -- ==========================================================
    -- Client Action Plan Interventions
    -- ==========================================================
    -- Extract interventions from the PRISM Client module.
    -- Join client information and descriptive choice labels.
    -- Standardize fields and validate source eligibility.
    -- Retain all records, including invalid interventions.
    -- ==========================================================
    SELECT CAST('ict_actionplan' AS varchar(100)) AS intervention_type,
           LEFT(TRIM(c.ict_clientid),100) AS client_id,
           c.ict_sin AS client_sin,
           CASE WHEN c.statecode=0 THEN 'Active' WHEN c.statecode=1 THEN 'Inactive' ELSE NULL END AS client_state,
           LEFT(ap.ict_name,100) AS intervention_id,
           CASE WHEN ap.statecode=0 THEN 'Active' WHEN ap.statecode=1 THEN 'Inactive' ELSE NULL END AS intervention_state,
           CAST('Career Counselling' AS varchar(500)) AS intervention_title,
           CAST(NULL AS varchar(100)) AS contract_number,
           CAST(NULL AS varchar(500)) AS contract_title,
           CAST(NULL AS varchar(100)) AS contract_guid,
           CAST(NULL AS date) AS contract_start_date,
           CAST(NULL AS date) AS contract_end_date,
           CAST(NULL AS varchar(500)) AS subprogram_type_name,
           CAST(NULL AS varchar(100)) AS contract_type_guid,
           CAST(NULL AS varchar(500)) AS contract_type_name,
           CAST(NULL AS varchar(100)) AS service_provider_guid,
           CAST(NULL AS varchar(500)) AS service_provider_name,
           CAST(NULL AS varchar(100)) AS subprogram_type_guid,
           CAST(ap.ict_actionplanstartdate AS date) AS intervention_start_date,
           CAST(ap.ict_closuredate AS date) AS intervention_end_date,
           ap.ict_actionplanstatus AS intervention_status_code,
           aps.choice_name AS intervention_status_label,
           ap.ict_responseoutcome AS intervention_response_outcome_code,
           aprs.choice_name AS intervention_response_outcome_label,
           CAST(ap.ict_responsereceiveddate AS date) AS intervention_response_received_date,
           ap.ict_closurereason AS intervention_closure_reason_code,
           apr.choice_name AS intervention_closure_reason_label,
           LEFT(ap.ict_actionplanid,100) AS intervention_guid,
           CAST(ap.createdon AS date) AS intervention_created_date,
           CAST(ap.modifiedon AS date) AS intervention_modified_date,
          
          -- Source Eligibility Validation
          -- ----------------------------------------------------------
          -- Flag interventions that meet the original source eligibility
          -- conditions, including valid client information, acceptable SIN,
          -- active client status, intervention identifier, and start date.
          -- All records are retained in S1, including those that fail validation.
          -- S2 uses this flag to exclude ineligible interventions.
           CASE WHEN NULLIF(TRIM(c.ict_clientid),'') IS NOT NULL
          AND NULLIF(TRIM(c.ict_sin),'') IS NOT NULL
          AND TRIM(c.ict_sin) NOT IN ('0', '000000000')
          AND c.statecode = 0
          AND ap.ict_actionplanid IS NOT NULL
          AND ap.ict_actionplanstartdate IS NOT NULL
          AND (ap.ict_closuredate IS NULL
              OR CAST(ap.ict_closuredate AS date) >= CAST(ap.ict_actionplanstartdate AS date)
      )
      THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS intervention_valid,
           CASE
               WHEN NULLIF(TRIM(c.ict_clientid),'') IS NULL THEN 'Missing client ID'
               WHEN NULLIF(TRIM(c.ict_sin),'') IS NULL THEN 'Missing SIN'
               WHEN TRIM(c.ict_sin) IN ('0', '000000000') THEN 'Invalid SIN'
               WHEN c.statecode IS NULL OR c.statecode <> 0 THEN 'Client is not active'
               WHEN ap.ict_actionplanid IS NULL THEN 'Missing action plan ID'
               WHEN ap.ict_actionplanstartdate IS NULL THEN 'Missing start date'
               WHEN ap.ict_closuredate IS NOT NULL AND CAST(ap.ict_closuredate AS date) < CAST(ap.ict_actionplanstartdate AS date) THEN 'Intervention end date before start date'
               ELSE NULL
           END AS intervention_error

    FROM stg.prism_clt_ict_actionplan AS ap
    LEFT JOIN stg.prism_clt_contact AS c ON c.contactid = ap.ict_client
    LEFT JOIN choice_labels AS aps
      ON aps.module_name='client' AND aps.table_name='ict_actionplan'
     AND aps.column_name='ict_actionplanstatus'
     AND aps.choice_value=ap.ict_actionplanstatus
    LEFT JOIN choice_labels AS aprs
      ON aprs.module_name='client' AND aprs.table_name='ict_actionplan'
     AND aprs.column_name='ict_responseoutcome'
     AND aprs.choice_value=ap.ict_responseoutcome
    LEFT JOIN choice_labels AS apr
      ON apr.module_name='client' AND apr.table_name='ict_actionplan'
     AND apr.column_name='ict_closurereason'
     AND apr.choice_value=ap.ict_closurereason


    UNION ALL


    -- ==========================================================
    -- Contract Service Plan Interventions
    -- ==========================================================
    -- Extract interventions from the PRISM Contract module.
    -- Join client, contract, service provider, and reference data.
    -- Standardize fields and validate client and date eligibility.
    -- Retain all records, including invalid interventions.
    -- ==========================================================
    SELECT CAST('ict_serviceplan' AS varchar(100)) AS intervention_type,
           LEFT(TRIM(c.ict_clientid),100) AS client_id,
           c.ict_sin AS client_sin,
           CASE WHEN c.statecode=0 THEN 'Active' WHEN c.statecode=1 THEN 'Inactive' ELSE NULL END AS client_state,
           LEFT(sp.ict_name,100) AS intervention_id,
           CASE WHEN sp.statecode=0 THEN 'Active' WHEN sp.statecode=1 THEN 'Inactive' ELSE NULL END AS intervention_state,
           LEFT(COALESCE(NULLIF(TRIM(ct.pcm_name),''),
                         NULLIF(TRIM(sub.ict_name),''),
                         NULLIF(TRIM(sp.ict_name),'')),500) AS intervention_title,
           LEFT(ct.pcm_contractnum,100) AS contract_number,
           LEFT(ct.pcm_name,500) AS contract_title,
           LEFT(ct.pcm_contractid,100) AS contract_guid,
           CAST(ct.ict_startdate AS date) AS contract_start_date,
           CAST(ct.ict_enddate AS date) AS contract_end_date,
           LEFT(sub.ict_name,500) AS subprogram_type_name,
           LEFT(ct.pcm_contracttypeid,100) AS contract_type_guid,
           LEFT(typ.pcm_name,500) AS contract_type_name,
           LEFT(ct.pcm_account,100) AS service_provider_guid,
           LEFT(ac.name,500) AS service_provider_name,
           LEFT(ct.ict_subprogramtype,100) AS subprogram_type_guid,
           CAST(sp.ict_startdate AS date) AS intervention_start_date,
           CAST(sp.ict_closuredate AS date) AS intervention_end_date,
           sp.ict_serviceplanstatus AS intervention_status_code,
           sps.choice_name AS intervention_status_label,
           sp.ict_responseoutcome AS intervention_response_outcome_code,
           sprs.choice_name AS intervention_response_outcome_label,
            CAST(sp.ict_responsereceiveddate AS date) AS intervention_response_received_date,
           sp.ict_closurereason AS intervention_closure_reason_code,
           spr.choice_name AS intervention_closure_reason_label,
           LEFT(sp.ict_serviceplanid,100) AS intervention_guid,
           CAST(sp.createdon AS date) AS intervention_created_date,
           CAST(sp.modifiedon AS date) AS intervention_modified_date,
          
          -- Source Eligibility Validation
          -- ----------------------------------------------------------
          -- Flag interventions that meet the original source eligibility
          -- conditions, including valid client information, acceptable SIN,
          -- active client status, intervention identifier, and start date.
          -- All records are retained in S1, including those that fail validation.
          -- S2 uses this flag to exclude ineligible interventions.
           CASE WHEN NULLIF(TRIM(c.ict_clientid),'') IS NOT NULL
          AND c.statecode = 0
          AND NULLIF(TRIM(c.ict_sin),'') IS NOT NULL
          AND TRIM(c.ict_sin) NOT IN ('0', '000000000')
          AND sp.ict_serviceplanid IS NOT NULL
          AND sp.ict_startdate IS NOT NULL
          AND ct.ict_startdate IS NOT NULL
          AND ct.ict_enddate IS NOT NULL
          AND CAST(ct.ict_enddate AS date) >= CAST(ct.ict_startdate AS date)
          AND CAST(sp.ict_startdate AS date) <= CAST(ct.ict_enddate AS date)
          AND (sp.ict_closuredate IS NULL
              OR CAST(sp.ict_closuredate AS date) >= CAST(sp.ict_startdate AS date))
          AND (sp.ict_closuredate IS NULL
              OR CAST(sp.ict_closuredate AS date) >= CAST(ct.ict_startdate AS date))
          THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS intervention_valid,
           CASE
               WHEN NULLIF(TRIM(c.ict_clientid),'') IS NULL THEN 'Missing client ID'
               WHEN NULLIF(TRIM(c.ict_sin),'') IS NULL THEN 'Missing SIN'
               WHEN TRIM(c.ict_sin) IN ('0', '000000000') THEN 'Invalid SIN'
               WHEN c.statecode IS NULL OR c.statecode <> 0 THEN 'Client is not active'
               WHEN sp.ict_serviceplanid IS NULL THEN 'Missing service plan ID'
               WHEN sp.ict_startdate IS NULL THEN 'Missing start date'
               WHEN ct.ict_startdate IS NULL THEN 'Missing contract start date'
               WHEN ct.ict_enddate IS NULL THEN 'Missing contract end date'
               WHEN CAST(ct.ict_enddate AS date) < CAST(ct.ict_startdate AS date) THEN 'Contract end date before start date'
               WHEN CAST(sp.ict_startdate AS date) > CAST(ct.ict_enddate AS date) THEN 'Intervention starts after contract ends'
               WHEN sp.ict_closuredate IS NOT NULL AND CAST(sp.ict_closuredate AS date) < CAST(sp.ict_startdate AS date) THEN 'Intervention end date before start date'
               WHEN sp.ict_closuredate IS NOT NULL AND CAST(sp.ict_closuredate AS date) < CAST(ct.ict_startdate AS date) THEN 'Intervention ends before contract starts'
               ELSE NULL
           END AS intervention_error

    FROM stg.prism_ctr_ict_serviceplan AS sp
    LEFT JOIN stg.prism_ctr_ict_client AS cc ON cc.ict_clientid=sp.ict_client
    LEFT JOIN stg.prism_clt_contact AS c ON TRIM(c.ict_clientid)=TRIM(cc.ict_clientidid)
    LEFT JOIN stg.prism_ctr_pcm_contract AS ct ON ct.pcm_contractid=sp.ict_contractid
    LEFT JOIN stg.prism_ctr_ict_subprogram AS sub ON sub.ict_subprogramid=ct.ict_subprogramtype
    LEFT JOIN stg.prism_ctr_pcm_contracttype AS typ ON typ.pcm_contracttypeid=ct.pcm_contracttypeid
    LEFT JOIN stg.prism_ctr_account AS ac ON ac.accountid=ct.pcm_account
    LEFT JOIN choice_labels AS sps
      ON sps.module_name='contract' AND sps.table_name='ict_serviceplan'
     AND sps.column_name='ict_serviceplanstatus'
     AND sps.choice_value=sp.ict_serviceplanstatus
    LEFT JOIN choice_labels AS sprs
      ON sprs.module_name='contract' AND sprs.table_name='ict_serviceplan'
     AND sprs.column_name='ict_responseoutcome'
     AND sprs.choice_value=sp.ict_responseoutcome
    LEFT JOIN choice_labels AS spr
      ON spr.module_name='contract' AND spr.table_name='ict_serviceplan'
     AND spr.column_name='ict_closurereason'
     AND spr.choice_value=sp.ict_closurereason
)

-- ==========================================================
-- Final Output: int.intervention_prism_s1
-- ==========================================================
-- Return standardized PRISM intervention records.
-- Include both valid and invalid interventions for downstream
-- filtering, transformation, and validation in S2.
-- ==========================================================
SELECT
    CAST('PRISM' AS varchar(50)) AS source_system,
    i.client_id,
    i.client_sin,
    i.client_state,
    i.intervention_type,
    i.intervention_id,
    i.intervention_guid,
    i.intervention_title,
    i.intervention_valid,
    i.intervention_error,
    i.intervention_state,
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
    i.intervention_modified_date,
    i.service_provider_guid,
    i.service_provider_name,
    i.contract_type_guid,
    i.contract_type_name,
    i.subprogram_type_guid,
    i.subprogram_type_name,
    i.contract_number,
    i.contract_guid,
    i.contract_title,
    i.contract_start_date,
    i.contract_end_date
FROM intervention_source AS i;
