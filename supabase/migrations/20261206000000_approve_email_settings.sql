-- Committee decision recorded 6 December 2026: the email wording in
-- 20261205020000_committee_email_wording.sql is approved, Helen and Christine agreed
-- to their phone numbers appearing in the incomplete-survey email, and the sender,
-- reply-to and BCC are confirmed. This clears the last confirmation entry only.
-- The contact values themselves are set on backpack.policies by a database
-- administrator at activation (phone numbers never enter this public repository).
-- Nothing here approves the policy, completes a baseline or enables sending.
-- The block below is generated from config/backpack-committee-policy.json by
-- scripts/generate-backpack-catalogue.mjs.
begin;
-- BEGIN GENERATED COMMITTEE DECISIONS
update backpack.policy_review_requests r
set pending_confirmations=(
 select coalesce(jsonb_agg(value order by ord),'[]'::jsonb)
 from jsonb_array_elements(r.pending_confirmations) with ordinality as items(value,ord)
 where not '["Final sender/reply-to/BCC addresses and email wording."]'::jsonb @> jsonb_build_array(value)
), resolved_rollout_decisions=r.resolved_rollout_decisions || (
 select coalesce(jsonb_agg(value order by ord),'[]'::jsonb)
 from jsonb_array_elements('[{"confirmation":"Final sender/reply-to/BCC addresses and email wording.","resolution":"Committee approved the email wording in 20261205020000_committee_email_wording.sql and agreed to the coordinators'' phone contacts in the incomplete-survey email. Sender team@strengthenourcommunity.au (Resend, already verified for Supabase Auth); reply-to and BCC the committee''s SOC Gmail address. Contact values are set on the policy at activation.","recorded_on":"2026-12-06"}]'::jsonb) with ordinality as items(value,ord)
 where not r.resolved_rollout_decisions @> jsonb_build_array(value)
)
from backpack.policies p where p.id=r.policy_id and p.catalogue_version='2026-11-committee-v2';
-- END GENERATED COMMITTEE DECISIONS
commit;
