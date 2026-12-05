# Patient Support Agent — Flow Diagrams

## Full Process Flow (v3 — OTP Auth + Person Accounts)

Updated: 2026-11-30
Reflects: ADR-003 (agent architecture), ADR-004 (Person Accounts), ADR-006 (OTP auth), ADR-007 (routing flows)

```mermaid
flowchart TD
    A([Patient logs into\nExperience Cloud Portal\nPerson Account holder]) --> B[Opens Web Chat Widget\nEmbedded Service / Messaging for Web]

    B --> C[(MessagingSession created\nMessagingEndUser matched →\nPersonAccount via shadow Contact)]

    C --> D[Agentforce Service Agent activates\nVariables bound:\nEndUserId · RoutableId\nContactId shadow Contact of PersonAccount]

    D --> E[Welcome message shown]
    E --> F[agent_router receives message]

    F --> G{Explicit request\nfor human?}

    G -- Yes --> ESC1[escalation subagent]
    G -- No --> H[patient_faq subagent\nAnswerQuestionsWithKnowledge called\nKnowledge Base: ARFPC_1JDg7000006VyFlGAK]

    H --> I{Knowledge found\n+ groundedness check passes?}

    I -- Yes --> J[Answer returned to patient\nempathetic · plain language\ncitations shown]
    J --> K{Follow-up\nquestion?}
    K -- Yes --> H
    K -- No --> L([Session ends gracefully\nMessagingSession closed])

    I -- No --> M[Agent: 'I was unable to find\nthat information. Would you\nlike to speak with a human?']
    M --> N{Patient\nconfirms?}
    N -- No --> O[Offer to rephrase\nor try a different question]
    O --> H
    N -- Yes --> ESC1

    ESC1 --> ESC2['If you are experiencing a\nmedical emergency, please\ncall 911 or go to your\nnearest emergency room.'\n\nAcknowledge + warm handoff message]
    ESC2 --> ESC3[@utils.escalate fires]

    ESC3 --> ESC4[(Case created\nPersonAccount AccountId\nMessagingSession · Reason · Transcript)]

    ESC4 --> ESC5[Omni-Channel routes\nMessagingSession to\nhuman agent queue]
    ESC5 --> ESC6[Human agent accepts\nFull transcript visible\nCase + PersonAccount pre-loaded]
    ESC6 --> ESC7([Human agent resolves\nCase closed])

    style A fill:#e8f4fd,stroke:#0070d2
    style L fill:#e8f4fd,stroke:#0070d2
    style ESC7 fill:#e8f4fd,stroke:#0070d2
    style C fill:#fff3cd,stroke:#ff9800
    style ESC4 fill:#fff3cd,stroke:#ff9800
    style ESC3 fill:#fde8e8,stroke:#c23934
    style ESC2 fill:#fde8e8,stroke:#c23934
    style D fill:#e3f1e8,stroke:#2e844a
    style H fill:#e3f1e8,stroke:#2e844a
    style ESC1 fill:#e3f1e8,stroke:#2e844a
```

### Legend
- **Blue** — session start/end states
- **Yellow** — Salesforce records created (MessagingSession, Case)
- **Green** — Agentforce execution (agent activation, subagents)
- **Red** — escalation path (911 message + @utils.escalate)

### Notes
- Person Account replaces Contact/Account split — every patient is a single PersonAccount record
- `MessagingEndUser.ContactId` resolves to the PersonAccount's shadow Contact for authenticated users; null for guests
- Case creation (yellow, pending implementation) links to `AccountId` (PersonAccountId) for full patient context
- Human agent sees Case + PersonAccount pre-loaded
- Channel is web chat only; MessagingSession model supports future extension to SMS/WhatsApp
- Inbound routing: `Route_to_Patient_Support_Agent` Flow → Escalation routing: `Route_to_Service_Reps` Flow

---

## OTP Authentication Flow (v2 — Deployed 2026-12-02)

Covers transactional requests (appointments, prescriptions) that require patient identity verification.

```mermaid
flowchart TD
    A[Patient asks a transactional question\ne.g. 'Book an appointment' or\n'Show my prescriptions'] --> B[agent_router detects\ntransactional intent]
    B --> C[auth_verification subagent activates]
    C --> D[Agent asks: 'To help with that,\nI need to verify your identity.\nPlease provide your email address.']
    D --> E[Patient provides email]
    E --> F[OTP sent to email\nApex / Flow action]
    F --> G[Agent: 'A verification code has been\nsent to your email. Please enter it.']
    G --> H[Patient enters OTP]
    H --> I{OTP valid?}
    I -- No --> J[Agent: 'That code is incorrect.\nWould you like to try again?']
    J -->|retry| G
    J -->|max retries| ESC[escalation subagent]
    I -- Yes --> K[Person Account looked up\nvia PersonEmail]
    K --> L[Transactional subagent activates\nappointments · prescriptions]
    L --> M{Action completed?}
    M -- Yes --> N([Response returned to patient\nSession continues])
    M -- Out of scope --> ESC
    ESC --> O['Call 911 if emergency'\n@utils.escalate → Service Reps queue]

    style A fill:#e8f4fd,stroke:#0070d2
    style N fill:#e8f4fd,stroke:#0070d2
    style F fill:#fff3cd,stroke:#ff9800
    style K fill:#fff3cd,stroke:#ff9800
    style C fill:#e3f1e8,stroke:#2e844a
    style L fill:#e3f1e8,stroke:#2e844a
    style ESC fill:#fde8e8,stroke:#c23934
    style O fill:#fde8e8,stroke:#c23934
```

### Notes
- OTP auth uses `CustomerVerification` subagent — finalized and deployed 2026-12-03
- Flows: `Send_Verification_Code_to_Patients` (custom, overrides OOTB) + `SvcCopilotTmpl__VerifyCode` (OOTB)
- Email sent via `emailSimple` using OWA `ashish.tyagi@salesforce.com` (`0D2g70000007aErCAI`) — required because agent service user has no mailbox
- Retry tracking: `MaxAuthAttempts` starts at 3, decremented deterministically by `Decrement_Max_Auth_Attempts_Counter` on each failure
- When `MaxAuthAttempts == 0` → patient offered human transfer → escalation if confirmed
- `AuthKey` stored from `Send_Email_Verification_Code` output and passed explicitly to `VerifyCustomer` — no slot fill
- After successful verification: `go_to_agent_router` routes patient back to `agent_router` which directs to correct subagent
- `IsAuthenticated == True` gates `Appointment_Management` via `available when`
- OrgFarm `SingleEmail` daily limit is 15 — test in a sandbox for higher volumes
