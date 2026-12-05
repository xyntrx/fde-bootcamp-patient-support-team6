# Agent Spec: PatientSupportAgent

## Purpose & Scope

A patient-facing Agentforce Service Agent that answers common healthcare FAQs
grounded on the Patient Support Knowledge Base. It handles questions about
insurance benefits, appointment scheduling, prescription refills, and patient
portal access.

For transactional actions (appointments, prescriptions), the agent verifies
patient identity via OTP before proceeding. Escalates to a human agent when
the question is out of scope or the patient requests it.

---

## Behavioral Intent

- Answer patient questions using the OOTB `AnswerQuestionsWithKnowledge` action
  grounded on the Patient Support Knowledge Base (libraryId: `1JDg7000006VyFlGAK`,
  ragFeatureConfigId: `ARFPC_1JDg7000006VyFlGAK`).
- Respond in empathetic, plain language — no clinical jargon unless quoting
  the knowledge base directly.
- Never fabricate medical, insurance, or clinical information. If the knowledge
  base returns no answer, say so clearly and ask the patient if they'd like to
  be transferred to a human agent.
- Always show the 911 safety message before any escalation to a human agent,
  regardless of the reason for escalation.
- Einstein Trust Layer (Pattern Based masking) is active — PII/PHI in patient
  free-text is masked before reaching the LLM.
- **v1 FAQ scope (no auth required):** insurance benefits, appointment scheduling,
  prescription refills, patient portal access.
- **v2 Transactional scope (OTP required):** create/edit/delete appointments,
  fetch prescription details. Patient provides email → OTP sent → verified →
  Person Account looked up via `PersonEmail` → transactional actions unlocked.

---

## Subagent Posture

| Subagent | Posture | Why | Deterministic Controls |
|---|---|---|---|
| `agent_router` (start_agent) | HyperClassifier | Routes based on action descriptions — not LLM reasoning | `go_to_CustomerVerification` available when `IsAuthenticated == False`; `go_to_Appointment_Management` available when `IsAuthenticated == True` |
| `patient_faq` | Agentic | Model judges when knowledge search answers the question | Escalation is model-guided |
| `CustomerVerification` | Scripted | Fixed 3-step OTP flow — collect email, send OTP, validate | Escalates after 3 failed attempts; never resends code |
| `Appointment_Management` | Agentic | Handles booking, rescheduling, cancellation | Only available when `IsAuthenticated == True` |
| `off_topic` | Scripted | Redirects without answering | Never answers general knowledge questions |
| `ambiguous_question` | Scripted | Prompts for clarification | Never invokes actions |
| `escalation` | Scripted | 911 message + `@utils.escalate` | None |

---

## Subagent Map

```mermaid
%%{init: {'theme':'neutral'}}%%
graph TD
    R[start_agent<br/>agent_router] -->|FAQ question| F[patient_faq<br/>AnswerQuestionsWithKnowledge]
    R -->|explicit human request| E[escalation<br/>@utils.escalate]
    F -->|no answer / patient confirms| E
    R -->|transactional request v2| A[auth_verification<br/>OTP flow]
    A -->|verified| T[transactional<br/>appointments · prescriptions]
    T -->|out of scope| E
```

---

## Variables

| Variable | Type | Source / Default | Notes |
|---|---|---|---|
| `EndUserId` | linked string | `@MessagingSession.MessagingEndUserId` | Messaging End User ID |
| `RoutableId` | linked string | `@MessagingSession.Id` | Messaging Session ID — used for Omni-Channel routing |
| `ContactId` | linked string | `@MessagingEndUser.ContactId` | Resolves only for authenticated users; null for guests |
| `VoiceCallId` | linked string | `@VoiceCall.Id` | Voice channel support (future) |
| `IsAuthenticated` | mutable boolean | `false` | Set to `true` after successful OTP verification. Gates `Appointment_Management` subagent. |
| `Patient_Email` | mutable string | — | Captured from patient's message via `Set_Email_Variable` |
| `VerificationMessage` | mutable string | — | Display text from `Send_Email_Verification_Code` output — shown to patient verbatim |
| `VerificationCode` | mutable string | — | OTP code (filtered from agent — not shown to patient) |
| `CustomerType` | mutable string | — | `"Contact"` or `""` — set from `Send_Email_Verification_Code` and `VerifyCustomer` output |
| `AuthKey` | mutable string | — | `authenticationKey` from `Send_Email_Verification_Code`, passed explicitly to `VerifyCustomer` |
| `MaxAuthAttempts` | mutable number | `3` | Retry counter decremented on each failed OTP attempt. Escalates to human when reaches `0`. |

---

## Actions

### AnswerQuestionsWithKnowledge (patient_faq subagent)

- **Target:** `standardInvocableAction://streamKnowledgeSearch`
- **Status:** EXISTS (OOTB platform action)
- **Source:** `EmployeeCopilot__AnswerQuestionsWithKnowledge`

#### Inputs

| Name | Type | Required | Source |
|---|---|---|---|
| `query` | string | Yes | Slot-fill from user utterance (`...`) |
| `ragFeatureConfigId` | string | No | `@knowledge.rag_feature_config_id` default |
| `citationsUrl` | string | No | `@knowledge.citations_url` default |
| `citationsEnabled` | boolean | No | `@knowledge.citations_enabled` default |

#### Outputs

| Name | Type | Visible to User? | Notes |
|---|---|---|---|
| `knowledgeSummary` | object | Yes | Rich-text summary returned to patient |
| `citationSources` | object | No | Internal citation data for grounding |

---

### escalate (escalation subagent)

- **Target:** `@utils.escalate` (platform built-in)
- **Status:** EXISTS (OOTB)
- **Routing:** `Route_to_Service_Reps` Flow → Messaging queue (`00Gg700001j85WMEAY`)

Always preceded by the 911 safety message and a warm handoff acknowledgement.

---

## Action Invocation Strategy

| Action | Subagent | Invocation Mode | Why |
|---|---|---|---|
| `AnswerQuestionsWithKnowledge` | `patient_faq` | Planner slot-fill (`with query = ...`) | LLM judges when a patient question warrants a knowledge search |
| `go_to_escalation` | `patient_faq` | `@utils.transition to @subagent.escalation` | LLM judges when escalation is warranted |
| `escalate` | `escalation` | `@utils.escalate` unconditional | Escalation subagent has one job — hand off |

---

## Runtime Configuration

| Setting | Value | Why |
|---|---|---|
| `groundedness` | True | Prevents loosely-related KB results from being used as answers |
| `streaming` | True | Improves perceived response speed |
| `citation` | True | Shows source FAQ document alongside answer |
| `thought_chunks` | False | Internal reasoning hidden from patient |
| `reset_to_initial_node` | False | Session state preserved across turns |

---

## Agent Configuration

- **developer_name:** `PatientSupportAgent`
- **agent_label:** `Patient Support Agent`
- **agent_type:** `AgentforceServiceAgent` — customer-facing channel (patient interactions)
- **access.default_agent_user:** `agentforce_service_agent2.sf4e6prvi7zd.vgto8ljokjye@orgfarm.salesforce.com`
- **Knowledge grounding:**
  - `rag_feature_config_id: "ARFPC_1JDg7000006VyFlGAK"`
  - `citations_enabled: True`
  - `citations_url: ""`
- **Inbound routing:** `Route_to_Patient_Support_Agent` Flow
- **Escalation routing:** `Route_to_Service_Reps` Flow
- **Welcome message:** `"Hello! I'm your Patient Support Assistant. I can help you with questions about your insurance benefits, appointments, prescriptions, and your patient portal. How can I help you today?"`
- **Error message:** `"I'm sorry, something went wrong on my end. Please try again or call Member Services at 1-800-555-0100 for immediate assistance."`
