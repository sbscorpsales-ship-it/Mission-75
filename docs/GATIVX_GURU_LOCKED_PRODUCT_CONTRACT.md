# GATIVX Guru — LOCKED PRODUCT CONTRACT

**Lock established:** 15 December 2026  
**Authority:** User-approved conversation and consolidated implementation plan recorded in GitHub Issue #192.  
**Status:** LOCKED. This contract is immutable unless the user explicitly authorises a change.

## Non-negotiable change-control rule

Do not change, reinterpret, dilute, omit, reorder in a way that changes behaviour, or substitute any part of the approved Guru product experience. The user explicitly requires zero deviation (their wording: not even 0.0001%). This lock applies to product behaviour, conversation quality, voice-first interaction, question strategy, coaching intelligence, personalisation, privacy, nutrition, resources, and acceptance criteria.

Only the user may unlock or amend this contract. A request to implement, optimise, refactor, simplify, improve, or fix Guru is NOT permission to change the product contract. If an engineering constraint appears to require a product change, stop and seek the user's explicit decision. Engineering implementation details may evolve only when they preserve the approved experience exactly.

## 1. Product promise

One existing approved Guru screen. One natural voice-first conversation. One useful member-specific outcome. The screen supports the conversation; the member must not need to keep watching the phone. Preserve the approved screen and its layout. No redesign, new Guru screens, decorative-only changes, static cards as substitutes, or questionnaire-only shortcuts.

## 2. Voice-first interaction

- Guru speaks questions and answers; the transcript is secondary support.
- Ask one clear, purposeful question at a time.
- Allow natural pauses; do not rush or interrupt the member.
- Support interruption, pause, repeat, slower/simpler wording, correction, skip and topic change.
- Clearly expose listening, processing, speaking, paused and error states.
- Text input/transcript fallback must remain available when microphone, speech recognition, audio output or network is unavailable.
- Support English, Hindi, Marathi and Kannada; explicit member language preference takes precedence over uncertain detection.
- Keep normal spoken turns concise (usually one or two short sentences); detailed plan information may remain readable on screen.
- Do not promise locked-screen/background continuous listening until validated under iOS/Android platform policies and on real devices. Initial reliable scope is an active foreground Guru session.

## 3. Adaptive conversation intelligence

Use one shared conversation manager across platforms. It must:
1. Load only the authenticated member's permitted profile, preferences, goals, recent activity, sleep, confirmed food logs and previous Guru outcomes.
2. Establish today's intention or a relevant follow-up.
3. Track known facts, unknown facts, confidence, unresolved questions and conversation state.
4. Ask the single next question whose answer could materially change the recommendation.
5. Clarify ambiguous/high-impact information; never invent missing member facts.
6. Produce concise, reasoned, safe, specific and achievable guidance.
7. Confirm that the recommendation is realistic and obtain member approval before saving an action.
8. Record outcomes as accepted, changed, declined, completed, partially completed or not attempted; use those outcomes to adapt future conversations.
9. Avoid repeating discovery questions when reliable answers are already available, while checking whether important facts have changed.

## 4. Coaching quality

Every recommendation must be relevant, specific, explainable, achievable and adaptable. Avoid generic motivation, vague wellness slogans, fixed prescriptions for every member, and lengthy lectures. Acknowledge context and constraints; offer a realistic alternative when the member rejects a suggestion. Respect the fitness/wellness coaching boundary and do not present Guru as a medical diagnostician or treatment provider.

## 5. Nutrition intelligence

- No fixed repeated meal plan or generic daily insight text.
- Use confirmed food identity and portion, member dietary pattern, restrictions, preferences, stated budget/availability, goal, relevant activity and previous outcomes.
- Label nutrient values as estimates and represent uncertainty honestly.
- For photo food logging, confirm detected food and portion with the member before saving a confirmed record.
- Identify nutrition priorities only when records support them; otherwise ask one focused question.
- Adapt suggestions when ingredients, time, budget or preference make them unsuitable.
- Never claim calories/protein consumed or a deficit without supporting records.

## 6. Ikigai and deeper discovery

Discover gradually what the member enjoys, their strengths, what matters to them, and how they want to contribute. Do not force a repetitive questionnaire or claim to determine a person's life purpose from a few answers. Respect that purpose and priorities can evolve.

## 7. Learning resources

- Recommend multiple verified, directly relevant instructional resources where appropriate, not a generic YouTube search or one fixed video for all members.
- Match topic, language, experience level, duration and member goal; explain why each resource fits.
- Prefer direct deep-links to relevant 5–10 minute videos when available.
- Keep instructional videos separate from the Music Zone.
- Capture feedback and whether the resource/action helped.

## 8. Identity and privacy

- Authenticated account identity is authoritative.
- Voice recognition may detect a possible speaker change but must never independently authorise access to health data.
- On a speaker change or uncertain identity, pause personalised coaching and require explicit member/account confirmation before loading private context.
- Support household/shared-device use with strictly separate goals, health data, nutrition, history and conversation context.
- Unknown speakers remain in generic mode until authenticated/confirmed.
- No cross-member disclosure, no inferred identity from voice pitch/accent/gender, and no sample/mock data presented as live.

## 9. Shared architecture and platform parity

One shared Guru conversation/coaching service and versioned structured response contract for Web Hub, iOS and Android. Platform adapters handle microphone permissions, speech recognition, text-to-speech, interruption and accessible transcript. Conversation state, decision logic, safety checks, member-scoped persistence and resource selection remain consistent. Reuse existing authenticated cloud contracts after inspection; do not create disconnected duplicate implementations.

## 10. Failure handling

Handle pauses, noisy audio, denied microphone permission, unsupported speech APIs, audio interruption, offline/network loss, retry and app lifecycle changes without fabricating a response or losing the last confirmed turn. Clearly disclose limitations and provide text fallback.

## 11. Acceptance gates — all required

- Two members with materially different answers receive materially different follow-up questions and recommendations.
- Returning member receives context-aware follow-up on prior commitments and adaptive next steps, not a reset or blind repetition.
- Missing food/activity/sleep data produces an honest limitation or focused question, never invented context.
- Member can interrupt, pause, repeat, correct, change language and use text fallback.
- Test English, Hindi, Marathi, Kannada; fast/slow speech, pauses, noisy audio, denied microphone, offline/network loss and retry.
- Test member A -> member B -> unknown speaker -> member A with no private context leakage.
- Direct resource links are valid and relevant.
- Actions are saved only after member approval and are scoped to the correct authenticated member/date.
- Automated tests plus browser and physical iOS/Android acceptance evidence.
- Review complete conversations for quality; passing technical tests alone does not prove coaching quality.

## 12. Delivery order

1. Audit current main and active branches, Guru UI, nutrition UI/data, cloud contracts and authentication; identify reusable services and real gaps.
2. Define and test conversation state and structured response contract with scripted scenarios.
3. Implement shared conversation/coaching service and member-scoped persistence.
4. Integrate foreground voice and text fallback into the existing single screen.
5. Implement adaptive nutrition and daily check-in/outcome loop.
6. Add verified personalised learning resources.
7. Integrate Web Hub, iOS and Android; run privacy, safety, language and real-device acceptance.

## 13. Change-control and release rules

No screen redesign. No silent scope changes. No generic chatbot or fixed video shortcut. No production migration, deployment, merge, or production-data mutation without separate explicit approval. Track each deliverable as Fixed / Under implementation / Pending / Blocked / Not tested. Never call Guru complete based only on a rendered screen, working button or text response.

## Source of truth

This file is the locked engineering contract and must be read before every Guru implementation or review. The user-approved discussion and Issue #192 remain the product authority. Any conflict must be escalated to the user; do not resolve it by silently changing the product.
