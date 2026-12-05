<script>
	export let adminEmail;
</script>

<svelte:head><title>Removed from the project | Strengthen Our Community</title></svelte:head>

<section class="removal-notice">
	<h1>This account has been removed from the project</h1>
	<p>
		You cannot access the survey or your profile. Your account and saved information have been
		preserved.
	</p>
	<p>
		To discuss your participation or request access again, email the project administrator at
		<a href={`mailto:${adminEmail}`}>{adminEmail}</a>
		.
	</p>
	<a class="sign-out" href="/api/auth/logout">Return to sign in</a>
</section>

<style>
	.removal-notice {
		max-width: 42rem;
		margin: 2rem auto;
		padding: 1.5rem;
		line-height: 1.6;
	}
	h1 {
		font-size: 1.5rem;
		font-weight: 700;
	}
	p {
		margin-block: 1rem;
	}
	a {
		text-decoration: underline;
		overflow-wrap: anywhere;
	}
	.sign-out {
		display: inline-block;
		padding-block: 0.75rem;
	}
	a:focus-visible {
		outline: 3px solid #16534a;
		outline-offset: 3px;
	}
</style>
