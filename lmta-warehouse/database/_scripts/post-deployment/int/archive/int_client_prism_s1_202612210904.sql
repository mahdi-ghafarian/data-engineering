/*
    Desscription: This view has the AMPL required fields but codes
    are from PRISM
*/

CREATE OR ALTER VIEW int.client_prism_s1
AS
SELECT
    CAST('PRISM' AS varchar(50)) AS source_system,

    -- Client identification
    LEFT(c.ict_clientid, 30) AS clientID,
    LEFT(c.ict_sin, 9) AS socialInsuranceNumber,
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
  AND c.statecode = 0;