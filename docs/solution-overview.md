# Patient Support Agent — Solution Overview

**GlobalHealth Patient Services · FDE Bootcamp Team 6**
Last updated: 2026-11-30

---

## The Problem

GlobalHealth serves millions of patients worldwide. Today, every patient question — no matter how routine — is handled by a human support agent. This creates three compounding problems:

- **High operational cost** — human agents spend the majority of their time answering the same questions repeatedly: "How do I schedule an appointment?", "What does my insurance cover?", "How do I refill my prescription?"
- **Inconsistent answers** — different agents give different answers to the same question, creating confusion and eroding patient trust
- **Slow response times** — patients wait on hold or for a callback for answers that could be instant

---

## The Solution

We are building a **Patient Support Agent** — an AI-powered chat assistant embedded directly in GlobalHealth's patient portal.

Patients open a chat window and ask their question in plain language. The agent responds instantly with accurate, empathetic answers drawn from GlobalHealth's own official documentation. No hold times. No callbacks. Consistent answers, every time.

When the agent cannot help — or when a patient simply wants to speak with a person — it immediately connects them to a live support representative, with full context already handed over.

---

## What the Agent Can Do

### Available to all patients — no sign-in required

| Topic | Example Questions |
|---|---|
| **Insurance Benefits** | "What's my deductible?", "Is my specialist visit covered?", "What's my out-of-pocket maximum?" |
| **Appointment Scheduling** | "How do I book an appointment?", "What's your cancellation policy?", "Can I request a specific doctor?" |
| **Prescription Refills** | "How do I refill my medication?", "Can I get a 90-day supply?", "What if my drug isn't covered?" |
| **Patient Portal** | "How do I reset my password?", "How do I view my lab results?", "How do I add a family member?" |

### Coming soon — with identity verification

For actions that require access to a patient's personal health record (booking a specific appointment, viewing prescription details), the agent will verify the patient's identity via a one-time passcode sent to their email — keeping sensitive data secure without requiring a full portal login.

---

## How It Works — A Patient's Experience

```
Patient opens chat on the portal
        ↓
"Hello! I'm your Patient Support Assistant.
How can I help you today?"
        ↓
Patient asks: "How do I request a prescription refill?"
        ↓
Agent searches GlobalHealth's FAQ library instantly
        ↓
Agent responds with accurate, cited answer in plain language
        ↓
Patient satisfied → conversation ends
        OR
Patient asks something outside the agent's knowledge
        ↓
Agent: "I wasn't able to find that information.
Would you like to speak with a human agent?"
        ↓
Patient confirms → Agent displays:
"If you are experiencing a medical emergency,
please call 911 or go to your nearest emergency room."
        ↓
Live support representative takes over —
with the full conversation already in front of them
```

---

## Why This Is Safe and Compliant

Healthcare is one of the most regulated industries in the world. We built compliance into the foundation:

- **The agent never makes things up.** Every answer is grounded in GlobalHealth's official FAQ documents. If the answer isn't in those documents, the agent says so and offers a human handoff.
- **Patient data is protected.** A built-in privacy layer (Einstein Trust Layer) automatically detects and masks sensitive health information — names, dates of birth, insurance numbers, medical details — before any data reaches the AI model. This applies to HIPAA, GDPR, CCPA, and COPPA regulations.
- **Emergency safety first.** Every single escalation to a human agent — regardless of the reason — includes a prompt reminding the patient to call 911 if they are experiencing a medical emergency.
- **Human oversight is always available.** The agent is designed to escalate gracefully. It never traps a patient in an automated loop.

---

## Expected Business Impact

| Metric | Target |
|---|---|
| Reduction in inbound FAQ calls | 15–20% in Q1 |
| Reduction in manual agent escalations | Measurable decrease |
| Patient response time for common questions | Near-instant (vs. wait queue) |
| Answer consistency | 100% — grounded in official documentation |

---

## The Road Ahead

**Q1 (now):** FAQ agent live on web chat — insurance, appointments, prescriptions, portal

**Next phase:** Transactional actions with identity verification — book appointments, view prescriptions, manage account details

**Long-term vision:** A Personal Health Navigator — proactive health reminders, prescription management, care pathway guidance, integrated across all patient data systems

---

## Team

FDE Bootcamp — Team 6
Built on the Salesforce Agentforce platform
