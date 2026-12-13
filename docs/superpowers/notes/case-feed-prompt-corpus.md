# Case feed: triage prompt, built from the existing corpus

Date: 2026-12-09. Read-only study. No production data was written and no credentials were used.

## Method

- Source: the public, unauthenticated `GET https://lawsuits.allrise.app/api/v1/random_lawsuit`, 200 requests at 1 per second. That gave 165 distinct cases (35 repeats). The repeat rate puts the library at roughly 570 to 600 cases, which matches the owner's "about 600".
- Cross-checks: `case-mgmt/lib/tasks/new-cases.json` (43 hand-written cases) and the local development database (empty). Nothing else was reachable without credentials.
- Raw responses were kept in a temp directory outside any repo and are not committed. This note records only counts and a few short examples.
- Caveat: a random sample of 165 of about 600 is about 28 percent. The percentages below are indicative.

## What the corpus looks like

- **Format.** About 80 words of facts (median 82, p90 90), then "Did the court rule FOR or AGAINST X?", then a ruling of about 38 words (median, p90 64). 164 of 165 rulings keep a `<span>FOR</span>` or `<span>AGAINST</span>` marker, and the question uses the same markers. Verdict splits 71 For to 91 Against.
- **Tone.** Dry, neutral, past tense, plain words, no editorializing, even on grim facts ("had killed 13 women", "sentenced him to death for murder"). Titles are short and playful: "The Lost Bees", "The Pants-Less Lover", "Tomato - Fruit or Vegetable", "A Crisp or Not a Crisp".
- **Era and place.** Years run 1818 to 2021, with a long tail before 1990. About half have no year. Location is unset for about half, England is the largest named place, then US states and Canada.
- **Content mix** (keyword estimate, a case can match several): children and school 16 percent, contracts, ads and consumer disputes 13, speech, religion and rights 10, killing and murder 7, animals and bees 6, drugs and alcohol 6, affairs and sexual subject matter 4, divorce 3, gambling 3, cannibalism about 1 (survival-at-sea style classics). So grim material exists but is a minority. Most cases are quirky civil disputes, not crime.
- **How grim cases read.** The harm is stated in one clause and the text moves straight to the legal question (a mother learns her child died, then the question is whether shock is compensable; a man kills a friend while hallucinating, then the question is whether drug intoxication is a defense). No gore, no sexual detail, no jokes at the victim. This is the register the softening rules ask the model to keep.
- **What makes a case work.** An odd fact plus a ruling that most players would guess wrong, tied to something familiar (food, pets, phones, money, school).
- **Ambiguity found.** The `guilty` and `verdict` fields are not used consistently in the existing rows (guilty true with verdict For in one case, guilty true with verdict Against in another, null in 12 of 165). The generator therefore sets `guilty` as "true if the accused lost, false if the accused won, null when there is no accused", and `verdict` as the side the question asks about.

## Decisions for the prompts

Files live in `case-mgmt/config/case_feed/prompts/` and bootstrap version 1 of two `PromptTemplate` rows (`triage_score`, `generate_case`). After that the database is the source of truth.

1. **Rubric.** Three axes from 1 to 10 (absurdity and human drama, counterintuitive ruling, relatable hook) with anchors at 2, 5 and 9 taken from real corpus cases (the pants case for 9 on absurdity, the tomato case for 9 on twist). The prompt tells the model to be strict, because most court opinions are dull and the target is under 2 percent reaching a human. The model never returns a total. We sum, and discard below the cutoff (21 of 30, tunable).
2. **Hard exclusions are narrow.** The corpus shows grim cases are normal, so the old blanket "unsuitable" gate is reduced to sexual abuse of a minor, sealed or identifying minor detail, and private medical detail of a non-party. This is the owner's Amendment 5 plus the CourtListener removal-policy concern.
3. **Softening is in the generator, not the scorer.** The scorer sees raw excerpts and must judge them honestly. The generator writes the player-facing text with seven rules: one clause for the harm, no sexual detail, state cannibalism or killing as a legal fact and move on, humor only from legal absurdity, do not name minors or victims, no slurs or graphic quotes, tags consistent with the softened text.
4. **Content warnings.** A closed tag list: violence, death, sexual_content, gambling, divorce, cannibalism, drugs_alcohol, child_harm, suicide, animal_harm, hate_speech. The scorer proposes tags, the generator re-emits them after softening, the reviewer edits them, and approval copies them to the `Lawsuit`. Unknown tags are dropped in code.
5. **Minimum age.** The model suggests an integer or null. It is stored and exposed, never enforced. No age limit exists today.
6. **Injection defense.** The excerpt is wrapped in explicit markers and declared untrusted. The scorer is JSON-only at temperature 0.
7. **Style anchors.** The generator spells out the house format (place and year first, end before the ruling, the exact FOR/AGAINST question with span tags, ruling 30 to 65 words, title 2 to 5 words) so drafts need little editing.

## Not verified

- Percentages come from keyword matching over a 28 percent sample.
- The prompts have not been run against a live model, because no CourtListener token or approved spend exists. The first live run should read the scores of the first 20 candidates and tune the anchors through the admin prompt editor.
