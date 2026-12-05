import { env } from '$env/dynamic/private';
import { createClient } from '@supabase/supabase-js';
import { createDispatchHandler } from '$lib/server/backpack/handler';

// Same project URL as the rest of the app; only the service-role key is server-only.
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;

// No client is created until an authenticated, explicitly enabled request arrives.
export const POST = createDispatchHandler({ env, supabaseUrl, createClient });
