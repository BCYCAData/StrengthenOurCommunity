<script>
	import ParticipantStatus from '$components/backpack/ParticipantStatus.svelte';
	import { page } from '$app/stores';
	import Icon from '@iconify/svelte';
	import Breadcrumbs from '$components/Breadcrumbs.svelte';
	import { onMount } from 'svelte';

	// Keep the serverless function warm while someone fills in a profile form, so
	// their next click isn't a cold start. Only pings while the tab is visible, and
	// immediately when they come back to it. Never touches navigation.
	const KEEP_WARM_MS = 4 * 60 * 1000;
	onMount(() => {
		const ping = () => {
			if (document.visibilityState === 'visible')
				fetch('/api/ping', { cache: 'no-store', credentials: 'omit' }).catch(() => {});
		};
		const timer = setInterval(ping, KEEP_WARM_MS);
		document.addEventListener('visibilitychange', ping);
		return () => {
			clearInterval(timer);
			document.removeEventListener('visibilitychange', ping);
		};
	});

	let pathLables = {
		profile: ['Profile', 'carbon:home'],
		aboutme: ['About Me', 'carbon:user'],
		myplace: ['My Place', 'carbon:location'],
		assets: ['Assets', 'carbon:location'],
		resources: ['Firefighting Resources', 'carbon:location'],
		hazards: ['Firefighting Hazards', 'carbon:location'],
		mycommunity: ['My Community', 'carbon:group'],
		information: ['Information', 'carbon:group'],
		events: ['Events', 'carbon:group'],
		workshops: ['Getting Ready Together', 'carbon:group'],
		map: ['Community Map', 'carbon:group'],
		settings: ['Settings', 'carbon:settings'],
		password: ['Change Password', 'carbon:settings'],
		email: ['Change Email', 'carbon:settings']
	};
</script>

<div class="wrapper h-full grid bg-orange-100">
	<header class="main-head grid grid-cols-1 max-h-[45px] min-h-[45px] place-items-center ">
		<h3 class="font-bold text-orange-900">Burrell Creek Youth & Community Association Inc.</h3>
	</header>
	<section class="crumbs p-0 max-h-[35px] bg-stone-200">
		<Breadcrumbs path={$page.url.pathname} {pathLables} />
	</section>
	<section class="content min-h-full text-orange-900 bg-orange-300">
		<slot />
	</section>
	<aside class="side p-1 flex flex-col bg-stone-200">
		<div class="flex flex-row justify-around pt-2 text-xl">Profile Menu</div>
		<div class="flex flex-col rounded-lg bg-orange-600">
			<ul
				class="flex flex-row justify-around mx-0 px-2 sm:flex-1 sm:flex-nowrap sm:flex-col list-none"
				id="mainMenu"
			>
				<li class="sm:mt-2 hover:bg-orange-300 rounded items-center">
					<div class="flex flex-row items-center justify-start">
						<a class="flex items-center" href="/profile/aboutme">
							<Icon icon="carbon:user" style="font-size: 24px" />
							<span class="hidden px-2 mt-1 font-semibold sm:inline">About Me</span>
						</a>
					</div>
				</li>
				<li class="sm:mt-2 hover:bg-orange-300 rounded items-center">
					<div class="flex flex-row items-center justify-start">
						<a href="/profile/myplace">
							<Icon class="text-stone-50" icon="carbon:location" style="font-size: 24px" />
						</a>
						<a class="hidden mx-2 font-semibold sm:inline" href="/profile/myplace">My Place</a>
					</div>
					<ul class="list-none bg-orange-600">
						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/myplace/assets">Assets</a>
						</li>
						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/myplace/resources">Firefighting Resources</a>
						</li>
						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/myplace/hazards">Firefighting Hazards</a>
						</li>
					</ul>
				</li>

				<li class="sm:mt-2 hover:bg-orange-300 rounded items-center">
					<div class="flex flex-row items-center justify-start">
						<a class="flex items-center" href="/profile/mycommunity">
							<Icon icon="carbon:group" style="font-size: 24px" />
							<span class="hidden px-2 mt-1 font-semibold sm:inline">My Community</span>
						</a>
					</div>
					<ul class="list-none bg-orange-600">
						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/mycommunity/information">Information</a>
						</li>
						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/mycommunity/workshops">Getting Ready Together</a>
						</li>

						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/mycommunity/map">Community Map</a>
						</li>
					</ul>
				</li>
				<li class="sm:mt-2 hover:bg-orange-300 rounded items-center">
					<div class="flex flex-row items-center justify-start">
						<a class="flex items-center" href="/profile/settings">
							<Icon icon="carbon:settings" style="font-size: 24px" />
							<span class="hidden px-2 mt-1 font-semibold sm:inline">Settings</span>
						</a>
					</div>
					<ul class="list-none bg-orange-600">
						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/settings/password">Change Password</a>
						</li>
						<li class="hover:bg-orange-300 rounded mt-1">
							<a href="/profile/settings/email">Change Email</a>
						</li>
					</ul>
				</li>
			</ul>
		</div>
		<p class="ml-2 ">
			Please make sure you click every heading in the menu on the left <br />
			<b>and</b>
			check your answers to all the questions.
		</p>
		<p class="ml-2 ">Remember this is your information. To help you prepare.</p>
	</aside>
	<div class="messaging bg-stone-200"><ParticipantStatus /></div>
</div>

<style>
	.main-head {
		grid-area: header;
	}
	.crumbs {
		grid-area: crumbs;
	}
	.side {
		grid-area: sidebar;
	}
	.messaging {
		grid-area: messaging;
	}
	/* .main-footer {
		grid-area: footer;
	} */
	.wrapper {
		display: grid;
		/* grid-template-rows: 45px auto 1fr 0.25fr 45px; */
		grid-auto-rows: min-content;
		grid-template-areas:
			'header'
			'sidebar'
			'crumbs'
			'content'
			'messaging';
	}
	@media (min-width: 640px) {
		.wrapper {
			grid-template-columns: 1fr 3fr;
			grid-template-rows: 45px auto 1fr 0.5fr;
			grid-template-areas:
				'header  header'
				'sidebar     crumbs'
				'sidebar content'
				'messaging      messaging';
		}
	}
	@media (min-width: 1024px) {
		.wrapper {
			grid-template-columns: 1fr 4fr 1fr;
			grid-template-rows: 45px auto 1fr;
			grid-template-areas:
				'header header header'
				'sidebar crumbs messaging'
				'sidebar content messaging';
		}
	}
</style>
