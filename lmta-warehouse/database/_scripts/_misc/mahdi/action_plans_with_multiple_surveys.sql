SELECT
    ap.ict_actionplanid,
    ap.ict_name AS action_plan_name,
    COUNT(DISTINCT sr.activityid) AS survey_response_count
FROM dbo.ict_actionplan AS ap
INNER JOIN dbo.msfp_surveyresponse AS sr
    ON sr.regardingobjectid = ap.ict_actionplanid
GROUP BY
    ap.ict_actionplanid,
    ap.ict_name
HAVING COUNT(DISTINCT sr.activityid) > 1
ORDER BY survey_response_count DESC;