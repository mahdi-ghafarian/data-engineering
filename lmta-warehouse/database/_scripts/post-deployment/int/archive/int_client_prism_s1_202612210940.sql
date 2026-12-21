/*
    View: int.client_prism_s1

    Description:
        This view has the ALMP required fields, but codes are from PRISM.
        All client selection criteria are applied here.

    Purpose:
        Extract and prepare PRISM client records for ALMP reporting.

    Responsibilities:
        - Select eligible, active PRISM clients.
        - Exclude records with missing client IDs.
        - Validate SIN format and Luhn checksum.
        - Exclude records with missing or invalid SINs.
        - Extract and format client information.
        - Preserve PRISM codes and their descriptive labels.

    Note:
        All client record selection criteria are applied in this view.
        ALMP code mappings are handled in S2.
*/

CREATE OR ALTER VIEW int.client_prism_s1
AS
SELECT
    CAST('PRISM' AS varchar(50)) AS source_system,

    -- Client identification
    LEFT(c.ict_clientid, 30) AS clientID,
    sin_check.sin AS socialInsuranceNumber,
    LEFT(c.lastname, 100) AS lastName,
    LEFT(c.firstname, 100) AS firstName,
    CAST(c.ict_dateofbirth AS date) AS dateOfBirth,
    LEFT(c.emailaddress1, 254) AS emailAddress,

    -- Gender
    c.gendercode AS gender_code,
    gender.CHOICE_NAME AS gender_label,

    -- Marital status
    c.familystatuscode AS maritalStatus_code,
    marital.CHOICE_NAME AS maritalStatus_label,

    -- Dependants
    c.numberofchildren AS numberOfDependantChildren,

    -- Language
    c.ict_languageofservices AS languageSpoken_code,
    language.CHOICE_NAME AS languageSpoken_label,

    -- Disability
    c.ict_disability AS disability_code,
    disability.CHOICE_NAME AS disability_label,

    -- Indigenous identity
    c.ict_indigenousidentity AS indigenousIdentity_code,
    indigenous.CHOICE_NAME AS indigenousIdentity_label,

    -- Immigration
    c.ict_citizenshipimmigrationstatus AS immigrant_code,
    immigrant.CHOICE_NAME AS immigrant_label,

    LEFT(c.ict_yearofpermanentresidency, 4) AS immigrationYear,

    -- Visible minority
    c.ict_visibleminority AS visibleMinority_code,
    minority.CHOICE_NAME AS visibleMinority_label,

    -- Address
    LEFT(c.address1_line1, 150) AS streetAddress,
    LEFT(c.address1_city, 100) AS municipality,
    LEFT(c.address1_stateorprovince, 100) AS province,
    LEFT(c.address1_postalcode, 10) AS postalZIPCode,

    -- Contact information
    LEFT(
        COALESCE(
            NULLIF(TRIM(c.mobilephone), ''),
            NULLIF(TRIM(c.telephone2), ''),
            NULLIF(TRIM(c.telephone1), '')
        ),
        30
    ) AS contactPhoneNumber,

    CAST(NULL AS varchar(100)) AS addressSysComment,
    CAST(NULL AS varchar(100)) AS sysComment

FROM stg.prism_clt_contact AS c
CROSS APPLY (VALUES (TRIM(c.ict_sin))) AS sin_check(sin)
CROSS APPLY (
    SELECT SUM(
        CASE WHEN digits.position % 2 = 0
             THEN (digits.digit * 2) / 10 + (digits.digit * 2) % 10
             ELSE digits.digit
        END
    ) AS checksum
    FROM (VALUES
        (1, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 1, 1))),
        (2, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 2, 1))),
        (3, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 3, 1))),
        (4, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 4, 1))),
        (5, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 5, 1))),
        (6, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 6, 1))),
        (7, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 7, 1))),
        (8, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 8, 1))),
        (9, TRY_CONVERT(int, SUBSTRING(sin_check.sin, 9, 1)))
    ) AS digits(position, digit)
) AS sin_validation


-- Gender
LEFT JOIN stg.prism_choice AS gender
    ON gender.MODULE_NAME = 'client'
    AND gender.TABLE_NAME = 'contact'
    AND gender.COLUMN_NAME = 'gendercode'
    AND gender.CHOICE_VALUE = c.gendercode

-- Marital status
LEFT JOIN stg.prism_choice AS marital
    ON marital.MODULE_NAME = 'client'
    AND marital.TABLE_NAME = 'contact'
    AND marital.COLUMN_NAME = 'familystatuscode'
    AND marital.CHOICE_VALUE = c.familystatuscode

-- Language
LEFT JOIN stg.prism_choice AS language
    ON language.MODULE_NAME = 'client'
    AND language.TABLE_NAME = 'contact'
    AND language.COLUMN_NAME = 'ict_languageofservices'
    AND language.CHOICE_VALUE = c.ict_languageofservices

-- Disability
LEFT JOIN stg.prism_choice AS disability
    ON disability.MODULE_NAME = 'client'
    AND disability.TABLE_NAME = 'contact'
    AND disability.COLUMN_NAME = 'ict_disability'
    AND disability.CHOICE_VALUE = c.ict_disability

-- Indigenous identity
LEFT JOIN stg.prism_choice AS indigenous
    ON indigenous.MODULE_NAME = 'client'
    AND indigenous.TABLE_NAME = 'contact'
    AND indigenous.COLUMN_NAME = 'ict_indigenousidentity'
    AND indigenous.CHOICE_VALUE = c.ict_indigenousidentity

-- Immigration status
LEFT JOIN stg.prism_choice AS immigrant
    ON immigrant.MODULE_NAME = 'client'
    AND immigrant.TABLE_NAME = 'contact'
    AND immigrant.COLUMN_NAME = 'ict_citizenshipimmigrationstatus'
    AND immigrant.CHOICE_VALUE = c.ict_citizenshipimmigrationstatus

-- Visible minority
LEFT JOIN stg.prism_choice AS minority
    ON minority.MODULE_NAME = 'client'
    AND minority.TABLE_NAME = 'contact'
    AND minority.COLUMN_NAME = 'ict_visibleminority'
    AND minority.CHOICE_VALUE = c.ict_visibleminority

WHERE c.ict_clientid IS NOT NULL
  AND c.statecode = 0
  -- Require a populated, nine-digit SIN with a valid Luhn check digit.
  AND sin_check.sin IS NOT NULL
  AND LEN(sin_check.sin) = 9
  AND sin_check.sin COLLATE Latin1_General_BIN2 NOT LIKE '%[^0-9]%'
  AND sin_check.sin <> '000000000'
  AND sin_validation.checksum % 10 = 0;