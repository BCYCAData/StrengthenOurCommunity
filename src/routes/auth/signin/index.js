import { supabaseRedirectBase } from '$lib/dbClient';
import { projectAccessClient } from '$lib/server/projectAccessClient';
import { isProjectRemoved } from '$lib/server/projectAccess';

export async function GET({ locals }) {
	if (locals.user) {
		return {
			status: 303,
			headers: {
				location: '/profile'
			}
		};
	}
	return {
		status: 200
	};
}

export async function POST({ request }) {
	const data = await request.formData();

	const email = data.get('email');
	const password = data.get('password');

	const headers = { location: '/profile' };

	const client = projectAccessClient();
	const { session, error } = await client.auth.signIn({ email, password });

	if (error) {
		return {
			status: 400,
			body: {
				errorMessage: error.message
			}
		};
	}
	if (session) {
		try {
			if (await isProjectRemoved(client)) {
				await client.auth.signOut();
				return {
					status: 303,
					headers: { location: '/auth/removed', 'Cache-Control': 'private, no-store' }
				};
			}
		} catch {
			return {
				status: 503,
				body: { errorMessage: 'We could not check project access. Please try again.' }
			};
		}
		console.log('Got supabaseRedirectBase', supabaseRedirectBase);
		const response = await fetch(`${supabaseRedirectBase}/api/auth/callback`, {
			// const response = await fetch(`http://localhost:5173/api/auth/callback`, {
			method: 'POST',
			headers: new Headers({ 'Content-Type': 'application/json' }),
			credentials: 'same-origin',
			body: JSON.stringify({ event: 'SIGNED_IN', session })
		});
		console.log('Got response');
		// TODO: Add helper inside of auth-helpers-sveltekit library to manage this better
		const cookies = response.headers
			.get('set-cookie')
			.split('SameSite=Lax, ')
			.map((cookie) => {
				if (!cookie.includes('SameSite=Lax')) {
					cookie += 'SameSite=Lax';
				}
				return cookie;
			});
		headers['Set-Cookie'] = cookies;
	}
	return {
		status: 303,
		headers
	};
}
