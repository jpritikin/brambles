CREATE VIEW soundbath_unblinded AS
SELECT
  s.*,
  p.cohort,
  CASE
    WHEN s.session = 1 THEN sch.first_substance
    WHEN sch.first_substance = 'psi' THEN 'pm'
    ELSE 'psi'
  END AS substance
FROM soundbath s
JOIN participants p ON p.id = s.participant_id
JOIN schedule sch ON sch.participant_id = s.participant_id
WHERE s.participant_id NOT IN (SELECT participant_id FROM final WHERE optOut = 1);
