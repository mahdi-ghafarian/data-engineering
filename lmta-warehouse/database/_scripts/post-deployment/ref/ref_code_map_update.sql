UPDATE ref.code_map
SET
    almp_code = '3',
    almp_label = 'Self-employed'
WHERE
    source_system = 'PRISM'
    AND source_table = 'ict_actionplan'
    AND source_column = 'ict_responseoutcome'
    AND source_code = '802500002'
    AND almp_element = 'actionPlanResultCode'
    AND almp_schema_version = '1.5';