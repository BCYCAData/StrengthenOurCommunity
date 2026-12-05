import { readFileSync } from 'node:fs';
const legacy = JSON.parse(readFileSync('config/catalogues/2026-11-proposed-v1.json', 'utf8'));
const current = JSON.parse(readFileSync('config/survey-questions.json', 'utf8'));
const questions = [...legacy.questions, ...current.questions];
const fields = new Map();
for (const q of questions)
	for (const r of q.fields) {
		fields.set(
			r.field,
			r.kind === 'boolean'
				? 'boolean'
				: r.kind === 'array'
				? 'integer[]'
				: ['count', 'positive_number'].includes(r.kind) ||
				  (r.kind === 'choice' && typeof r.values[0] === 'number')
				? 'smallint'
				: 'text'
		);
	}
const roles = process.argv.includes('--reuse-roles')
	? ''
	: 'create role anon; create role authenticated; create role service_role bypassrls;';
// The production-only address lookup (private.*) predates this repository. Its
// migrations only redefine late-bound plpgsql functions, so the schemas and the
// geometry return type are enough; Supabase always provides the extensions schema.
console.log(`${roles}
create schema auth;
create schema if not exists private;
create schema if not exists extensions;
create extension if not exists postgis;
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
create table auth.users(id uuid primary key,email text,created_at timestamptz not null default now(),email_confirmed_at timestamptz,last_sign_in_at timestamptz,raw_app_meta_data jsonb default '{}',raw_user_meta_data jsonb default '{}');
create table public.profile(id uuid primary key references auth.users(id),${[...fields]
	.map(([field, type]) => `"${field}" ${type}`)
	.join(',')});`);
