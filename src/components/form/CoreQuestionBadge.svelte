<!--
	Marks a question the committee treats as core: answering every core question
	qualifies the household. Core questions stay optional, so this is a visible text
	label inside the question's label/legend/heading, not the `required` attribute.
	Keep the marked questions in sync with required_question_ids in
	config/backpack-committee-policy.json.
-->
<span class="core-badge">Core question</span>

<style>
	.core-badge {
		display: inline-block;
		margin-inline-start: 0.5rem;
		padding: 0.05rem 0.45rem;
		border: 1px solid #0f3d36;
		border-radius: 0.25rem;
		background: #16534a;
		color: #fff;
		font-size: 0.75rem;
		font-weight: 700;
		line-height: 1.4;
		letter-spacing: 0.02em;
		vertical-align: middle;
		white-space: nowrap;
	}
</style>
