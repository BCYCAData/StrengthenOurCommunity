// Keep-warm endpoint. Open profile pages call this every few minutes so the
// serverless function is awake when the user next navigates. Returns nothing.
export function GET() {
	return { status: 204, headers: { 'Cache-Control': 'no-store' } };
}
