-- Committee draft email wording (received 5 December 2026), lightly edited, plus an
-- optional contact line. DRAFT: the "Final sender/reply-to/BCC addresses and email
-- wording" confirmation stays pending until the committee approves this text, so
-- nothing here can send. Sending also still needs approval, a completed baseline
-- and email_enabled.
--
-- contact_line holds the committee's phone contacts. It is set by a database
-- administrator at activation, like sender/reply_to/coordinator_email, so personal
-- phone numbers never enter this public repository.
begin;
alter table backpack.policies add column contact_line text
 check (contact_line is null or (length(contact_line) between 1 and 300 and contact_line !~ '[\r\n]'));

-- Same logic as 20261115010000_backpack_email_queue.sql; only the subject and text change.
create or replace function backpack.prepare_notification_v1(p_id uuid,p_token uuid) returns jsonb
language plpgsql set search_path='' as $$
declare job backpack.notifications; pol backpack.policies; recipient text; v_payload jsonb; qualified boolean;
begin
  select * into job from backpack.notifications where id=p_id and status='processing' and claim_token=p_token for update;
  if not found then return null; end if;
  select * into pol from backpack.policies where id=job.policy_id;
  if not pol.enabled or not pol.email_enabled or pol.baseline_completed_at is null then
    update backpack.notifications set status='pending',claim_token=null,claimed_at=null,available_at=now()+interval '1 hour' where id=p_id;
    return null;
  end if;
  qualified:=backpack.household_qualifies(job.household_id,pol);
  if job.kind='incomplete' and not exists(
    select 1 from backpack.assessments trigger_assessment
    join backpack.memberships m on m.user_id=trigger_assessment.user_id and m.household_id=job.household_id and m.status='confirmed'
    cross join lateral (select result from backpack.assessments a
      where a.user_id=m.user_id and a.policy_id=pol.id order by assessed_at desc,id desc limit 1) latest
    where trigger_assessment.id=job.assessment_id and latest.result->>'outcome'='incomplete'
  ) then
    update backpack.notifications set status='suppressed',last_error='Submission no longer incomplete',claim_token=null where id=p_id;
    return null;
  end if;
  if exists(select 1 from backpack.awards where household_id=job.household_id and programme=job.programme)
    or (job.kind='complete' and not qualified) or (job.kind='incomplete' and qualified) then
    update backpack.notifications set status='suppressed',last_error='Eligibility changed',claim_token=null where id=p_id;
    return null;
  end if;
  select u.email into recipient from backpack.households h join backpack.memberships m
    on m.household_id=h.id and m.user_id=h.contact_user_id join auth.users u on u.id=m.user_id
    where h.id=job.household_id and h.status='confirmed' and m.status='confirmed'
      and u.email_confirmed_at is not null and u.raw_app_meta_data->>'tester' is null;
  if recipient is null or nullif(btrim(recipient),'') is null then
    update backpack.notifications set status='pending',last_error='Confirmed contact required',claim_token=null,claimed_at=null,available_at=now()+interval '1 hour' where id=p_id;
    return null;
  end if;
  v_payload:=jsonb_build_object('from',pol.sender,'to',jsonb_build_array(recipient),
    'bcc',jsonb_build_array(pol.coordinator_email),'reply_to',pol.reply_to,
    'subject',case when job.kind='complete'
      then 'Thank you for completing the core questions'
      else 'Strengthen Our Community: a few core questions to go' end,
    'text',case when job.kind='complete' then
      E'Congratulations, and thank you for being part of our community preparedness.\n\n'
      || E'We hope the questions have encouraged you to think further about preparing your property for an emergency. In an emergency, the information you have provided may assist our first responders.\n\n'
      || E'By being prepared, you are helping our whole community. Thank you.\n\n'
      || E'We will be in touch soon to arrange delivery of your battery spray pack.\n\n'
      || 'You can sign in at any time to review or update your answers: ' || pol.profile_url
    else
      E'Thank you for being part of our community preparedness.\n\n'
      || E'We hope the questions have encouraged you to think about preparing your property for an emergency.\n\n'
      || E'To qualify your household for a battery spray pack, please sign in and answer the questions marked "Core question" (shown in bold). Only one member of your household needs to answer them.\n\n'
      || 'Sign in: ' || pol.profile_url
      || coalesce(E'\n\n' || nullif(btrim(pol.contact_line),''),'')
    end || E'\n\nThe SOC team');
  if job.payload is not null and job.payload is distinct from v_payload then
    update backpack.notifications set status='needs_review',last_error='Payload or contact changed after first attempt',claim_token=null where id=p_id;
    return null;
  end if;
  if job.uncertain_since is not null and job.first_attempt_at < now()-interval '23 hours' then
    update backpack.notifications set status='needs_review',last_error='Uncertain delivery beyond safe retry window',claim_token=null where id=p_id;
    return null;
  end if;
  update backpack.notifications set payload=v_payload,first_attempt_at=coalesce(first_attempt_at,now()) where id=p_id;
  return v_payload;
end $$;
commit;
