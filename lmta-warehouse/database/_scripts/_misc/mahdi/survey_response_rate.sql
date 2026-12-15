USE ICT_LMTA;

SELECT
    YEAR(effective_intervention_end_date) AS [year],
    COUNT(DISTINCT intervention_guid) AS total_interventions,
    COUNT(DISTINCT CASE
        WHEN intervention_response_received_date IS NOT NULL
        THEN intervention_guid
    END) AS responded_interventions,
    ROUND(
        100.0 * COUNT(DISTINCT CASE
            WHEN intervention_response_received_date IS NOT NULL
            THEN intervention_guid
        END)
        / NULLIF(COUNT(DISTINCT intervention_guid), 0),
        2
    ) AS response_rate_pct
FROM int.action_plan_prism_def
WHERE effective_intervention_end_date IS NOT NULL
GROUP BY YEAR(effective_intervention_end_date)
ORDER BY [year];