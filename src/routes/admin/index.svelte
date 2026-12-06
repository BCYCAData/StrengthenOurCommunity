<script>
	import { session } from '$app/stores';
</script>

<svelte:head><title>Administration | Strengthen Our Community</title></svelte:head>

<div class="admin-home">
	<h1>Administration</h1>
	<h2>Backpack programme</h2>
	<p>
		Review households, committee returns, special cases, awards, baseline readiness and email
		history.
	</p>
	<p>
		<strong>Access:</strong>
		confirmed accounts with both the administrator and backpack coordinator roles. Administrator access
		alone does not grant this additional permission.
	</p>
	{#if $session?.projectRoles?.backpack_coordinator}<a href="/admin/backpacks">
			Backpack programme
		</a>{/if}
	<h2>Participant information</h2>
	<p>Signed-in participants can view their own backpack status and unanswered key questions.</p>
	<a href="/profile#backpack-status">My backpack</a>
</div>

<style>
	.admin-home {
		padding: 1.25rem;
		max-inline-size: 65ch;
		line-height: 1.6;
	}
	h1 {
		font-size: 1.6rem;
		font-weight: 700;
	}
	h2 {
		margin-block-start: 1.5rem;
		font-size: 1.2rem;
		font-weight: 700;
	}
	p {
		margin-block: 0.75rem;
	}
	a {
		display: inline-block;
		padding-block: 0.6rem;
		/* The global link colour is near-white; this page sits on orange. */
		color: #7c2d12;
		text-decoration: underline;
		font-weight: 600;
	}
	a:focus-visible {
		outline: 3px solid #431407;
		outline-offset: 3px;
	}
</style>
