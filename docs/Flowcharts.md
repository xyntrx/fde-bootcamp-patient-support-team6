# Patient Support Agent — Flow Diagrams

Updated: 2026-12-10
Reflects: ADR-003 through ADR-029 — full multi-subagent architecture with OTP auth, appointment management, prescriptions, new patient intake, and GPT56Luna router.

---

## 1. Agent Router — Top-Level Routing

```mermaid
flowchart TD
    A([Patient opens web chat]) --> B[agent_router\nGPT56Luna]

    B --> FAQ[patient_faq\nInsurance & Coverage\nPortal & Account]
    B --> CV[CustomerVerification\nOTP flow]
    B --> FD[Find_Doctors\nPublic search]
    B --> AM[Appointment_Management\nIsAuthenticated=True]
    B --> PM[Prescription_Management\nIsAuthenticated=True\nCustomerType=Contact]
    B --> ESC[escalation]
    B --> OT[off_topic]

    CV --> |verified| B

    style B fill:#e3f1e8,stroke:#2e844a
    style CV fill:#fff3cd,stroke:#ff9800
    style AM fill:#e8f4fd,stroke:#0070d2
    style PM fill:#e8f4fd,stroke:#0070d2
    style FD fill:#e8f4fd,stroke:#0070d2
    style FAQ fill:#e3f1e8,stroke:#2e844a
    style ESC fill:#fde8e8,stroke:#c23934
```

---

## 2. OTP Verification Flow

```mermaid
flowchart TD
    A([Patient sends personal request]) --> B[CustomerVerification]
    B --> C{Patient_Email\nset?}
    C -- No --> D[Ask for email]
    D --> E[Set_Email_Variable]
    E --> F[Send_Email_Verification_Code\nSets AuthKey · CustomerType · ContactId]
    C -- Yes --> F
    F --> G[Patient enters OTP code]
    G --> H[VerifyCustomer\nSets IsAuthenticated\nClears AuthKey\nRuns Update_Messaging_Session_Contact]
    H --> I{IsAuthenticated?}
    I -- Yes --> J[go_to_agent_router]
    I -- No --> K[Decrement MaxAuthAttempts]
    K --> L{Attempts\nremaining?}
    L -- Yes --> G
    L -- No --> M[go_to_escalation]

    style H fill:#e3f1e8,stroke:#2e844a
    style M fill:#fde8e8,stroke:#c23934
```

---

## 3. Appointment Booking — Existing Patient

```mermaid
flowchart TD
    A([I want to book]) --> CV[CustomerVerification\nOTP]
    CV --> R[agent_router]
    R --> FD[Find_Doctors\nSearch by name/specialty/zip\nSelect doctor\nSet_Selected_Doctor]
    FD --> AM[Appointment_Management\nCheck CustomerType]
    AM --> |Contact| B[Find_Doctor_Availability\nBook_Appintment\nAppointmentStatus=SUCCESS]
    B --> R2[go_to_router]

    style CV fill:#fff3cd,stroke:#ff9800
    style FD fill:#e8f4fd,stroke:#0070d2
    style AM fill:#e8f4fd,stroke:#0070d2
```

---

## 4. Appointment Booking — New Patient

```mermaid
flowchart TD
    A([I want to book]) --> CV[CustomerVerification\nOTP\nCustomerType=blank]
    CV --> R[agent_router]
    R --> AM[Appointment_Management\nCustomerType blank?]
    AM --> |Yes| NPI[New_Patient_Intake\nAsk to sign up\nCollect First+Last name\nSet_First_Name · Set_Last_Name\nRegister_New_Patient\nContactId set]
    NPI --> AM2[Appointment_Management\nCustomerType=Contact]
    AM2 --> FD[go_to_Find_Doctors\nSearch doctor\nBook_Appintment\nAppointmentStatus=SUCCESS]
    FD --> R2[go_to_router]

    style CV fill:#fff3cd,stroke:#ff9800
    style NPI fill:#fff3cd,stroke:#ff9800
    style AM fill:#e8f4fd,stroke:#0070d2
    style FD fill:#e8f4fd,stroke:#0070d2
```

---

## 5. Prescription Flow

```mermaid
flowchart TD
    A([What medications am I on?]) --> CV[CustomerVerification\nOTP]
    CV --> R[agent_router]
    R --> |CustomerType=Contact| PM[Prescription_Management\nGet_Prescriptions\nData Cloud: Prescriptions__dlm]
    R --> |CustomerType=blank| MSG[Router responds inline:\n'Not registered — want a support agent?']
    PM --> |Results| DISP[Display up to 5 prescriptions\nmedication · status · prescriber · refills]
    DISP --> R2[go_to_router]
    MSG --> |Yes| ESC[escalation]

    style CV fill:#fff3cd,stroke:#ff9800
    style PM fill:#e8f4fd,stroke:#0070d2
    style ESC fill:#fde8e8,stroke:#c23934
```

---

## 6. Modify / Cancel Appointment

```mermaid
flowchart TD
    A([I want to reschedule/cancel]) --> CV[CustomerVerification\nOTP]
    CV --> R[agent_router]
    R --> AM[Appointment_Management]
    AM --> GAP[Get_Patient_Appointments\nList up to 5 appointments]
    GAP --> SEL[Patient selects appointment\nSet_AppointmentId]
    SEL --> MOD{Modify or Cancel?}
    MOD -- Modify --> MA[Modify_Appointment\nAppointmentStatus=UPDATED]
    MOD -- Cancel --> CA[Cancel_Appointment\nAppointmentStatus=CANCELLED]
    MA --> R2[go_to_router]
    CA --> R2

    style CV fill:#fff3cd,stroke:#ff9800
    style AM fill:#e8f4fd,stroke:#0070d2
```

---

## 7. Escalation Flow

```mermaid
flowchart TD
    A([Patient requests human\nor expresses distress]) --> ESC[escalation]
    ESC --> URG{Medical\nemergency?}
    URG -- Yes --> T[Transfer immediately\n911 message shown]
    URG -- No --> CTX[Ask one context question\nWhat is this about?]
    CTX --> DEF{In-scope FAQ\nquestion?}
    DEF -- Insurance/Portal --> FAQ[go_to_patient_faq]
    DEF -- No --> CASE[Create_Escalation_Case\nCase linked to ContactId\nand MessagingSession]
    CASE --> UE[@utils.escalate\nOmni-Channel → Service Reps queue]
    T --> UE

    style ESC fill:#fde8e8,stroke:#c23934
    style UE fill:#fde8e8,stroke:#c23934
    style CASE fill:#fff3cd,stroke:#ff9800
```

---

## State Variables Summary

| Variable | Type | Set By | Purpose |
|---|---|---|---|
| `IsAuthenticated` | mutable boolean | VerifyCustomer | OTP verified in this session |
| `CustomerType` | mutable string | Send_Email_Verification_Code | "Contact" if registered, blank if not |
| `ContactId` | mutable string | VerifyCustomer / Register_New_Patient | Patient's Salesforce Contact ID |
| `Patient_Email` | mutable string | Set_Email_Variable | Email patient provided |
| `AuthKey` | mutable string | Send_Email_Verification_Code → cleared on verify | OTP key for verification |
| `MaxAuthAttempts` | mutable number = 3 | Decrement_Max_Auth_Attempts_Counter | OTP retry limit |
| `SelectedDoctor` | mutable string | Set_Selected_Doctor | Doctor ID chosen in Find_Doctors |
| `AppointmentId` | mutable string | Book_Appintment / Set_AppointmentId | Event ID of selected/booked appointment |
| `AppointmentStatus` | mutable string | Book_Appintment / Modify_Appointment / Cancel_Appointment | Status of last appointment operation — triggers AM exit to router |
| `First_Name` | mutable string | Set_First_Name (NPI) | New patient first name |
| `Last_Name` | mutable string | Set_Last_Name (NPI) | New patient last name |
| `EndUserId` | linked string | @MessagingEndUser.Id | Messaging session end user |
| `RoutableId` | linked string | @MessagingSession.Id | Messaging session ID |
