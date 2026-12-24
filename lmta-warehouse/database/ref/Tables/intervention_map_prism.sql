CREATE TABLE [ref].[intervention_map_prism] (
    [intervention_map_id]     INT            NOT NULL,
    [rule_type]               VARCHAR (30)   NOT NULL,
    [priority]                INT            NOT NULL,
    [intervention_type]       VARCHAR (100)  NOT NULL,
    [contract_number]         VARCHAR (100)  NULL,
    [service_provider_name]   VARCHAR (500)  NULL,
    [service_provider_guid]   VARCHAR (100)  NULL,
    [contract_type_guid]      VARCHAR (100)  NULL,
    [contract_type_name]      VARCHAR (500)  NULL,
    [subprogram_type_guid]    VARCHAR (100)  NULL,
    [subprogram_type_name]    VARCHAR (500)  NULL,
    [almp_intervention_code]  VARCHAR (3)    NOT NULL,
    [almp_intervention_label] VARCHAR (500)  NULL,
    [is_essential_skills]     BIT            NOT NULL,
    [is_active]               BIT            NOT NULL,
    [effective_from]          DATE           NULL,
    [effective_to]            DATE           NULL,
    [mapping_note]            VARCHAR (1000) NULL
);
GO

