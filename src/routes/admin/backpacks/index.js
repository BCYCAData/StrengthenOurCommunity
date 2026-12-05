import { supabaseServerClient } from '@supabase/auth-helpers-sveltekit';
import { env } from '$env/dynamic/private';
import { createCoordinatorPageLoader } from '$lib/server/backpack/page';
import projectAccess from '../../../../config/project-access.json';

export const GET = createCoordinatorPageLoader({
	env,
	adminEmail: projectAccess.admin_email,
	getClient: (request) => supabaseServerClient(request)
});
