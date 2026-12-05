import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { createRequire, Module } from 'node:module';
import { compile } from 'svelte/compiler';
import { writable } from 'svelte/store';
import { createProjectRoleGuard, readProjectRoles } from '../src/lib/server/projectRoles.js';
import { createRoleSessionRefresh } from '../src/lib/projectRoleSession.js';
import { GET as getOwnRoles } from '../src/routes/api/project/roles.js';

test('role lookup uses the caller JWT, ignores metadata and enforces the coordinator subset', async () => {
	const roles = await readProjectRoles({
		rpc: async (...args) => {
			assert.deepEqual(args, ['project_roles']);
			return { data: { administrator: false, backpack_coordinator: true }, error: null };
		}
	});
	assert.deepEqual(roles, { administrator: false, backpack_coordinator: false });
	for (const data of [null, {}, { administrator: 'true', backpack_coordinator: true }]) {
		await assert.rejects(readProjectRoles({ rpc: async () => ({ data }) }), /unavailable/);
	}
});

test('server guard protects admin pages and coordinator APIs independently of navigation', async () => {
	for (const role of [
		'participant',
		'administrator',
		'coordinator',
		'coordinator_only',
		'unavailable'
	]) {
		for (const path of [
			'/profile',
			'/admin',
			'/admin/reports/emergency/rfs',
			'/admin/backpacks',
			'/api/backpack/admin'
		]) {
			let resolved = false;
			const event = {
				url: new URL(path, 'https://example.test'),
				locals: {
					user: { id: 'caller', user_metadata: { bcycadata: 'admin' } },
					accessToken: 'caller-token'
				}
			};
			const guard = createProjectRoleGuard({
				getClient: (token) => {
					assert.equal(token, 'caller-token');
					return {
						rpc: async () =>
							role === 'unavailable'
								? { error: { message: 'private detail' } }
								: {
										data: {
											administrator: ['administrator', 'coordinator'].includes(role),
											backpack_coordinator: ['coordinator', 'coordinator_only'].includes(role)
										}
								  }
					};
				}
			});
			const response = await guard({
				event,
				resolve: async () => {
					resolved = true;
					return new Response('OK');
				}
			});
			const allowed =
				path === '/profile' ||
				role === 'coordinator' ||
				(role === 'administrator' && !path.includes('backpack'));
			assert.equal(resolved, allowed, `${role}: ${path}`);
			assert.equal(response.status, allowed ? 200 : role === 'unavailable' ? 503 : 403);
			assert(!(await response.text()).includes('private detail'));
		}
	}
});

test('signed-out privileged requests are denied without querying roles', async () => {
	const guard = createProjectRoleGuard({
		getClient: () => {
			throw new Error('must not query');
		}
	});
	for (const path of ['/admin', '/admin/backpacks', '/api/backpack/admin']) {
		const response = await guard({
			event: { locals: {}, url: new URL(path, 'https://example.test') },
			resolve: () => {
				throw new Error('must not resolve');
			}
		});
		assert.equal(response.status, path.startsWith('/api/') ? 401 : 303);
	}
});

test('role revocation affects the next request using the same session', async () => {
	let active = true;
	const guard = createProjectRoleGuard({
		getClient: () => ({
			rpc: async () => ({
				data: {
					administrator: true,
					backpack_coordinator: active
				}
			})
		})
	});
	const event = {
		locals: { user: { id: 'caller' }, accessToken: 'same-token' },
		url: new URL('https://example.test/admin/backpacks')
	};
	const resolve = async () => new Response('OK');
	assert.equal((await guard({ event, resolve })).status, 200);
	active = false;
	assert.equal((await guard({ event, resolve })).status, 403);
	assert.deepEqual(event.locals.projectRoles, { administrator: true, backpack_coordinator: false });
});

test('prerendering defers to SvelteKit instead of baking authentication redirects into hosting', async () => {
	const guard = createProjectRoleGuard({
		getClient: () => {
			throw new Error('must not query');
		},
		isPrerendering: () => true
	});
	const response = await guard({
		event: { locals: {}, url: new URL('https://example.test/admin') },
		resolve: async () => new Response(null, { status: 204 })
	});
	assert.equal(response.status, 204);
	assert.equal(response.headers.get('location'), null);
});

test('navbar shows privileged links only for server-verified roles, on desktop and mobile', () => {
	const require = createRequire(import.meta.url);
	const stores = {
		page: writable({ url: new URL('https://example.test/') }),
		session: writable({})
	};
	const source = readFileSync('src/components/header/navbar/Navbar.svelte', 'utf8')
		.replace(/import Logo from [^;]+;/, () => 'const Logo = { $$render: () => "" };')
		.replace(
			/import \{ createRoleSessionRefresh \} from [^;]+;/,
			() => 'const createRoleSessionRefresh = () => ({ refresh() {}, stop() {} });'
		);
	const { js } = compile(source, { generate: 'ssr', format: 'cjs' });
	const mod = new Module(`${process.cwd()}/navbar-role-check.cjs`);
	mod.require = (id) => (id === '$app/stores' ? stores : require(id));
	mod._compile(js.code, mod.id);
	for (const [roles, admin, coordinator] of [
		[{}, false, false],
		[{ administrator: true, backpack_coordinator: false }, true, false],
		[{ administrator: true, backpack_coordinator: true }, true, true]
	]) {
		stores.session.set({
			user: { id: 'caller', user_metadata: { bcycadata: 'admin' } },
			projectRoles: roles
		});
		const html = mod.exports.default.render().html;
		assert.equal(html.includes('href="/admin"'), admin);
		assert.equal(html.includes('href="/admin/backpacks"'), coordinator);
		assert(html.includes('href="/profile"'));
	}
	stores.session.set({});
	assert(!mod.exports.default.render().html.includes('href="/admin"'));
});

test('own-role endpoint returns only server-resolved caller permissions and never caches them', () => {
	const roles = { administrator: true, backpack_coordinator: false };
	assert.equal(getOwnRoles({ locals: {} }).status, 401);
	assert.equal(
		getOwnRoles({ locals: { user: { id: 'caller' }, projectRolesAvailable: false } }).status,
		503
	);
	const result = getOwnRoles({
		locals: { user: { id: 'caller' }, projectRolesAvailable: true, projectRoles: roles }
	});
	assert.equal(result.status, 200);
	assert.deepEqual(result.body, roles);
	assert.equal(result.headers['Cache-Control'], 'private, no-store');
});

test('role refresh clears stale permissions and ignores a late response for another session', async () => {
	let user = 'old-user',
		visible,
		finish;
	const refresh = createRoleSessionRefresh({
		getUserId: () => user,
		setRoles: (roles) => {
			visible = roles;
		},
		fetcher: async (url, options) => {
			assert.equal(url, '/api/project/roles');
			assert.equal(options.credentials, 'same-origin');
			return new Promise((resolve) => {
				finish = resolve;
			});
		}
	});
	const pending = refresh.refresh();
	assert.deepEqual(visible, { administrator: false, backpack_coordinator: false });
	user = 'new-user';
	finish(new Response(JSON.stringify({ administrator: true, backpack_coordinator: true })));
	await pending;
	assert.deepEqual(visible, { administrator: false, backpack_coordinator: false });
	refresh.stop();
});

test('role refresh accepts valid roles and hides privileged links on failure or sign-out', async () => {
	let user = 'caller',
		visible,
		ok = true;
	const refresh = createRoleSessionRefresh({
		getUserId: () => user,
		setRoles: (roles) => {
			visible = roles;
		},
		fetcher: async () =>
			ok
				? new Response(JSON.stringify({ administrator: true, backpack_coordinator: true }))
				: new Response(null, { status: 503 })
	});
	await refresh.refresh();
	assert.deepEqual(visible, { administrator: true, backpack_coordinator: true });
	ok = false;
	await refresh.refresh();
	assert.deepEqual(visible, { administrator: false, backpack_coordinator: false });
	user = null;
	await refresh.refresh();
	assert.deepEqual(visible, { administrator: false, backpack_coordinator: false });
});
