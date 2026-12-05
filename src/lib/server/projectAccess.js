export async function isProjectRemoved(client) {
	const { data, error } = await client.rpc('project_is_removed');
	if (error || typeof data !== 'boolean') throw new Error('Project access unavailable');
	return data;
}

export function createProjectAccessGuard({ getClient, adminEmail }) {
	return async ({ event, resolve }) => {
		const path = event.url.pathname;
		const protectedPath = ['/profile', '/survey', '/admin', '/api', '/auth/signin'].some(
			(prefix) => path === prefix || path.startsWith(prefix + '/')
		);
		// Auth helper callbacks and logout must remain reachable, including for old sessions.
		if (
			!event.locals.user ||
			!protectedPath ||
			['/api/auth/callback', '/api/auth/logout'].includes(path)
		)
			return resolve(event);
		const headers = { 'Cache-Control': 'private, no-store' };
		try {
			if (!(await isProjectRemoved(getClient(event.locals.accessToken)))) return resolve(event);
		} catch {
			return new Response('We could not check project access. Please try again.', {
				status: 503,
				headers
			});
		}
		if (
			path.startsWith('/api/') ||
			event.request.headers.get('accept')?.includes('application/json')
		)
			return new Response(
				JSON.stringify({
					code: 'project_removed',
					error: 'This account has been removed from the project.',
					admin_email: adminEmail
				}),
				{
					status: 403,
					headers: { ...headers, 'Content-Type': 'application/json' }
				}
			);
		return new Response(null, { status: 303, headers: { ...headers, Location: '/auth/removed' } });
	};
}
