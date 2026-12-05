export function GET({ locals }) {
	const headers = { 'Cache-Control': 'private, no-store' };
	if (!locals.user?.id) return { status: 401, headers, body: { error: 'Sign in required' } };
	if (!locals.projectRolesAvailable)
		return { status: 503, headers, body: { error: 'Project roles unavailable' } };
	return { status: 200, headers, body: locals.projectRoles };
}
