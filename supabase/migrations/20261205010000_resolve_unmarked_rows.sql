-- Committee decision recorded 5 December 2026: the six unmarked spreadsheet rows
-- received neither an Emergency Starter Kit nor a backpack. This records the
-- decision only; it applies no awards, approves no baseline and enables nothing.
-- The block below is generated from config/backpack-committee-policy.json by
-- scripts/generate-backpack-catalogue.mjs.
begin;
-- BEGIN GENERATED COMMITTEE DECISIONS
update backpack.policy_review_requests r
set pending_confirmations=(
 select coalesce(jsonb_agg(value order by ord),'[]'::jsonb)
 from jsonb_array_elements(r.pending_confirmations) with ordinality as items(value,ord)
 where not '["Significance of the six unmarked spreadsheet rows."]'::jsonb @> jsonb_build_array(value)
), resolved_rollout_decisions=r.resolved_rollout_decisions || (
 select coalesce(jsonb_agg(value order by ord),'[]'::jsonb)
 from jsonb_array_elements('[{"confirmation":"Significance of the six unmarked spreadsheet rows.","resolution":"The six unmarked rows received neither an Emergency Starter Kit nor a backpack. They are not historical awards; current eligibility is assessed on the core questions like any other participant.","recorded_on":"2026-12-05"}]'::jsonb) with ordinality as items(value,ord)
 where not r.resolved_rollout_decisions @> jsonb_build_array(value)
)
from backpack.policies p where p.id=r.policy_id and p.catalogue_version='2026-11-committee-v2';
-- END GENERATED COMMITTEE DECISIONS
commit;
