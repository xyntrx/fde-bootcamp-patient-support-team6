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
    Patient([👤 Patient · Web Chat]) --> Router

    subgraph Router["🔀 agent_router · HyperClassifier"]
        direction LR
        R1["go_to_patient_faq"]
        R2["go_to_CustomerVerification"]
        R3["go_to_Appointment_Management"]
        R4["go_to_escalation"]
        R5["go_to_off_topic"]
        R6["go_to_ambiguous_question"]
    end

    %% ── Routing edges ────────────────────────────────────
    Router -->|General FAQ| FAQ
    Router -->|Transactional · unauthenticated| CV
    Router -->|Transactional · authenticated| AM
    Router -->|Human request / distress| ESC
    Router -->|Off-topic| OT
    Router -->|Vague / unclear| AQ

    %% ── Subagents ────────────────────────────────────────
    subgraph FAQ["📚 patient_faq"]
        direction TB
        FA1["AnswerQuestionsWithKnowledge"]
        FA2["go_to_escalation"]
    end

    subgraph CV["🔐 CustomerVerification"]
        direction TB
        CV1["Send_Email_Verification_Code"]
        CV2["VerifyCustomer"]
        CV3["Update_Messaging_Session_Contact"]
        CV4["Decrement_Max_Auth_Attempts_Counter"]
        CV5["Set_Email_Variable"]
        CV6["go_to_escalation  ·  3 failed OTPs"]
        CV7["go_to_agent_router  ·  verified"]
    end

    subgraph AM["📅 Appointment_Management"]
        direction TB
        AM1["Register_New_Patient"]
        AM2["Set_ContactId"]
        AM3["Set_CustomerType_To_Contact"]
        AM4["Find_Doctor"]
        AM5["Find_Doctor_Availability"]
        AM6["Check_Doctor_Availability"]
        AM7["Book_Appintment"]
        AM8["Get_Patient_Appointments"]
        AM9["Set_AppointmentId"]
        AM10["Modify_Appointment"]
        AM11["Cancel_Appointment"]
        AM12["Set_Selected_Doctor"]
        AM13["end_session  ·  declined sign-up"]
    end

    subgraph ESC["🆘 escalation"]
        direction TB
        ES1["Create_Escalation_Case"]
        ES2["escalate_to_human  ·  @utils.escalate"]
        ES3["go_to_patient_faq  ·  FAQ deflection"]
    end

    subgraph OT["🚫 off_topic"]
        direction TB
        OT1["Redirect · no actions"]
    end

    subgraph AQ["❓ ambiguous_question"]
        direction TB
        AQ1["Ask for clarification · no actions"]
    end

    %% ── Cross-subagent transitions ───────────────────────
    CV7 -->|route back| Router
    ES3 -->|deflect| FAQ

    %% ── Trust Layer ──────────────────────────────────────
    subgraph TL["🛡️  Einstein Trust Layer  ·  Applied to every prompt and response"]
        direction LR
        TL1["✅ Groundedness\nPrevents unsupported claims"]
        TL2["📎 Citations\nSurfaces KB source articles"]
        TL3["⚡ Streaming\nReal-time delivery"]
        TL4["🔒 Data Masking\nPII · HIPAA · GDPR\nCCPA · COPPA\nPattern-based"]
        TL5["⚕️ Clinical Guardrail\nNo medical advice\nNo diagnoses\nNo drug dosages"]
        TL6["🔑 OTP Security\nverificationCode filtered\nSalesforce IDs filtered"]
    end

    Patient -.->|All traffic| TL

    %% ── Styling ──────────────────────────────────────────
    classDef subagent fill:#dbeafe,stroke:#2563eb,color:#1e3a5f
    classDef action fill:#eff6ff,stroke:#93c5fd,color:#1e3a5f
    classDef trust fill:#fef3c7,stroke:#d97706,color:#78350f
    classDef entry fill:#d1fae5,stroke:#059669,color:#065f46

    class Router,FAQ,CV,AM,ESC,OT,AQ subagent
    class R1,R2,R3,R4,R5,R6 action
    class FA1,FA2 action
    class CV1,CV2,CV3,CV4,CV5,CV6,CV7 action
    class AM1,AM2,AM3,AM4,AM5,AM6,AM7,AM8,AM9,AM10,AM11,AM12,AM13 action
    class ES1,ES2,ES3 action
    class OT1,AQ1 action
    class TL,TL1,TL2,TL3,TL4,TL5,TL6 trust
    class Patient entry
```
