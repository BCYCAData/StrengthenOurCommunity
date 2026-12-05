import projectAccess from '../../../../config/project-access.json';

export function GET() {
	return {
		status: 200,
		headers: { 'Cache-Control': 'private, no-store' },
		body: { adminEmail: projectAccess.admin_email }
	};
}
