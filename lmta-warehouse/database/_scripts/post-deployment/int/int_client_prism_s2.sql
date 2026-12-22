/*
    View: int.client_prism_s2

    Purpose:
        Transform selected PRISM client records into ALMP-aligned data.

    Responsibilities:
        - Read validated client records from S1.
        - Map PRISM codes to ALMP codes using ref.attribute_map.
        - Preserve client identifiers and other prepared fields.
        - Apply ALMP XSD output length limits for downstream reporting.

    Note:
        This view does not apply additional client selection criteria.
        All record eligibility and SIN validation are handled in S1.
        Code mappings should not introduce duplicate client records.
        Length limits alone do not guarantee full XSD validity.
*/
CREATE OR ALTER VIEW int.client_prism_s2
AS
SELECT c.source_system,
       LEFT(c.clientID, 30) AS clientID,
       c.socialInsuranceNumber,
       LEFT(c.lastName, 100) AS lastName,
       LEFT(c.firstName, 100) AS firstName,
       c.dateOfBirth,
       LEFT(c.emailAddress, 254) AS emailAddress,
       gender.almp_code AS gender,
       marital.almp_code AS maritalStatus,
       c.numberOfDependantChildren,
       language.almp_code AS languageSpoken,
       disability.almp_code AS disability,
       indigenous.almp_code AS indigenousIdentity,
       immigrant.almp_code AS immigrant,
       LEFT(c.immigrationYear, 4) AS immigrationYear,
       minority.almp_code AS visibleMinority,
       LEFT(c.streetAddress, 150) AS streetAddress,
       LEFT(c.municipality, 100) AS municipality,
       province.almp_code AS province,
       LEFT(c.postalZIPCode, 20) AS postalZIPCode,
       LEFT(c.contactPhoneNumber, 30) AS contactPhoneNumber,
       LEFT(c.addressSysComment, 100) AS addressSysComment,
       LEFT(c.sysComment, 100) AS sysComment
FROM   int.client_prism_s1 AS c
       LEFT OUTER JOIN
       ref.attribute_map AS gender
       ON gender.source_system = 'PRISM'
          AND gender.source_table = 'contact'
          AND gender.source_column = 'gendercode'
          AND gender.source_code = c.gender_code
          AND gender.almp_element = 'gender'
          AND gender.is_active = 1
       LEFT OUTER JOIN
       ref.attribute_map AS marital
       ON marital.source_system = 'PRISM'
          AND marital.source_table = 'contact'
          AND marital.source_column = 'familystatuscode'
          AND marital.source_code = c.maritalStatus_code
          AND marital.almp_element = 'maritalStatus'
          AND marital.is_active = 1
       LEFT OUTER JOIN
       ref.attribute_map AS language
       ON language.source_system = 'PRISM'
          AND language.source_table = 'contact'
          AND language.source_column = 'ict_languageofservices'
          AND language.source_code = c.languageSpoken_code
          AND language.almp_element = 'languageSpoken'
          AND language.is_active = 1
       LEFT OUTER JOIN
       ref.attribute_map AS disability
       ON disability.source_system = 'PRISM'
          AND disability.source_table = 'contact'
          AND disability.source_column = 'ict_disability'
          AND disability.source_code = c.disability_code
          AND disability.almp_element = 'disability'
          AND disability.is_active = 1
       LEFT OUTER JOIN
       ref.attribute_map AS indigenous
       ON indigenous.source_system = 'PRISM'
          AND indigenous.source_table = 'contact'
          AND indigenous.source_column = 'ict_indigenousidentity'
          AND indigenous.source_code = c.indigenousIdentity_code
          AND indigenous.almp_element = 'indigenousIdentity'
          AND indigenous.is_active = 1
       LEFT OUTER JOIN
       ref.attribute_map AS immigrant
       ON immigrant.source_system = 'PRISM'
          AND immigrant.source_table = 'contact'
          AND immigrant.source_column = 'ict_citizenshipimmigrationstatus'
          AND immigrant.source_code = c.immigrant_code
          AND immigrant.almp_element = 'immigrant'
          AND immigrant.is_active = 1
       LEFT OUTER JOIN
       ref.attribute_map AS minority
       ON minority.source_system = 'PRISM'
          AND minority.source_table = 'contact'
          AND minority.source_column = 'ict_visibleminority'
          AND minority.source_code = c.visibleMinority_code
          AND minority.almp_element = 'visibleMinority'
          AND minority.is_active = 1
       LEFT OUTER JOIN
       ref.attribute_map AS province
       ON province.source_system = 'PRISM'
          AND province.source_table = 'contact'
          AND province.source_column = 'address1_stateorprovince'
          AND province.source_label = c.province
          AND province.almp_element = 'province'
          AND province.is_active = 1;