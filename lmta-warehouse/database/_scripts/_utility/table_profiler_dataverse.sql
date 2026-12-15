/*
===============================================================================
DATAVERSE DISTINCT VALUES QUERY GENERATOR
===============================================================================

PARAMETERS

@TableName:
 Required Dataverse table logical name.

@ColumnName:
 NULL = all columns
 column name = only that column

OUTPUT OF GENERATED QUERY

 column_name
 distinct_value
 value_count

EXAMPLE OUTPUT

 column_name       distinct_value    value_count
 ----------------  ----------------  -----------
 ict_noccode       10010             15
 ict_noccode       10011             8
 ict_noccode       NULL              3
 ict_name          Accountant        12
 ict_name          Engineer          7

===============================================================================
*/

DECLARE @TableName varchar(128) = 'ict_occupation';
DECLARE @ColumnName varchar(128) = NULL;

/*
Example for one column:

DECLARE @TableName varchar(128) = 'ict_occupation';
DECLARE @ColumnName varchar(128) = 'ict_noccode';
*/

SELECT
    STRING_AGG(

        CAST(

            'SELECT '

            /* ===============================================================
               COLUMN NAME
               =============================================================== */

            + ''''
            + REPLACE(c.name, '''', '''''')
            + ''' AS column_name, '

            /* ===============================================================
               DISTINCT VALUE
               =============================================================== */

            + 'CAST(['
            + REPLACE(c.name, ']', ']]')
            + '] AS nvarchar(4000)) AS distinct_value, '

            /* ===============================================================
               VALUE COUNT
               =============================================================== */

            + 'COUNT(*) AS value_count '

            /* ===============================================================
               TABLE
               =============================================================== */

            + 'FROM dbo.['
            + REPLACE(@TableName, ']', ']]')
            + '] '

            /* ===============================================================
               GROUP BY ORIGINAL COLUMN
               =============================================================== */

            + 'GROUP BY ['
            + REPLACE(c.name, ']', ']]')
            + ']'

            AS varchar(max)
        ),

        ' UNION ALL '

    ) AS distinct_values_query

/* ===========================================================================
   DATAVERSE METADATA
   =========================================================================== */

FROM sys.columns AS c

INNER JOIN sys.tables AS t
    ON c.object_id = t.object_id

WHERE t.name = @TableName

/* ===========================================================================
   OPTIONAL COLUMN FILTER
   =========================================================================== */

AND
(
    @ColumnName IS NULL
    OR c.name = @ColumnName
);