# Questionnaires Phase 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A domain-neutral `spree_questionnaires` gem, client support in `experiments-js`, and the legal-professional question with a confetti reward in AllRise-Bare.

**Architecture:** A Spree engine gem on top of `spree_experiments` (subject identity, tags, audiences). Public JSON API under `/api/v2/questionnaires`. Answers write server-owned tags. Clients render the reward.

**Tech Stack:** Rails 6.1 / Spree 4.x, RSpec; TypeScript and Jest (`experiments-js`); Expo 46, RN 0.69, Reanimated 2.9, expo-haptics (AllRise-Bare).

**Spec:** `docs/superpowers/specs/2026-12-09-questionnaires-design.md`

## Global Constraints

- The gem contains no AllRise or legal wording (grep check in Task 1 and Task 7).
- Tags come only from `QuestionOption#tags`, never from the request.
- Same headers as `spree_experiments`: `X-Experiments-Anon-Id`, optional bearer; 400 on a bad anon ID.
- Commit format from `~/.claude/GIT.md`; no attribution lines.
- Ruby 2.7, Rails 6.1, classic autoloader in hosts: reference `Experiments::BaseController` (see `spree_experiments` 7eb9393).
- No new native modules in AllRise-Bare.
- Admin installs go on feature branches in worktrees; never push to shared branches.

## Review Focus

- Double submit of one answer (two taps, two devices): second gets 409 and tags are written once. Test in Task 3.
- `option_keys` from another question, empty, or too many for `single`: 422, nothing stored. Task 3.
- Active questionnaire with zero questions or no options: never returned as pending. Task 2.
- Subject outside the questionnaire's audience (or wrong surface): 204. Task 2.
- A subject who is linked to a user after answering: pending is evaluated on the resolved key. Task 3.

---

### Task 1: Scaffold the gem

**Files:**
- Create: `~/Internal/DNA/code/spree_questionnaires/` (gemspec, `lib/spree_questionnaires.rb`, `lib/spree_questionnaires/engine.rb`, `version.rb`, `Gemfile`, README, `.rspec`, `spec/spec_helper.rb`), private repo `1instinct/spree_questionnaires` via `gh repo create`.

**Interfaces:**
- Produces: `SpreeQuestionnaires::Engine`, gemspec dependencies on `spree_core ~> 4.2`, `spree_backend ~> 4.2`, `spree_api ~> 4.2`, `spree_experiments`, `deface`.

- [ ] **Step 1:** Mirror the `spree_experiments` scaffold (layout, dummy app via `rake test_app`, Gemfile pins for json < 2.7, concurrent-ruby < 1.3.5, redis ~> 4.0). Add a spec `spec/lib/engine_spec.rb` asserting the engine loads and `Spree::Experiment` is defined.
- [ ] **Step 2:** Run `bundle exec rspec`. Expected: passes.
- [ ] **Step 3:** Run `grep -rniE "allrise|legal|lawsuit|court" . --exclude-dir=spec/dummy`. Expected: no output.
- [ ] **Step 4:** Commit, create the private repo, push `main`.

### Task 2: Models and the pending query

**Files:**
- Create: `db/migrate/*_create_spree_questionnaires.rb`, `app/models/spree/{questionnaire,question,question_option,question_answer}.rb`, `app/services/spree_questionnaires/pending.rb`, `spec/models/**`, `spec/services/pending_spec.rb`.

**Interfaces:**
- Consumes: `Spree::Audience`, `SpreeExperiments::AudienceMatcher.match?(audience, attrs)`, `Spree::SubjectTag`.
- Produces: `SpreeQuestionnaires::Pending.call(subject_key:, surface:, attrs:) -> Spree::Question | nil`. `Spree::QuestionOption#tags` (jsonb array of strings). `Spree::Questionnaire` statuses `draft active archived`, surfaces `app site both`, reward JSON validated per the spec.

- [ ] **Step 1:** Write failing model specs: key format and uniqueness, kind `single|multi`, reward validation (`kind` in `confetti|none`, `duration_ms` <= 5000, title and message <= 200 chars), option tag format `[a-z][a-z0-9_]*`, unique `[question_id, subject_key]` on answers.
- [ ] **Step 2:** Write failing `Pending` specs: first active questionnaire by position; skips answered questions; skips questionnaires with no questions or a question with no options; 204-equivalent `nil` for the wrong surface or an audience mismatch; audience matching uses the subject's stored tags.
- [ ] **Step 3:** Implement the migration, models and `Pending`.
- [ ] **Step 4:** Run `bundle exec rspec`. Expected: passes.
- [ ] **Step 5:** Commit.

### Task 3: Public API

**Files:**
- Create: `app/controllers/spree/api/v2/questionnaires/{pending,answers}_controller.rb`, `config/routes.rb`, `app/services/spree_questionnaires/answerer.rb`, `spec/requests/api/v2/questionnaires_spec.rb`.

**Interfaces:**
- Consumes: `SpreeExperiments::SubjectResolver.resolve(anon_id:, user:)`, `Experiments::BaseController`, `Pending`.
- Produces: `GET /api/v2/questionnaires/pending` (200 question JSON or 204); `POST /api/v2/questionnaires/answers` `{question_id, option_keys[]}` -> `200 {ok:true, reward}`, `409` repeat, `422` invalid keys. `Answerer.call(question:, subject_key:, option_keys:)`.

- [ ] **Step 1:** Write failing request specs: pending returns one question with options and no tags; 204 when none; 400 without or with a malformed anon ID; answer stores the answer and writes the option tags; repeat gives 409 with tags unchanged; option from another question, empty keys, and two keys on `single` give 422 and store nothing; concurrent double submit writes tags once (unique index plus rescue); a logged-in user on a shared device answers under their own resolved key.
- [ ] **Step 2:** Implement `Answerer` in one transaction rescuing `ActiveRecord::RecordNotUnique` to a 409, and the controllers.
- [ ] **Step 3:** Run `bundle exec rspec`. Expected: passes.
- [ ] **Step 4:** Commit.

### Task 4: Admin

**Files:**
- Create: `app/controllers/spree/admin/questionnaires_controller.rb`, views (`index`, `new`, `edit`, `_form`, `show`), `app/overrides/add_questionnaires_menu.rb`, `lib/spree_questionnaires/ability.rb`, `spec/controllers/spree/admin/questionnaires_controller_spec.rb`.

**Interfaces:**
- Produces: admin CRUD with nested questions and options, `activate` and `archive` member actions, per-option answer counts on `show`.

- [ ] **Step 1:** Write failing controller specs: non-admin is forbidden; create with a nested question and options; reject an option removed or re-keyed once the questionnaire is active and answers exist; activate refuses a questionnaire with no options; show lists counts.
- [ ] **Step 2:** Implement, following `spree_experiments` admin patterns (row lock on transitions, permitted params).
- [ ] **Step 3:** Run `bundle exec rspec`. Expected: passes.
- [ ] **Step 4:** Commit and push.

### Task 5: `experiments-js` client API

**Files:**
- Modify: `~/Internal/DNA/code/experiments-js/src/{client,types,index}.ts`, `test/client.test.ts`, README; bump the minor version.

**Interfaces:**
- Produces: `getPendingQuestionnaire(): Promise<PendingQuestion | null>`, `answerQuestion(questionId: number, optionKeys: string[]): Promise<{ reward: Reward }>`, types `PendingQuestion`, `Reward`.

- [ ] **Step 1:** Write failing tests: 204 maps to `null`; pending sends the anon ID header, surface and attributes; `answerQuestion` posts and then calls `refresh()` (forced); a 409 resolves as already answered and rejects with a typed error `AlreadyAnswered`; a network failure rejects and queues nothing; timeout is honored.
- [ ] **Step 2:** Implement using the existing `withTimeout` and request helper.
- [ ] **Step 3:** Run `npx jest` and `npx tsc --noEmit`. Expected: pass, clean.
- [ ] **Step 4:** Commit and push; note the new commit for the app pin.

### Task 6: AllRise-Bare modal, reward and confetti

**Files:**
- Create: `src/components/Questionnaire/{QuestionnaireModal,Confetti,RewardCard}.tsx`, `src/utils/useQuestionnaire.ts`, `__tests__` beside each.
- Modify: `src/contexts/ExperimentsProvider.tsx` (expose pending state), `App.jsx` (mount), `package.json` and `yarn.lock` (bump `experiments-js`).

**Interfaces:**
- Consumes: `getPendingQuestionnaire`, `answerQuestion`, the `case_judged` track hook.
- Produces: `useQuestionnaire(): { question, submit(optionKeys), status }`; `<Confetti count={n} durationMs={n} onDone={fn} />`.

- [ ] **Step 1:** Write failing tests with a stubbed client: no modal before the first `case_judged`; the modal shows the prompt and options; submitting calls `answerQuestion` and shows the reward card; a failure shows an error and a Retry button and the question stays; a 409 closes silently; `reward.kind: 'none'` shows no confetti; reduced motion setting skips confetti.
- [ ] **Step 2:** Implement `Confetti` with Reanimated 2.9 (about 40 Views, each with randomized rotateX, rotateY and rotateZ, fall and drift, cleaned up on `onDone`) and `expo-haptics` success feedback when `reward.haptic` is true. No new dependencies.
- [ ] **Step 3:** Run `yarn jest`. Expected: pass.
- [ ] **Step 4:** Commit on a new branch `questionnaires-phase2` off `experiments-phase1`.

### Task 7: AllRise install and seed

**Files:**
- Modify (worktree `~/Internal/AllRise/code/allrise-dna-admin-experiments`): `Gemfile`, `Gemfile.lock`, `db/migrate/` (copied migration).
- Create: `lib/tasks/allrise_questionnaires.rake`.

**Interfaces:**
- Produces: `rake allrise:seed_questionnaires` (idempotent) creating a draft questionnaire `legal_professional` with options `yes` (tag `legal_professional`) and `no` (tag `not_legal_professional`), reward `{kind: confetti, title, message, haptic: true, duration_ms: 3000}`.

- [ ] **Step 1:** Add the gem to the Gemfile, pin the lockfile, copy migrations, add the rake task; also install in `dna-admin-experiments` without a seed.
- [ ] **Step 2:** Run migrate on a throwaway database and the rake task twice. Expected: one record.
- [ ] **Step 3:** Run `grep -rniE "allrise|legal" ~/Internal/DNA/code/spree_questionnaires --exclude-dir=dummy`. Expected: no output.
- [ ] **Step 4:** Commit and push the admin branches; open PRs against the confirmed bases.
