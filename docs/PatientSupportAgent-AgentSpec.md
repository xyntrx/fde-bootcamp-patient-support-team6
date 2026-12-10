# Agent Spec: PatientSupportAgent

**Version:** v34 (active in UAT)  
**Last updated:** 2026-12-10

---

## Purpose & Scope

A patient-facing Agentforce Service Agent that:
- Answers insurance benefits and patient portal questions grounded on the Patient Support Knowledge Base
- Verifies patient identity via OTP before accessing personal health records
- Books, views, modifies, and cancels appointments
- Retrieves prescriptions from Data Cloud
- Registers new patients (Person Account creation)
- Escalates to a human agent with Case creation when needed

---

## Behavioral Intent

- Route all requests via `agent_router` (GPT56Luna — description-based classification)
- FAQ responses grounded on the Patient Support Knowledge Base (`ragFeatureConfigId: ARFPC_1JDWK0000003rm94AA`) — KB covers insurance benefits and patient portal only
- Never fabricate medical, insurance, or clinical information
- Never provide clinical advice, diagnoses, medication guidance, or drug interactions
- Always show 911 message before escalation
- Einstein Trust Layer (Pattern Based masking) active — HIPAA, GDPR, CCPA, COPPA

---

## Subagent Architecture

| Subagent | Model | Posture | Availability |
|---|---|---|---|
| `agent_router` | GPT56Luna | Classifier | Always |
| `patient_faq` | Default | Agentic | Always |
| `CustomerVerification` | Default | Scripted | `IsAuthenticated == False` |
| `Find_Doctors` | Default | Agentic | Always (no auth) |
| `Appointment_Management` | Default | Agentic | `IsAuthenticated == True` |
| `Prescription_Management` | Default | Agentic | `IsAuthenticated == True AND CustomerType == "Contact"` |
| `New_Patient_Intake` | Default | Scripted | `IsAuthenticated == True` |
| `escalation` | Default | Scripted | Always |
| `off_topic` | Default | Scripted | Always |

---

## Subagent Map

```mermaid
graph TD
    R[agent_router<br/>GPT56Luna] -->|insurance/portal FAQ| F[patient_faq<br/>KB answer]
    R -->|personal action, unauthenticated| CV[CustomerVerification<br/>OTP flow]
    R -->|doctor search| FD[Find_Doctors<br/>public search]
    R -->|view/book/modify/cancel appt, authenticated| AM[Appointment_Management]
    R -->|view prescriptions, authenticated+registered| PM[Prescription_Management<br/>Data Cloud]
    R -->|human request / distress| E[escalation<br/>Case + transfer]
    R -->|off-topic| OT[off_topic]
    CV -->|verified| R
    AM -->|CustomerType blank| NPI[New_Patient_Intake<br/>register patient]
    NPI -->|registered| AM
    AM -->|AppointmentStatus set| R
    FD -->|doctor selected| R
    PM -->|after displaying| R
    F -->|after answering| R
```

---

## Router Action Descriptions (GPT56Luna uses these for classification)

| Action | Description | Gate |
|---|---|---|
| `go_to_patient_faq` | Insurance Benefits & Coverage OR Patient Portal & Account questions | None |
| `go_to_CustomerVerification` | Personal action intent — book, cancel, prescriptions, view appointments | `IsAuthenticated == False` |
| `go_to_Find_Doctors` | Search for a doctor by name, specialty, or zip | None |
| `go_to_Appointment_Management` | View, modify, cancel, or book an appointment | `IsAuthenticated == True` |
| `go_to_Prescription_Management` | View own prescriptions or medications | `IsAuthenticated == True AND CustomerType == "Contact"` |
| `go_to_escalation` | Explicit human request or urgent distress | None |
| `go_to_off_topic` | Completely unrelated to healthcare | None |

---

## Flow Actions

| Flow | Subagent | Purpose |
|---|---|---|
| `Send_Verification_Code_to_Patients` | CustomerVerification | Sends OTP to patient email via OWA |
| `SvcCopilotTmpl__VerifyCode` | CustomerVerification | Validates OTP code (system template) |
| `Verify_Patient_Code` | CustomerVerification | Custom verify patient code flow |
| `Update_Messaging_Session_Contact` | CustomerVerification | Links verified Contact to MessagingEndUser |
| `Find_Doctor` | Find_Doctors | Searches Doctor__c by name/specialty/zip |
| `Find_Doctor_Availability` | Appointment_Management | Returns available slots within a time window |
| `Book_Appointment` | Appointment_Management | Creates Event record |
| `Get_Patient_Appointments` | Appointment_Management | Returns up to 5 upcoming Events |
| `Modify_Appointment` | Appointment_Management | Updates Event start time |
| `Cancel_Appointment` | Appointment_Management | Deletes Event record |
| `Get_Patient_Prescriptions` | Prescription_Management | Queries Prescriptions__dlm (Data Cloud) |
| `Register_New_Patient_Flow` | New_Patient_Intake | Creates Person Account |
| `Create_Escalation_Case` | escalation | Creates Case linked to patient + session |
| `Route_to_Patient_Support_Agent` | channel | Routes new Messaging sessions to agent |
| `Route_to_Service_Reps` | channel/escalation | Routes escalated sessions to human queue |

---

## Prompt Templates

| Template | Subagent | Purpose |
|---|---|---|
| `Appointment_Booked` | Appointment_Management | Confirmation message after booking |

---

## State Variables

| Variable | Type | Default | Set By | Purpose |
|---|---|---|---|---|
| `EndUserId` | linked string | — | `@MessagingSession.MessagingEndUserId` | Messaging end user ID |
| `RoutableId` | linked string | — | `@MessagingSession.Id` | Session ID for routing |
| `IsAuthenticated` | mutable boolean | False | VerifyCustomer output | OTP verified in this session |
| `CustomerType` | mutable string | — | Send_Email_Verification_Code output | "Contact" if registered, blank if not |
| `ContactId` | mutable string | — | VerifyCustomer / Register_New_Patient | Patient's Salesforce Contact ID |
| `Patient_Email` | mutable string | — | Set_Email_Variable (CV) | Email patient provided |
| `AuthKey` | mutable string | — | Send_Email_Verification_Code → cleared | OTP authentication key |
| `MaxAuthAttempts` | mutable number | 3 | Decrement_Max_Auth_Attempts_Counter | OTP retry limit |
| `SelectedDoctor` | mutable string | — | Set_Selected_Doctor (Find_Doctors) | Doctor ID selected by patient |
| `AppointmentId` | mutable string | — | Book_Appintment / Set_AppointmentId | Event ID of appointment |
| `AppointmentStatus` | mutable string | — | Book/Modify/Cancel action outputs | Triggers AM exit to router |
| `First_Name` | mutable string | — | Set_First_Name (NPI) | New patient first name |
| `Last_Name` | mutable string | — | Set_Last_Name (NPI) | New patient last name |
| `VoiceCallId` | linked string | — | `@VoiceCall.Id` | Voice channel (future) |

---

## Runtime Configuration

| Setting | Value |
|---|---|
| `groundedness` | True |
| `streaming` | True |
| `citation` | True |
| `thought_chunks` | False |
| `reset_to_initial_node` | False |

---

## Agent Configuration

| Setting | Value |
|---|---|
| `developer_name` | `PatientSupportAgent` |
| `agent_type` | `AgentforceServiceAgent` |
| `router_model` | `model://sfdc_ai__DefaultGPT56Luna` |
| `rag_feature_config_id` | `ARFPC_1JDWK0000003rm94AA` |
| `citations_enabled` | True |
| Inbound routing | `Route_to_Patient_Support_Agent` Flow |
| Escalation routing | `Route_to_Service_Reps` Flow |
| Escalation message | *"If you are experiencing a medical emergency, please call 911 or go to your nearest emergency room immediately. One moment — I'm transferring you to a GlobalHealth support agent who can help."* |

---

## Knowledge Base

| Setting | Value |
|---|---|
| Library name | Patient Support Knowledge Base |
| RAG config ID | `ARFPC_1JDWK0000003rm94AA` |
| Documents | `FAQ_Insurance_Benefits_and_Coverage.pdf`, `FAQ_Patient_Portal_and_Account.pdf` |
| Out of scope | Appointment scheduling, prescription refill processes (handled transactionally) |

---

## Permission Sets (assigned to agent service user)

| Permission Set | Purpose |
|---|---|
| `PatientSupportAgent845906879_Permissions` | Doctor__c read, basic object access |
| `NextGen_1bYg7000000gcNREAY_Permissions` | Account/Contact read |
| `Patient_Support_Permissions` | Event CRUD, Account Create/Edit, PersonAccount RecordType |
