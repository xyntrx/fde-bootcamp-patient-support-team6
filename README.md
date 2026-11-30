# Patient Support Agent — FDE Bootcamp Team 6

An AI-powered chat agent that helps patients get answers to common healthcare questions and connects them to a human agent when needed.

---

## What We're Building

A conversational AI agent embedded in a healthcare provider's web portal. Patients open a chat window, ask questions, and get instant answers — without waiting for a human agent. When the AI can't help, it safely hands off to a human.

**Q1 goal:** Reduce inbound support calls for common questions (insurance, appointments, prescriptions, portal access) by 15–20%.

---

## How It Works

### For a Patient

1. Patient opens the web chat on the portal
2. The AI agent greets them and asks how it can help
3. Patient asks a question (e.g. "How do I reschedule my appointment?")
4. Agent searches a curated knowledge base and responds with an accurate, empathetic answer
5. If the agent can't find an answer, it asks: *"Would you like to speak with a human agent?"*
6. If the patient says yes (or asks for a human directly), the agent shows a safety message:
   > *"If you are experiencing a medical emergency, please call 911 or go to your nearest emergency room immediately."*
   Then hands the conversation to a live support rep

### For Transactional Actions (v2 — coming soon)

For actions like booking an appointment or checking prescription details, the agent needs to verify who the patient is first:
1. Agent asks for the patient's email
2. A one-time passcode (OTP) is sent to that email
3. Patient enters the OTP in the chat
4. Agent verifies it, looks up the patient record, and performs the action

---

## What's in This Repo

```
force-app/
└── main/default/
    ├── aiAuthoringBundles/
    │   └── PatientSupportAgent/
    │       └── PatientSupportAgent.agent   ← The agent's brain (instructions, subagents, actions)
    └── flows/
        ├── Route_to_Patient_Support_Agent.flow-meta.xml  ← Routes new chats to the agent
        └── Route_to_Service_Reps.flow-meta.xml           ← Routes escalations to human agents
```

---

## Key Concepts (for non-Salesforce readers)

| Term | What it means |
|---|---|
| **Agentforce** | Salesforce's platform for building AI agents |
| **Agent Script (.agent file)** | The configuration file that defines the agent's behaviour, instructions, and routing logic |
| **Subagent** | A focused component of the agent with one responsibility (e.g. answer FAQs, escalate to human) |
| **Knowledge Base** | A library of FAQ documents the agent searches to find answers |
| **RAG (Retrieval Augmented Generation)** | The technique that grounds the AI's answers in the knowledge base, preventing it from making things up |
| **Einstein Trust Layer** | Salesforce's built-in privacy filter — masks patient PII/health data before it reaches the AI model |
| **Omni-Channel** | Salesforce's routing engine — directs incoming chats to the right agent (AI or human) |
| **Flow** | Salesforce's automation tool — used here to route incoming sessions and escalations |
| **Person Account** | How we store patient records — a single record combining personal + contact info |
| **MessagingSession** | The Salesforce record that tracks a live chat conversation |

---

## Compliance

- **HIPAA** — Patient health information is never sent to the AI model in plain text; masked by Einstein Trust Layer
- **GDPR / CCPA / COPPA** — Additional masking policies active for international patients, California residents, and minors
- Groundedness checking enabled — agent cannot fabricate answers not found in the knowledge base

---

## Org Details

| Setting | Value |
|---|---|
| Instance | `https://orgfarm-c0e12124ec.my.salesforce.com` |
| Alias | `fde-bootcamp` |
| Username | `ashish.tyagi@salesforce.com.fdebootcamp` |

---

## Developer Setup

```bash
# 1. Authenticate to the org
sf org login web --alias fde-bootcamp

# 2. Pull the latest agent and flows from the org
sf project retrieve start \
  --metadata "AiAuthoringBundle:PatientSupportAgent" \
  --metadata "Flow:Route_to_Patient_Support_Agent" \
  --metadata "Flow:Route_to_Service_Reps" \
  --target-org fde-bootcamp

# 3. Make changes locally, then deploy
sf project deploy start \
  --metadata "AiAuthoringBundle:PatientSupportAgent" \
  --target-org fde-bootcamp
```

> **Rule:** Always retrieve from the org before editing any file. The org is the source of truth.

---

## Further Reading

- [`../design.md`](../design.md) — Architecture decisions and rationale
- [`../Flowcharts.md`](../Flowcharts.md) — Process flow diagrams
- [`../PatientSupportAgent-AgentSpec.md`](../PatientSupportAgent-AgentSpec.md) — Detailed agent specification
- [`../business-use-case.md`](../business-use-case.md) — Full problem statement

---

## Team

FDE Bootcamp — Team 6
