# Patient Support Agent — Solution Overview

**GlobalHealth Patient Services · FDE Bootcamp Team 6**
Last updated: 2026-12-10

---

## The Problem

GlobalHealth serves millions of patients worldwide. Today, every patient question — no matter how routine — is handled by a human support agent. This creates three compounding problems:

- **High operational cost** — human agents spend the majority of their time answering the same questions repeatedly
- **Inconsistent answers** — different agents give different answers to the same question, eroding patient trust
- **Slow response times** — patients wait on hold or for a callback for answers that could be instant

---

## The Solution

A **Patient Support Agent** — an AI-powered chat assistant embedded in GlobalHealth's patient portal. Patients open a chat window, ask questions, and get instant responses. For personal health actions (appointments, prescriptions), the agent verifies identity via email OTP before proceeding. When the agent can't help, it hands off to a live support representative with full context.

---

## What the Agent Can Do (Live — v34)

### Available to all patients — no sign-in required

| Capability | Examples |
|---|---|
| **Insurance Benefits & Coverage** | "What's my deductible?", "What is an out-of-pocket maximum?", "Are preventive services covered?", "Does my plan cover emergency care?" |
| **Patient Portal & Account** | "How do I reset my portal password?", "How do I register?", "How long do lab results take?", "Can I message my doctor?" |
| **Doctor Search** | "Find a cardiologist near zip 90025", "Find Dr. David Kim", "Show me dermatologists" |

### Requires identity verification (OTP)

| Capability | How it works |
|---|---|
| **Book Appointment** | Search doctor by name/specialty/zip → select → check availability → confirm |
| **View Appointments** | Lists up to 5 upcoming appointments |
| **Modify Appointment** | Select from list → provide new date/time → confirm |
| **Cancel Appointment** | Select from list → confirm cancellation |
| **View Prescriptions** | Retrieves from Data Cloud (BigQuery) — medication name, status, prescriber, refills |
| **New Patient Registration** | Collects name → creates Person Account → links to chat session → continues to booking |

---

## How It Works — A Patient's Experience

### Insurance FAQ (unauthenticated)
```
Patient: "What is a deductible?"
Agent: Searches knowledge base → returns accurate answer with source citation
Patient satisfied → conversation ends or continues with more questions
```

### Booking an Appointment (authenticated)
```
Patient: "I want to book an appointment"
Agent: "Please provide your email address."
Patient: provides email → OTP sent
Patient: enters OTP → identity verified

[New patient]                          [Existing patient]
Agent: "You're not registered.         Agent: "What type of doctor are you
Would you like to sign up?"            looking for?"
Patient: Yes → provides name           Patient: "Cardiologist near 90025"
Agent: creates Person Account          Agent: shows matching doctors
         ↓                                      ↓
Agent: "Dr. David Kim is available    Patient selects doctor
on Dec 29 at 10am. Confirm?"          Agent: "Dec 29 at 10am — confirm?"
Patient: Yes → appointment booked     Patient: Yes → appointment booked
```

### Prescriptions (authenticated)
```
Patient: "What medications am I on?"
→ OTP verification → Data Cloud query → returns up to 5 prescriptions with
  medication name, status, prescribing doctor, start date, refills remaining

[Unregistered patient]
→ "You are not registered as a patient in our system.
   Would you like me to connect you with a support agent?"
```

---

## Why This Is Safe and Compliant

- **Grounded answers** — Every FAQ response comes from GlobalHealth's official PDF documents. If the answer isn't there, the agent says so.
- **PHI protection** — Einstein Trust Layer (Pattern Based masking) automatically masks names, dates of birth, insurance numbers, and medical details before any data reaches the AI model. HIPAA, GDPR, CCPA, COPPA compliant.
- **Clinical guardrail** — The agent can never provide medical advice, diagnoses, medication guidance, dosage information, or drug interactions.
- **Identity verification** — All personal health data (appointments, prescriptions) requires OTP verification. 3 failed attempts → automatic human handoff.
- **Emergency safety** — Every single escalation includes: *"If you are experiencing a medical emergency, please call 911 or go to your nearest emergency room."*
- **Human oversight always available** — Agent never traps a patient in an automated loop.

---

## Expected Business Impact

| Metric | Target |
|---|---|
| Reduction in inbound FAQ calls | 15–20% in Q1 |
| Reduction in manual agent escalations | Measurable decrease through FAQ deflection |
| Patient response time for common questions | Near-instant (vs. wait queue) |
| Answer consistency | 100% — grounded in official documentation |
| New patient registration | Fully automated — no human needed |
| Appointment management | 24/7 self-service — book, modify, cancel |

---

## Agentic Design Pattern

**Pattern 1: Interactive Messaging Client** (Salesforce Architect Agentic Patterns)

The agent uses a Router + Specialized Subagents architecture internally:

| Subagent | Responsibility |
|---|---|
| `agent_router` | Classifies intent via GPT56Luna + action descriptions |
| `patient_faq` | Insurance + portal knowledge base answers |
| `CustomerVerification` | Email OTP identity verification |
| `Find_Doctors` | Public doctor search (no auth required) |
| `Appointment_Management` | Book, view, modify, cancel appointments |
| `Prescription_Management` | View prescriptions from Data Cloud |
| `New_Patient_Intake` | Register new patients |
| `escalation` | Human handoff with case creation |

---

## The Road Ahead

**Q1 (delivered):** Full transactional agent live — booking, modification, cancellation, prescriptions, new patient registration, identity verification

**Next phase:** Multi-Agent Orchestration (A2A Pattern 9) — Prescriptions, Appointments, and Registration become independent agents connected via MuleSoft Anypoint Agent Fabric

**Long-term vision:** A Personal Health Navigator — proactive health reminders, care pathway guidance, integrated across all patient data systems

---

## Team

FDE Bootcamp — Team 6
Built on the Salesforce Agentforce platform
