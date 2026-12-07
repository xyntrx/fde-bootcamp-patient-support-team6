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

---

## Agent & Subagent Architecture (v20 — with Einstein Trust Layer)

```mermaid
flowchart TD
    %% ── Entry ────────────────────────────────────────────
    Patient([👤 Patient\nWeb Chat]) --> Router

    subgraph Router["🔀 agent_router  |  HyperClassifier"]
        R1[Route by intent]
    end

    %% ── Subagents ────────────────────────────────────────
    Router -->|General FAQ| FAQ
    Router -->|Personal / transactional| CV
    Router -->|Explicit human request| ESC
    Router -->|Off-topic| OT
    Router -->|Vague / unclear| AQ
    Router -->|IsAuthenticated = true| AM

    subgraph FAQ["📚 patient_faq"]
        F1[AnswerQuestionsWithKnowledge\nPatient Support KB]
        F2{KB result?}
        F1 --> F2
        F2 -->|Found| F3[Return grounded answer]
        F2 -->|Not found| F4[Offer human transfer]
    end

    subgraph CV["🔐 CustomerVerification"]
        C1[Send_Email_Verification_Code]
        C2[VerifyCustomer]
        C3{Verified?}
        C4[Update_Messaging_Session_Contact]
        C5{Attempts left?}
        C1 --> C2 --> C3
        C3 -->|Yes| C4
        C3 -->|No| C5
        C5 -->|Yes — retry| C2
        C5 -->|No — locked| C6[Escalate]
    end

    subgraph AM["📅 Appointment_Management"]
        A0{New patient?}
        A1[Register_New_Patient]
        A2[Find_Doctor]
        A3[Find_Doctor_Availability\nCheck_Doctor_Availability]
        A4[Book_Appintment]
        A5[Get_Patient_Appointments]
        A6[Modify_Appointment]
        A7[Cancel_Appointment]
        A0 -->|Yes| A1 --> A2
        A0 -->|No| A2
        A2 --> A3 --> A4
        A2 --> A5 --> A6
        A5 --> A7
    end

    subgraph ESC["🆘 escalation"]
        E1{Urgent / medical?}
        E2[Ask: What is this about?]
        E3{FAQ-answerable?}
        E4[Create_Escalation_Case]
        E5[Transfer to human\n@utils.escalate]
        E1 -->|Yes| E4
        E1 -->|No| E2 --> E3
        E3 -->|Yes| FAQD[→ patient_faq]
        E3 -->|No| E4 --> E5
    end

    subgraph OT["🚫 off_topic"]
        O1[Redirect to supported topics]
    end

    subgraph AQ["❓ ambiguous_question"]
        Q1[Ask for clarification]
    end

    %% ── Post-verification routing ─────────────────────────
    C4 -->|go_to_agent_router| Router

    %% ── Trust Layer ──────────────────────────────────────
    subgraph TL["🛡️ Einstein Trust Layer"]
        direction LR
        TL1["✅ Groundedness\nBlocks unsupported claims"]
        TL2["📎 Citations\nSurfaces KB source articles"]
        TL3["⚡ Streaming\nReal-time response delivery"]
        TL4["🔒 Data Masking\nPII · HIPAA · GDPR · CCPA · COPPA\nPattern-based, applied to all prompts"]
        TL5["⚕️ Clinical Guardrail\nNo medical advice · No diagnoses\nNo drug interactions or dosages"]
        TL6["🔑 OTP Security\nverificationCode filtered from LLM\nEvent IDs filtered from LLM"]
    end

    Patient -.->|All requests pass through| TL

    %% ── Styling ──────────────────────────────────────────
    classDef subagent fill:#dbeafe,stroke:#2563eb,color:#1e3a5f
    classDef trust fill:#fef3c7,stroke:#d97706,color:#78350f
    classDef entry fill:#d1fae5,stroke:#059669,color:#065f46

    class Router,FAQ,CV,AM,ESC,OT,AQ subagent
    class TL,TL1,TL2,TL3,TL4,TL5,TL6 trust
    class Patient entry
```
