<!--
	Marks a question the committee treats as core: answering every core question
	qualifies the household. Core questions stay optional, so this is a visible
	asterisk inside the question's label/legend/heading, not the `required` attribute.
	Screen readers hear "(core question)" instead of "star".
	Keep the marked questions in sync with required_question_ids in
	config/backpack-committee-policy.json. CoreQuestionsNote.svelte repeats this style.
-->
<span class="core-mark" aria-hidden="true">*</span>
<span class="visually-hidden">(core question)</span>

<style>
	.core-mark {
		display: inline-block;
		margin-inline-start: 0.25rem;
		padding: 0 0.4rem;
		border: 1px solid #0f3d36;
		border-radius: 0.25rem;
		background: #16534a;
		color: #fff;
		font-weight: 700;
		line-height: 1.4;
		vertical-align: middle;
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
