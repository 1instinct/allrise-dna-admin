# Questionnaires: Design

Status: draft, plan written, not implemented. Date: 2026-12-09.
Follows the approved experimentation design (Phasing item 2): `docs/superpowers/specs/2026-12-08-experimentation-design.md`.

## Intent and why

Admins ask users short questions from the Spree admin. An answer becomes a server-owned tag on the subject, so audiences (and so experiments, and later content and pricing) can target "people who said X". The first use is AllRise asking whether a user is a legal professional, which gates the Pro tier work. Other forks reuse the gem with their own questions.

## Goals

1. Admins create questionnaires, questions, answer options, and a reward config in Spree admin.
2. A client fetches the next pending questionnaire for its subject and submits an answer.
3. An answer writes tags on the subject key, usable by `Spree::Audience` rules (`tags`).
4. The same answer is seen on site and app, anonymous or logged in, and survives signup (it rides the subject key and aliasing from `spree_experiments`).
5. AllRise-Bare shows a modal with a reward micro-interaction and confetti.

## Non-goals

- Free-text answers, branching logic, multi-page surveys (single and multi choice only).
- A results dashboard beyond per-option counts.
- 3D rendering via a GL stack in the first version (see Rulings).

## Anti-goals

- AllRise or legal wording in the gem, its specs, README, or migrations.
- Client-writable tags. Only the server writes a tag, and only from a configured option.
- Asking the same subject the same question twice.

## Approaches

- **A. Separate gem on top of `spree_experiments` (chosen).** Reuses subject identity, tags and audiences. Cost: a hard dependency, so the gem cannot be used alone.
- **B. Fold questionnaires into `spree_experiments`.** One gem to install. Rejected: it widens a gem whose scope is assignment and results, and forks that only want experiments get extra tables.
- **C. Treat a question as an experiment variant.** No new tables. Rejected: answers are user-chosen, not assigned, and need their own storage and admin.

## Design

**Models** (namespace `Spree`): `Questionnaire` (key, name, status draft/active/archived, surface app/site/both, audience_id optional, position, reward JSON), `Question` (questionnaire_id, prompt, kind single/multi, position), `QuestionOption` (question_id, key, label, position, tags array written when chosen), `QuestionAnswer` (questionnaire_id, question_id, subject_key, option_keys, answered_at; unique per question and subject).

**Pending rule.** `GET /api/v2/questionnaires/pending?surface=&platform=&app_version=&locale=` returns the first active questionnaire, by position, that matches the surface and audience and has an unanswered question for the resolved subject. It returns one question (`id`, `prompt`, `kind`, `options[{key,label}]`, `reward`), or `204` when nothing is pending. It never returns tags.

**Answer.** `POST /api/v2/questionnaires/answers` with `{question_id, option_keys[]}`. The server validates the keys belong to the question and the count fits the kind, stores the answer, then writes each chosen option's tags to `Spree::SubjectTag` on the subject key in one transaction. Repeat answers return `409` and change nothing. Response: `{ok, reward}`.

**Identity.** Same headers and resolver as `spree_experiments` (`X-Experiments-Anon-Id`, optional bearer). The gem subclasses `Spree::Api::V2::Experiments::BaseController`. Linking at identify discards the alias key's tags today, so answers given anonymously on a second device are dropped there too; this is the existing "first link wins" rule, not new behavior.

**Reward config** (JSON, validated): `{ "kind": "confetti"|"none", "title": str, "message": str, "haptic": bool, "duration_ms": int<=5000 }`. The server only stores and returns it; clients render it and may ignore unknown kinds.

**Admin.** Menu entry via Deface, as in `spree_experiments`. Questionnaire form with nested questions and options, status buttons, per-option answer counts on the show page. Permission on `Spree::Questionnaire`.

**Client** (`experiments-js` minor version): `getPendingQuestionnaire(): Promise<Question | null>` and `answerQuestion(questionId, optionKeys): Promise<{reward}>`. Both reuse the anon ID, token and timeout handling. A successful answer triggers `refresh()` so audience-gated experiments update at once. No offline queue for answers: a failed answer leaves the question pending, and the modal shows an error with retry.

**AllRise-Bare.** `QuestionnaireModal` mounted under `ExperimentsProvider`. It asks once the user is past the first screen (after the first `case_judged`, so it never blocks first play). Reward: Reanimated 2.9 confetti (Views with rotateX, rotateY and rotateZ tumbling for a 3D look), `expo-haptics`, and a scale-in thank-you card. No new native modules.

**Seed (allrise-dna-admin only).** `allrise:seed_questionnaires` creates the draft "legal professional?" questionnaire: options Yes (tag `legal_professional`) and No (tag `not_legal_professional`), reward confetti.

## Rulings

1. Separate gem depending on `spree_experiments` (the owner said general and upstream). Costs a hard dependency.
2. One question is returned at a time. Simplest modal and API; multi-question flows come from several questionnaires in order.
3. Answers are once-only, `409` on repeat. A user changing their answer later is deferred.
4. Tags come only from option config, never from the request. Prevents tag spoofing, the same reason tags are server-owned.
5. Multi-choice is included (cheap), free text is not.
6. No offline queue for answers. A question needs a live response for the reward, and a lost answer just re-asks.
7. Confetti is Reanimated plus Views, not `expo-gl` and three. The app has `expo-gl` but no three, and a GL canvas in a modal costs bundle size and Android risk on RN 0.69. Cost if wrong: swap the confetti component, no API change.
8. The ask is triggered after the first `case_judged`, not at launch. A product call that is easy to change in the app.
9. Anonymous answers on a second device are lost at identify, as with tags today. Revisit if it hurts.
10. Reward JSON is server-validated for shape and size but rendered client-side, so new reward kinds need no gem change.

## Left to the user

- Whether "legal professional" should ever be changeable after answering (Ruling 3).
- Whether the ask should be earlier than after the first judged case (Ruling 8).
