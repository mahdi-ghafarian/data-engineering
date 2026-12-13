UPDATE ref.almp_code
SET
    label = 'Unspecified',
    is_active = 1
WHERE
    parent_element = 'actionPlan'
    AND element = 'actionPlanResultCode'
    AND code = '5'
    AND program_type = 'BOTH'
    AND schema_version = '1.5';