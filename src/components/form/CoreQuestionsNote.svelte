<script>
	import CoreQuestionBadge from '$components/form/CoreQuestionBadge.svelte';
</script>

<p class="core-note">
	Questions marked <CoreQuestionBadge /> are the ones needed for your household to qualify for a battery
	spray pack. Only one member of your household needs to answer them. They are optional, and you can
	save and come back to them later.
</p>

<style>
	.core-note {
		margin: 0.75rem 1rem;
		padding: 0.5rem 0.75rem;
		border-inline-start: 4px solid #16534a;
		border-radius: 0.25rem;
		background: #fff8ed;
		color: #431407;
	}
</style>
