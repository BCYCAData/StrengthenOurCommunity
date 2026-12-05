const deniedRoles = () => ({ administrator: false, backpack_coordinator: false });

export async function readProjectRoles(client) {
	// The RPC accepts no user ID and resolves the caller from the signed JWT.
	const { data, error } = await client.rpc('project_roles');
	if (
		error ||
		!data ||
		typeof data.administrator !== 'boolean' ||
		typeof data.backpack_coordinator !== 'boolean'
	)
		throw new Error('Project roles unavailable');
	return {
		administrator: data.administrator,
		backpack_coordinator: data.administrator && data.backpack_coordinator
	};
}

export function createProjectRoleGuard({ getClient, isPrerendering = () => false }) {
	return async ({ event, resolve }) => {
		event.locals.projectRoles = deniedRoles();
		event.locals.projectRolesAvailable = true;
		// Let SvelteKit skip non-prerendered routes. Returning a sign-in redirect here
		// would bake a permanent redirect into the production hosting configuration.
		if (isPrerendering()) return resolve(event);
		const path = event.url.pathname;
		const coordinatorPage = path === '/admin/backpacks' || path.startsWith('/admin/backpacks/');
		const coordinatorAPI = path === '/api/backpack/admin';
		const adminPage = path === '/admin' || path.startsWith('/admin/');
		const protectedRoute = adminPage || coordinatorAPI;
		const headers = { 'Cache-Control': 'private, no-store' };
		if (!event.locals.user?.id) {
			if (coordinatorAPI)
				return new Response(JSON.stringify({ error: 'Sign in required' }), {
					status: 401,
					headers: { ...headers, 'Content-Type': 'application/json' }
				});
			if (adminPage)
				return new Response(null, {
					status: 303,
					headers: { ...headers, Location: '/auth/signin' }
				});
			return resolve(event);
		}
		try {
			event.locals.projectRoles = await readProjectRoles(getClient(event.locals.accessToken));
		} catch {
			// Ordinary participant pages remain usable; privileged access fails closed.
			event.locals.projectRolesAvailable = false;
		}
		if (protectedRoute) {
			let status, error;
			if (!event.locals.projectRolesAvailable) {
				status = 503;
				error = 'We could not check administrator access. Please try again.';
			} else if (
				!(coordinatorPage || coordinatorAPI
					? event.locals.projectRoles.backpack_coordinator
					: event.locals.projectRoles.administrator)
			) {
				status = 403;
				error =
					coordinatorPage || coordinatorAPI
						? 'Backpack coordinator access required'
						: 'Administrator access required';
			}
			if (status)
				return new Response(coordinatorAPI ? JSON.stringify({ error }) : error, {
					status,
					headers: {
						...headers,
						'Content-Type': coordinatorAPI ? 'application/json' : 'text/plain; charset=utf-8'
					}
				});
		}
		return resolve(event);
	};
}
