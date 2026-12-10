# Patient Support Agent — FDE Bootcamp Team 6

An AI-powered chat agent that helps patients get answers to insurance and portal questions, verify their identity via OTP, book/modify/cancel appointments, view prescriptions, and escalate to a human agent when needed.

---

## What We're Building

A conversational AI agent embedded in a healthcare provider's web portal. Patients open a chat window, ask questions, and get instant personalised responses — without waiting for a human agent. When the AI can't help, it safely hands off to a human with full context.

**Q1 goal:** Reduce inbound support calls for common questions (insurance, appointments, prescriptions, portal access) by 15–20%.

---

## How It Works

### General Questions (no login required)
- Insurance benefits and coverage — deductibles, copays, prior auth, out-of-pocket max
- Patient portal and account — registration, password reset, lab results, proxy access
- Doctor search — find providers by name, specialty, or zip code

### Transactional Actions (OTP verification required)
1. Patient states their intent (e.g. "I want to book an appointment")
2. Agent asks for the patient's email address
3. A one-time passcode (OTP) is sent to that email via GlobalHealth Patient Services
4. Patient enters the OTP in the chat
5. Agent verifies identity, checks if the patient is registered, and proceeds:
   - **New patients** → offered to register (name collected → Person Account created)
   - **Registered patients** → access granted to appointments and prescriptions

### Supported Transactional Actions
| Action | Description |
|---|---|
| Book Appointment | Search doctor → select → check availability → confirm |
| View Appointments | List upcoming appointments |
| Modify Appointment | Select from list → reschedule |
| Cancel Appointment | Select from list → confirm cancellation |
| View Prescriptions | Fetch from Data Cloud (Prescriptions__dlm via BigQuery) |
| New Patient Registration | Collect name → create Person Account → link to chat session |

### Escalation
When the agent can't help or the patient explicitly asks for a human:
1. Agent gathers context (what do you need help with?)
2. Checks if it's an in-scope FAQ question — if yes, deflects to knowledge base
3. Otherwise: creates a Salesforce Case linked to the patient + shows 911 safety message → transfers to Omni-Channel queue

---

## Architecture

**Pattern:** Interactive Messaging Client (Salesforce Architect Pattern 1)  
**Router model:** DefaultGPT56Luna  
**Channel:** Messaging for Web (ECv2 / Enhanced Chat v2)

```
agent_router (GPT56Luna)
    ├── patient_faq          → knowledge base (insurance + portal)
    ├── CustomerVerification → OTP identity verification
    ├── Find_Doctors         → public doctor search (no auth)
    ├── Appointment_Mgmt     → book/view/modify/cancel (auth required)
    ├── Prescription_Mgmt    → Data Cloud prescriptions (auth + registered)
    ├── New_Patient_Intake   → patient registration
    ├── escalation           → human handoff + case creation
    └── off_topic            → polite redirect
```

---

## Repo Structure

```
force-app/main/default/
├── aiAuthoringBundles/PatientSupportAgent/
│   └── PatientSupportAgent.agent          ← Agent definition (v34 active)
├── flows/
│   ├── Book_Appointment.flow-meta.xml
│   ├── Cancel_Appointment.flow-meta.xml
│   ├── Modify_Appointment.flow-meta.xml
│   ├── Get_Patient_Appointments.flow-meta.xml
│   ├── Find_Doctor.flow-meta.xml
│   ├── Find_Doctor_Availability.flow-meta.xml
│   ├── Get_Patient_Prescriptions.flow-meta.xml
│   ├── Register_New_Patient_Flow.flow-meta.xml
│   ├── Send_Verification_Code_to_Patients.flow-meta.xml
│   ├── Verify_Patient_Code.flow-meta.xml
│   ├── SendVerificationEmail.flow-meta.xml
│   ├── Update_Messaging_Session_Contact.flow-meta.xml
│   ├── Create_Escalation_Case.flow-meta.xml
│   ├── Route_to_Patient_Support_Agent.flow-meta.xml
│   └── Route_to_Service_Reps.flow-meta.xml
├── classes/
│   ├── AppointmentSlotFinder.cls          ← Apex: availability slot logic
│   └── AppointmentSlotFinderTest.cls
├── objects/Doctor__c/                     ← Custom object: doctor records
├── genAiPromptTemplates/
│   └── Appointment_Booked.genAiPromptTemplate-meta.xml
├── permissionsets/
│   ├── PatientSupportAgent845906879_Permissions.permissionset-meta.xml
│   ├── NextGen_1bYg7000000gcNREAY_Permissions.permissionset-meta.xml
│   └── Patient_Support_Permissions.permissionset-meta.xml
├── aiEvaluationDefinitions/               ← Testing Center test suites
├── aiTestingDefinitions/                  ← NGT test suites
├── aiAgentScorerDefinitions/              ← NGT scorer definitions
├── cspTrustedSites/                       ← Content Security Policy
├── messagingChannels/                     ← Messaging for Web channels
├── EmbeddedServiceConfig/                 ← Chat widget configuration
└── serviceChannels/                       ← Omni-Channel service channels

docs/
├── design.md                              ← Architecture decisions (ADR-001 → ADR-029)
├── Flowcharts.md                          ← Process flow diagrams (7 Mermaid flows)
├── live-test-results.md                   ← Live test results from UAT
└── PatientSupportAgent-AgentSpec.md       ← Detailed agent specification

tests/
├── PatientSupportAgent-testing-center.yaml   ← Testing Center spec (32 TCs)
├── PatientSupportAgent_NGT_ConversationLevel_v2.csv  ← NGT conversation-level
└── PatientSupportAgent-ngt-turn-level.yaml   ← NGT turn-level spec
```

---

## Key Concepts

| Term | What it means |
|---|---|
| **Agentforce** | Salesforce's platform for building AI agents |
| **Agent Script (.agent file)** | Defines the agent's subagents, actions, routing, and instructions |
| **Subagent** | A focused component with one responsibility |
| **Knowledge Base** | FAQ PDFs (insurance + portal) the agent searches via RAG |
| **RAG** | Retrieval Augmented Generation — grounds answers in the KB |
| **Einstein Trust Layer** | Masks patient PII/PHI before it reaches the AI model |
| **Person Account** | How patient records are stored (Account + Contact combined) |
| **OTP verification** | Email-based identity verification before accessing personal data |
| **Data Cloud (DLM)** | `Prescriptions__dlm` — prescription data sourced from BigQuery |
| **AppointmentStatus** | Session variable set after booking/modify/cancel — triggers AM exit |

---

## Compliance

- **HIPAA** — PHI never sent to AI in plain text; masked by Einstein Trust Layer
- **GDPR / CCPA / COPPA** — Additional masking policies active
- **Groundedness** — Agent cannot fabricate answers not in the knowledge base
- **Clinical guardrail** — Agent can never provide medical advice, dosage guidance, or drug interactions
- **OTP gating** — All personal health data (appointments, prescriptions) requires verified identity

---

## Org Details

| Environment | Instance | Alias | Username |
|---|---|---|---|
| **Dev (OrgFarm)** | `https://orgfarm-c0e12124ec.my.salesforce.com` | `agent-script-recipes` | `ashish.tyagi@salesforce.com.fdebootcamp` |
| **UAT (Full Copy Sandbox)** | `https://orgfarm-c0e12124ec--uat.sandbox.my.salesforce.com` | `fde-bootcamp-uat` | `ashish.tyagi@salesforce.com.fdebootcamp.uat` |

> **Active development is in UAT.** The UAT sandbox is the source of truth.

---

## Developer Setup

### Prerequisites
- [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) (`sf` v2.x)
- Node.js 18+
- Access to the UAT sandbox org

### 1. Clone the repo

```bash
git clone https://github.com/xyntrx/fde-bootcamp-patient-support-team6.git
cd fde-bootcamp-patient-support-team6
```

### 2. Authenticate to UAT

```bash
sf org login web --alias fde-bootcamp-uat --instance-url https://orgfarm-c0e12124ec--uat.sandbox.my.salesforce.com
```

### 3. Pull latest metadata from UAT

> **Always retrieve before editing.** The org is the source of truth.

```bash
# Pull everything
sf project retrieve start \
  --metadata "AiAuthoringBundle:PatientSupportAgent" \
  --metadata "Flow:Book_Appointment" \
  --metadata "Flow:Cancel_Appointment" \
  --metadata "Flow:Modify_Appointment" \
  --metadata "Flow:Find_Doctor" \
  --metadata "Flow:Find_Doctor_Availability" \
  --metadata "Flow:Get_Patient_Appointments" \
  --metadata "Flow:Get_Patient_Prescriptions" \
  --metadata "Flow:Register_New_Patient_Flow" \
  --metadata "Flow:Send_Verification_Code_to_Patients" \
  --metadata "Flow:Verify_Patient_Code" \
  --metadata "Flow:Update_Messaging_Session_Contact" \
  --metadata "Flow:Create_Escalation_Case" \
  --target-org fde-bootcamp-uat

# Or pull everything at once
sf project retrieve start --source-dir force-app --target-org fde-bootcamp-uat
```

### 4. Make changes locally, then deploy

```bash
# Deploy agent only
sf project deploy start \
  --source-dir force-app/main/default/aiAuthoringBundles/PatientSupportAgent \
  --target-org fde-bootcamp-uat

# Deploy a specific flow
sf project deploy start \
  --metadata "Flow:Book_Appointment" \
  --target-org fde-bootcamp-uat
```

### 5. Test the agent live

```bash
# Start a preview session (uses real flows and real data)
sf agent preview start \
  --authoring-bundle PatientSupportAgent \
  --use-live-actions \
  --target-org fde-bootcamp-uat

# Send a message
sf agent preview send \
  --session-id <SESSION_ID> \
  --authoring-bundle PatientSupportAgent \
  --utterance "What is a deductible?" \
  --target-org fde-bootcamp-uat

# End the session
sf agent preview end \
  --session-id <SESSION_ID> \
  --authoring-bundle PatientSupportAgent \
  --target-org fde-bootcamp-uat
```

### 6. Run test suites

```bash
# Deploy and run Testing Center suite
sf agent test create \
  --spec tests/PatientSupportAgent-testing-center.yaml \
  --api-name PatientSupportAgent_SmokeTests \
  --target-org fde-bootcamp-uat \
  --force-overwrite

sf agent test run \
  --api-name PatientSupportAgent_SmokeTests \
  --wait 10 \
  --target-org fde-bootcamp-uat
```

### 7. Check agent version

```bash
# See all deployed versions
sf data query \
  --query "SELECT Status, VersionNumber FROM BotVersion WHERE BotDefinition.DeveloperName='PatientSupportAgent' ORDER BY VersionNumber DESC" \
  --target-org fde-bootcamp-uat
```

---

## State Variables

| Variable | Type | Purpose |
|---|---|---|
| `IsAuthenticated` | boolean | OTP verified in this session |
| `CustomerType` | string | "Contact" if registered, blank if not |
| `ContactId` | string | Patient's Salesforce Contact ID |
| `Patient_Email` | string | Email the patient provided |
| `AuthKey` | string | OTP key (cleared after verification) |
| `MaxAuthAttempts` | number = 3 | OTP retry limit |
| `SelectedDoctor` | string | Doctor ID chosen in Find_Doctors |
| `AppointmentId` | string | Event ID of selected/booked appointment |
| `AppointmentStatus` | string | Status of last appointment operation (triggers AM exit) |
| `First_Name` / `Last_Name` | string | New patient name (set during NPI) |

---

## Further Reading

- [`docs/design.md`](docs/design.md) — Architecture decisions (ADR-001 → ADR-029)
- [`docs/Flowcharts.md`](docs/Flowcharts.md) — Process flow diagrams
- [`docs/live-test-results.md`](docs/live-test-results.md) — Live test results
- [`docs/PatientSupportAgent-AgentSpec.md`](docs/PatientSupportAgent-AgentSpec.md) — Agent specification
- [`docs/business-use-case.md`](docs/business-use-case.md) — Full problem statement

---

## Team

FDE Bootcamp — Team 6
