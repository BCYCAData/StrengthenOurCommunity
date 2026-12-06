<script context="module">
	let showFooter = true;
</script>

<script>
	import { page, session, navigating } from '$app/stores';
	import { supabaseClient } from '$lib/dbClient';
	import { SupaAuthHelper } from '@supabase/auth-helpers-svelte';
	import Navbar from '$components/header/navbar/Navbar.svelte';

	import '../app.css';
	import 'uno.css';
	import '../../node_modules/leaflet/dist/leaflet.css';
	import '../../node_modules/maplibre-gl/dist/maplibre-gl.css';

	// Set only on the staging preview (branch-scoped Vercel variable); never in production.
	const testSite = import.meta.env.VITE_TEST_SITE === 'true';
</script>

<SupaAuthHelper {supabaseClient} {session}>
	<!-- Only set once a navigation goes ahead, so a cancelled (unsaved-changes) click shows nothing. -->
	{#if $navigating}
		<div class="nav-progress" role="progressbar" aria-label="Loading page" />
	{/if}
	{#if testSite}
		<p class="test-site-banner">
			<strong>TEST SITE</strong>
			for committee testing. Accounts, answers and emails here are not real and are not part of the live
			Strengthen Our Community site.
		</p>
	{/if}
	<div class="grid w-11/12 mx-auto min-h-screen" id="wrapper">
		<header class="col-span-8 row-span-1">
			<Navbar />
		</header>
		<main class="col-span-8 row-span-21">
			<slot />
		</main>
		<div class="col-span-8 row-span-1">
			<div class="flex items-center text-center content-center justify-around w-full">
				<img
					class="ml-2 mb-2 md:ml-26"
					src="/ag.png"
					alt="Australian Government logo"
					width="auto"
					height="40"
				/>
				<p class="text-[0.6rem] md:text-sm">
					This is a Bushfire Community Recovery & Resilience Fund project through the joint
					Commonwealth/State Disaster Recovery Funding Arrangements
				</p>
				<img
					class="mr-2 mb-2 md:mr-26"
					src="/nswg.jpg"
					alt="NSW Government logo"
					width="auto"
					height="40"
				/>
			</div>
		</div>
		{#if showFooter}
			<footer class="col-span-8 row-span-1 sticky bottom-0">
				<div
					class="flex content-center items-center justify-around bg-orange-600 text-stone-100 w-full h-[45px]"
				>
					<a
						class:active={$page.url.pathname.endsWith('/policies/termsofservice')}
						sveltekit:prefetch
						href="/policies/termsofservice"
					>
						Terms of Service
					</a>
					<h3 id="footer-text">Prepare Connect Rebound</h3>
					<a
						class:active={$page.url.pathname.endsWith('/policies/privacy')}
						sveltekit:prefetch
						href="/policies/privacy"
					>
						Privacy Policy
					</a>
				</div>
			</footer>
		{/if}
	</div>
</SupaAuthHelper>

<style>
	#wrapper {
		grid-template-rows: auto 1fr auto;
	}
	#footer-text {
		word-spacing: 30px;
	}
	/* Appears after a short delay so fast (warm) page changes don't flash it. */
	.nav-progress {
		position: fixed;
		inset-block-start: 0;
		inset-inline: 0;
		z-index: 1000;
		height: 4px;
		overflow: hidden;
		background: #fed7aa;
		opacity: 0;
		animation: nav-progress-show 0s linear 150ms forwards;
	}
	.nav-progress::after {
		content: '';
		position: absolute;
		inset-block: 0;
		inline-size: 40%;
		background: #c2410c;
		animation: nav-progress-slide 1.2s ease-in-out infinite;
	}
	@keyframes nav-progress-show {
		to {
			opacity: 1;
		}
	}
	@keyframes nav-progress-slide {
		from {
			transform: translateX(-100%);
		}
		to {
			transform: translateX(250%);
		}
	}
	/* Reduced motion: a solid bar instead of a sliding one; the show delay stays. */
	@media (prefers-reduced-motion: reduce) {
		.nav-progress::after {
			animation: none;
			inline-size: 100%;
		}
	}
	.test-site-banner {
		margin: 0;
		padding: 0.5rem 1rem;
		background: #1e3a8a;
		color: #fff;
		text-align: center;
		font-size: 0.95rem;
	}
</style>
