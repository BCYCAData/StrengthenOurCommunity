export const emptyProjectRoles = () => ({ administrator: false, backpack_coordinator: false });

// Ignore responses for superseded requests, sign-outs or another signed-in user.
export function createRoleSessionRefresh({ getUserId, setRoles, fetcher = fetch }) {
	let controller;
	return {
		async refresh() {
			controller?.abort();
			const userId = getUserId();
			const current = new AbortController();
			controller = current;
			setRoles(emptyProjectRoles());
			if (!userId) return;
			try {
				const response = await fetcher('/api/project/roles', {
					credentials: 'same-origin',
					cache: 'no-store',
					signal: current.signal
				});
				if (!response.ok) return;
				const data = await response.json();
				if (
					!current.signal.aborted &&
					getUserId() === userId &&
					typeof data?.administrator === 'boolean' &&
					typeof data?.backpack_coordinator === 'boolean'
				) {
					setRoles({
						administrator: data.administrator,
						backpack_coordinator: data.administrator && data.backpack_coordinator
					});
				}
			} catch {
				/* Fail closed without disrupting ordinary navigation. */
			}
		},
		stop() {
			controller?.abort();
		}
	};
}
