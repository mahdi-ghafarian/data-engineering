CREATE TABLE [ref].[client_map_prism] (
    [source_system]       VARCHAR (50)  NOT NULL,
    [source_table]        VARCHAR (100) NULL,
    [source_column]       VARCHAR (100) NOT NULL,
    [source_label]        VARCHAR (200) NOT NULL,
    [source_code]         VARCHAR (20)  NULL,
    [almp_element]        VARCHAR (100) NOT NULL,
    [almp_label]          VARCHAR (200) NOT NULL,
    [almp_code]           VARCHAR (20)  NOT NULL,
    [almp_program_type]   VARCHAR (10)  NULL,
    [almp_schema_version] VARCHAR (10)  NOT NULL,
    [effective_from]      DATE          NOT NULL,
    [effective_to]        DATE          NULL,
    [is_active]           BIT           NULL
);