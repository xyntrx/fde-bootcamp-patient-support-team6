# Patient Support Agent — Design Document

## Overview
Agentforce-based Patient Support Agent for a global healthcare provider. Handles common patient inquiries with consistent, compliant, and personalized responses.

**Org:** `https://orgfarm-c0e12124ec.my.salesforce.com` (alias: `fde-bootcamp`)

---

## Architecture Decisions

### ADR-001: Data Library
**Decision:** Create a Salesforce Data Library named `Patient Support Knowledge Base`
**Description:** Centralized library of patient-facing FAQ documents covering insurance benefits, appointment scheduling, prescription refills, and portal access. Used by the Patient Support Agent to deliver accurate, compliant responses to common patient inquiries.
**Rationale:** A dedicated library isolates patient support content from other org content, makes it easy to update FAQs without touching agent configuration, and supports compliance auditing.
**Documents loaded:**
- `FAQ_Insurance_Benefits_and_Coverage.pdf`
- `FAQ_Appointment_Scheduling.pdf`
- `FAQ_Prescription_Refills.pdf`
- `FAQ_Patient_Portal_and_Account.pdf`
**Date:** 2026-11-23

### ADR-002: Einstein Trust Layer
**Decision:** Einstein Trust Layer configured with data masking policies for PII, HIPAA, GDPR, COPPA, and CCPA
**Configuration:**
- Masking mode: **Pattern Based** — Trust Layer models use patterns and context to identify sensitive data in prompts, masking it with placeholder text before sending to the LLM
- Policies configured for: PII, HIPAA, GDPR, COPPA, CCPA
- Navigation Mode enabled under Einstein Trust Layer settings
**Rationale:** Healthcare use case requires strict compliance with HIPAA. Trust Layer ensures patient PII/PHI is never exposed through the agent or stored in AI logs, and covers multi-regulatory requirements (GDPR for international patients, CCPA for California residents, COPPA for minors).
**Known Limitations:**
- Pattern-based masking is less accurate — relies on context and pattern matching, which can lead to misclassification (e.g. a 10-digit sales order number matching a US phone number pattern and getting masked incorrectly)
- Field-based masking (the more precise alternative) only applies to Prompt Builder / prompt templates and is limited to merge fields referencing record fields and related lists — not applicable to free-text agent conversations
- **Implication for this agent:** Patient inputs in free-text may occasionally trigger false positives (non-sensitive data masked) or false negatives (sensitive data missed). Should be monitored post-launch and flagged in testing.
**Date:** 2026-11-23

---

### ADR-003: Agent Architecture
**Decision:** Router-first with 3 subagents: `agent_router` → `patient_faq` + `escalation`
**Rationale:** `agent_router` is the default required entry point. `patient_faq` owns the `AnswerQuestionsWithKnowledge` action and FAQ domain. `escalation` owns `@utils.escalate`. Each subagent has one clear responsibility.
**Key lessons from iteration:**
- `start_agent` must be `agent_router` — it is the platform default entry point, not the domain handler
- Action definitions (`actions:` block) live under the subagent that owns them, not at the top level
- Instructions reference actions via `{!@actions.name}` not plain strings
- Escalation transition belongs in `patient_faq.reasoning.actions`, not duplicated in instructions
- Single `|` pipe per contiguous instruction block; do not use multiple `|` pipes for same duty
**Date:** 2026-11-23
**Status:** Deployed ✅

---

### ADR-004: Patient Data Model — Person Accounts
**Decision:** Enable Person Accounts in Salesforce. Every registered portal user is a Person Account.
**Rationale:** Healthcare patients are individuals, not contacts under a business account. Person Accounts model a patient as a single record combining Account + Contact, which aligns with how portal users, cases, and messaging sessions are linked.
**Implications:**
- Portal users are Person Account holders (AccountId = PersonAccountId, ContactId = shadow Contact)
- `MessagingEndUser.ContactId` resolves to the Person Account's shadow Contact — existing agent variable `ContactId` still works
- Cases created on escalation should be linked via `AccountId` (PersonAccountId) for a complete patient view
- Patient record system integration must account for Person Account field structure (`FirstName`, `LastName`, `PersonEmail`, `PersonMobilePhone`, etc.)
**Date:** 2026-11-25
**Status:** Decided ✅

---

### ADR-005: Runtime Checks
**Decision:** Agent runtime checks configured — `groundedness: True`, `streaming: True`, `citation: True`
**Rationale:** Groundedness check prevents the agent from using loosely-related knowledge base results to construct answers that don't directly address the patient's question. Citations surface which FAQ document the answer came from. Streaming improves perceived response speed.
**Date:** 2026-11-23
**Status:** Deployed ✅

---

### ADR-006: OTP Authentication for Transactional Actions
**Decision:** Transactional actions (create/edit/delete appointment, fetch prescription details) require OTP verification. The patient provides their email during the chat session; an OTP is sent to that email and must be verified before any transactional action is performed.
**Rationale:** No Experience Cloud community user licenses are available in the org, so patients cannot be authenticated portal users. The agent is accessible to all users (guests). FAQ subagent is available without authentication. Transactional actions require identity verification via OTP to protect patient data.
**Implications:**
- A new `auth_verification` subagent is needed to handle the OTP flow
- Patient identity is established mid-conversation via email + OTP, not at session start
- After OTP verification, the patient's Person Account is looked up via `PersonEmail`
- `ContactId` session variable will not resolve for guest users — identity is established post-OTP only
**Date:** 2026-11-25
**Status:** Decided — pending implementation ⏳

---

### ADR-007: Channels and Rich Messaging
**Decision:** Web chat (Messaging for Web) is the only channel in scope for v1. Voice modality and rich messaging response formats (choices, time picker, rich links, audio) are configured for future use.
**Routing:**
- **Inbound:** `Route_to_Patient_Support_Agent` Flow (RoutingType: Copilot) routes incoming sessions to the agent
- **Escalation:** `Route_to_Service_Reps` Flow (RoutingType: QueueBased) routes escalated sessions to the Messaging queue (`00Gg700001j85WMEAY`)
- Both flows use the `sfdc_livemessage` Messaging service channel
**Rich messaging formats available:** `messaging_choices`, `messaging_choices_with_images`, `messaging_rich_link`, `messaging_time_picker`, `messaging_audio`
**Date:** 2026-11-25
**Status:** Deployed ✅

---

## Pending Decisions
- `auth_verification` subagent design — OTP send/validate actions (Apex or Flow)
- Transactional subagent design — appointment and prescription actions
- Case creation on escalation (linked to PersonAccount + MessagingSession)
- Compliance guardrails (what should the agent never do or say?)
