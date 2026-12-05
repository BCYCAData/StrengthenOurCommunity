// The legacy Auth helper caches its public project settings. Initialise them for
// cold API requests too, before session handling (without relying on layout SSR).
import '$lib/dbClient';
import { handleAuth } from '@supabase/auth-helpers-sveltekit';
import { sequence } from '@sveltejs/kit/hooks';
import { createProjectAccessGuard } from '$lib/server/projectAccess';
import { projectAccessClient } from '$lib/server/projectAccessClient';
import projectAccess from '../config/project-access.json';
import { createProjectRoleGuard } from '$lib/server/projectRoles';
import { prerendering } from '$app/env';

export const handle = sequence(
	...handleAuth({
		logout: { returnTo: '/auth/signin' }
	}),
	createProjectAccessGuard({
		getClient: projectAccessClient,
		adminEmail: projectAccess.admin_email
	}),
	createProjectRoleGuard({ getClient: projectAccessClient, isPrerendering: () => prerendering })
);

export const getSession = async (event) => {
	const { user, accessToken, error } = event.locals;
	return {
		user,
		accessToken,
		projectRoles: event.locals.projectRoles || {
			administrator: false,
			backpack_coordinator: false
		},
		error
	};
};
