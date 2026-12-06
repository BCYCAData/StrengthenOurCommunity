<!--
	Marks a question the committee treats as core: answering every core question
	qualifies the household. Core questions stay optional, so this is a visible
	asterisk inside the question's label/legend/heading, not the `required` attribute.
	Screen readers hear "(core question)" instead of "star".
	Keep the marked questions in sync with required_question_ids in
	config/backpack-committee-policy.json.
-->
<span class="core-mark" aria-hidden="true">*</span>
<span class="visually-hidden">(core question)</span>

<style>
	.core-mark {
		margin-inline-start: 0.25rem;
		color: #7f1d1d;
		font-weight: 700;
	}
	.visually-hidden {
		position: absolute;
		width: 1px;
		height: 1px;
		overflow: hidden;
		clip-path: inset(50%);
		white-space: nowrap;
	}
</style>
