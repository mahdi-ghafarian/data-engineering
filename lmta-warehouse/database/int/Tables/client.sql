CREATE TABLE [int].[client]
(
    -- Technical identifier
    client_id BIGINT NOT NULL,

    -- Source identification
    source_system VARCHAR(50) NOT NULL,

    -- Client identifiers
    clientID VARCHAR(30) NULL,
    socialInsuranceNumber VARCHAR(9) NULL,

    -- Personal information
    lastName VARCHAR(100) NULL,
    firstName VARCHAR(100) NULL,
    dateOfBirth DATE NULL,
    emailAddress VARCHAR(254) NULL,

    -- Demographic information
    gender INT NULL,
    maritalStatus INT NULL,
    numberOfDependantChildren INT NULL,
    languageSpoken INT NULL,
    disability INT NULL,
    indigenousIdentity INT NULL,
    immigrant INT NULL,
    immigrationYear VARCHAR(4) NULL,
    visibleMinority INT NULL,

    -- Address information
    streetAddress VARCHAR(150) NULL,
    municipality VARCHAR(100) NULL,
    province INT NULL,
    postalZIPCode VARCHAR(10) NULL,

    -- Contact information
    contactPhoneNumber VARCHAR(30) NULL,

    -- Comments
    addressSysComment VARCHAR(100) NULL,
    sysComment VARCHAR(100) NULL
);