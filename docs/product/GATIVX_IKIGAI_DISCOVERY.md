# GATIVX Ikigai Discovery & Guru Recommendation

Status: implementation contract for the Ikigai discovery feature.
Branch: feat/gativx-ikigai-discovery-framework
Base: PR #173 head 354c57b6168dae38a4e15f3263cbb6605a934757

## Product intent

GATIVX must help a member discover a personally meaningful direction, understand what deserves attention, and convert that understanding into a realistic next action. Ikigai is a guided discovery process, not a personality test, diagnosis, destiny claim, or generic goal picker.

## Four-circle model

Present a four-circle Venn diagram and explain each circle in plain language:

1. What I love: interests, sources of energy, meaning, fulfilment, and causes the member cares about.
2. What I am good at: skills, strengths, experience, learned capabilities, and abilities the member wants to develop.
3. What the world needs: people or communities the member wants to help, needs they notice, and problems they care about addressing.
4. What can sustain me: work, opportunities, income, resources, and practical support that can make the purpose sustainable.

The centre is a candidate purpose statement derived from the member's own words and the overlap between the four areas. Show the evidence and gaps behind it. Do not assert that a single diagram scientifically determines a person's Ikigai; allow the member to edit, accept, or reject Guru's draft.

## Guided discovery: five dimensions

Guru asks conversationally and records the member's own words:

- WHY: Why does this matter? Who or what makes it meaningful? What personal value is involved?
- WHAT: What change, contribution, or outcome do you want?
- WHEN: What is the desired horizon and what milestones are realistic?
- WHERE: Where will this matter (life, family, work, community, learning, health, or another context)?
- HOW: Which strengths, resources, relationships, and support can help? What obstacles may arise?

Do not force all answers into a single text field. Support gradual completion and save drafts safely.

## Prioritisation analysis

After discovery, Guru organises candidate actions into:

- URGENT: time-sensitive matters with meaningful consequences if delayed.
- IMPORTANT: actions strongly connected to the member's stated purpose and longer-term outcomes.
- DO NOW: one small, specific, safe action the member can take today.
- PLAN: important actions that need preparation, a date, or milestones.
- DEFER / DELEGATE: lower-impact tasks that can wait or be supported by others.

Ask the member about deadlines and consequences before labelling something urgent. Never infer urgency from emotional wording alone. Explain why Guru placed an item in a category and let the member correct it.

## Result presentation

The personal Ikigai report contains:

1. Four-circle Venn diagram with member-specific summaries in each circle.
2. Candidate central purpose statement in the overlap, written in the member's language.
3. Evidence: which answers support the statement and which circle needs more exploration.
4. A concise Guru recommendation beginning: "Based on what you shared, here is what I recommend..."
5. Prioritised actions: urgent, important, today's immediate action, and planned/later.
6. A time-bound journey with review checkpoints and member-approved milestones.
7. Relevant learning and support resources, selected only after the member's goal, context, preferences, skill level, and safety constraints are understood.

## Guru coaching behaviour

Guru should:
- Reflect the member's words accurately and ask a follow-up when an answer is unclear.
- Separate facts supplied by the member from Guru's interpretation and suggestions.
- Explain the reasoning behind the candidate purpose and priorities.
- Offer one manageable next action, not an overwhelming task list.
- Reconnect a discouraged member to their own WHY without guilt, pressure, or fabricated emotional claims.
- Reassess when circumstances or priorities change.

## Resource matching

Only after the discovery and recommendation should Guru curate videos, channels, audio, articles, courses, or live/streaming links. Each recommendation must show why it fits the member's purpose and current next step. Resources must not replace professional medical, legal, financial, or other qualified advice where appropriate.

## Privacy and persistence

Purpose, emotion, personal context, and life priorities are sensitive personal data. Store them under the authenticated account, enforce per-account access, and do not expose one member's answers to another. Do not silently migrate unowned device answers to an account. Cross-device persistence requires a reviewed server schema, authenticated policies, and tests before being described as available.

## Acceptance criteria

- Member can pause and resume discovery without losing answers.
- Each of the four circles can be reviewed and edited independently.
- Five dimensions WHY / WHAT / WHEN / WHERE / HOW are represented.
- Guru shows a candidate purpose with supporting evidence and uncertainty/gaps.
- Member can accept, edit, or reject Guru's proposed purpose.
- Urgent / important / do-now / plan / defer classifications include explanations and are editable.
- One immediate action is clearly highlighted.
- Resource recommendations explain their relevance to the member's purpose and current stage.
- Account switching never leaks or mixes personal Ikigai profiles.
- Android, iOS, and Web use the same terminology, logic, and approved premium-orange design system.
- No release claim until automated tests and real-device checks have been completed.
