import { createClient } from '@supabase/supabase-js';

// Isolated per request: never mutate another participant's server Auth session.
export function projectAccessClient(accessToken) {
	const client = createClient(
		import.meta.env.VITE_SUPABASE_URL,
		import.meta.env.VITE_SUPABASE_ANON_KEY,
		{
			persistSession: false,
			autoRefreshToken: false,
			detectSessionInUrl: false
		}
	);
	if (accessToken) client.auth.setAuth(accessToken);
	return client;
}
