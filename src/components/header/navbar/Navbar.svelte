<script>
	import Logo from '$components/header/logo/Logo.svelte';
	import { page, session } from '$app/stores';
	import { onMount, onDestroy } from 'svelte';
	import { createRoleSessionRefresh } from '../../../lib/projectRoleSession.js';
	const roleRefresh = createRoleSessionRefresh({
		getUserId: () => $session?.user?.id,
		setRoles: (projectRoles) => {
			$session = { ...$session, projectRoles };
		}
	});
	let mounted = false;
	let previousRoleKey = '';
	onMount(() => {
		mounted = true;
	});
	onDestroy(() => roleRefresh.stop());
	$: roleKey = `${$session?.user?.id || ''}:${$page.url.pathname}`;
	$: if (mounted && roleKey !== previousRoleKey) {
		previousRoleKey = roleKey;
		roleRefresh.refresh();
	}

	let menuOpen = false;
	$: if ($page.url.pathname) menuOpen = false;

	$: signedIn = Boolean($session?.user?.id);
	$: links = [
		{ href: '/', label: 'Home', primary: true },
		{ href: '/about', label: 'About', primary: true },
		{ href: '/contact', label: 'Contact Us', primary: true },
		...(signedIn
			? [
					{ href: '/profile', label: 'Profile' },
					...($session?.projectRoles?.backpack_coordinator === true
						? [
								{
									href: '/admin/backpacks',
									label: 'Backpack programme',
									restriction: 'Coordinators only'
								}
						  ]
						: []),
					...($session?.projectRoles?.administrator === true
						? [{ href: '/admin', label: 'Administrator' }]
						: []),
					{ href: '/api/auth/logout', label: 'Sign Out' }
			  ]
			: [{ href: '/auth/signin', label: 'Sign In' }])
	];
	function isCurrent(href, url) {
		return url.pathname === href;
	}
</script>

<nav class="site-nav" aria-label="Primary">
	<Logo />
	<span class="mobile-title">Strengthen Our Community</span>
	<button
		type="button"
		class="menu-toggle"
		aria-controls="primary-links"
		aria-expanded={menuOpen}
		on:click={() => (menuOpen = !menuOpen)}
	>
		Menu
	</button>
	<div id="primary-links" class="nav-links" class:open={menuOpen}>
		{#each [true, false] as primary}
			<ul class:primary-links={primary}>
				{#each links.filter((link) => Boolean(link.primary) === primary) as link (link.href)}
					<li>
						<a
							href={link.href}
							class:public-link={primary}
							aria-current={isCurrent(link.href, $page.url) ? 'page' : undefined}
							on:click={() => (menuOpen = false)}
						>
							{link.label}
							{#if link.restriction}<small>{link.restriction}</small>{/if}
						</a>
					</li>
				{/each}
			</ul>
		{/each}
	</div>
</nav>

<style>
	.site-nav {
		display: flex;
		justify-content: space-around;
		align-items: center;
		block-size: 60px;
		background: #f97316;
		position: relative;
	}
	.nav-links {
		display: contents;
	}
	ul {
		display: flex;
		align-items: center;
		gap: 0.25rem;
		margin: 0;
		padding: 0;
		list-style: none;
	}
	.primary-links {
		margin-inline-start: 89px;
	}
	a {
		display: flex;
		flex-direction: column;
		justify-content: center;
		padding: 8px;
		border-radius: 12px;
		font-weight: 600;
		color: #f5f5f4;
		background: #f97316;
	}
	a.public-link {
		background: #0099e8;
	}
	small {
		font-size: 0.75rem;
		font-weight: 400;
	}
	a[aria-current='page'] {
		background: #fdba74;
		color: #431407;
		text-decoration: underline;
		text-underline-offset: 0.25em;
	}
	a:focus-visible,
	button:focus-visible {
		outline: 3px solid #431407;
		outline-offset: 2px;
	}
	.menu-toggle,
	.mobile-title {
		display: none;
	}
	@media (max-width: 1100px) {
		.site-nav {
			justify-content: space-between;
			padding-inline: 0.5rem;
		}
		.mobile-title {
			display: block;
			font-size: 0.875rem;
			font-weight: 800;
			color: #431407;
		}
		.menu-toggle {
			display: block;
			min-block-size: 44px;
			padding: 0.5rem;
			color: #431407;
			font-weight: 600;
		}
		.nav-links {
			display: none;
		}
		.nav-links.open {
			display: flex;
			flex-direction: column;
			gap: 0.5rem;
			position: absolute;
			inset-inline: 0;
			inset-block-start: 100%;
			padding: 0.75rem;
			background: #f97316;
			z-index: 50;
		}
		ul {
			flex-wrap: wrap;
			gap: 0.5rem;
		}
		.primary-links {
			margin-inline-start: 0;
		}
		a {
			min-block-size: 44px;
		}
	}
</style>
