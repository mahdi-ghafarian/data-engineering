SELECT
    -- ct.pcm_contracttypeid,
    ct.pcm_name AS contract_type,
    -- sp.ict_subprogramid,
    sp.ict_name AS subprogram_name
FROM stg.prism_ctr_pcm_contracttype AS ct
INNER JOIN stg.prism_ctr_ict_subprogram AS sp
    ON ct.pcm_contracttypeid = sp.ict_contracttypeid
ORDER BY
    ct.pcm_name,
    sp.ict_name;
