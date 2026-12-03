# Agent Spec: Appointment Management Agent

## 1. Agent Purpose

The **Appointment Management Agent** is a specialized subagent within the PatientSupportAgent system that handles all appointment-related operations for patients. It streamlines the process of booking, checking, and finding available appointment slots with healthcare providers.

## 2. Agent Type & Access

- **Agent Type**: Service Agent (subagent/topic)
- **Parent Agent**: PatientSupportAgent
- **Access Pattern**: Invoked as a topic/capability from the main PatientSupportAgent
- **Default Agent User**: Inherits from PatientSupportAgent (Einstein Agent User)

## 3. User Outcomes

### Primary Outcomes
1. **Book a new appointment** - Patient successfully schedules an appointment with a doctor
2. **Check doctor availability** - Patient verifies if a specific doctor is available at a desired time
3. **Find available doctors** - Patient discovers available doctors by specialty and time preferences

### Success Criteria
- Clear, conversational responses
- Accurate availability information
- Successful appointment bookings
- Graceful error handling for unavailable slots
- Appropriate escalation for complex cases

## 4. Use Cases

### UC1: Book Appointment (Happy Path)
**User Intent**: "I want to book an appointment with Dr. Smith"
**Flow**:
1. Agent greets and confirms booking intent
2. Collects required information: patient details, doctor, date/time preference
3. Invokes `Book_Appointment` Flow
4. Confirms booking success with appointment details
5. Offers additional help

**Example Conversation**:
```
User: I want to book an appointment with Dr. Smith
Agent: I'd be happy to help you book an appointment with Dr. Smith. 
       What date and time would work best for you?
User: Next Tuesday at 2pm
Agent: [Invokes Book_Appointment Flow]
       Great! I've successfully booked your appointment with Dr. Smith 
       on Tuesday, December 10th at 2:00 PM. Is there anything else I can help you with?
```

### UC2: Check Doctor Availability
**User Intent**: "Is Dr. Johnson available on Friday afternoon?"
**Flow**:
1. Collects doctor name and desired time
2. Invokes `Check_Doctor_Availability` Flow
3. Returns availability status
4. Offers to book if available

### UC3: Find Available Doctors by Specialty
**User Intent**: "I need a cardiologist this week"
**Flow**:
1. Collects specialty and time preferences
2. Invokes `Find_Doctor_Availability` Flow
3. Presents available options
4. Offers to book with selected doctor

### UC4: Handle Unavailable Slots
**User Intent**: User requests time that's unavailable
**Flow**:
1. Check availability
2. Inform patient slot is not available
3. Suggest alternative times or doctors
4. Offer to search again

### UC5: Error Handling
**Scenarios**:
- Flow execution fails
- Invalid doctor name
- System error
**Response**: Apologize, explain issue, offer alternative or escalation

## 5. Subagent Graph

```mermaid
graph TD
    PSA[PatientSupportAgent] -->|Topic: Appointments| AM[Appointment_Management]
    AM -->|start_agent| Actions
    Actions -->|Book| BookFlow[Book_Appointment Flow]
    Actions -->|Check| CheckFlow[Check_Doctor_Availability Flow]
    Actions -->|Find| FindFlow[Find_Doctor_Availability Flow]
```

**Structure**:
- **Single subagent**: `start_agent` (focused agent, all logic in one execution block)
- **No router needed**: Simple, task-focused agent
- **Actions**: Three Flow invocations

## 6. Actions

### Action 1: Book_Appointment
- **Type**: Autolaunched Flow
- **API Name**: `Book_Appointment`
- **Purpose**: Creates a new appointment record
- **Inputs**:
  - `patientId` (Text) - Patient Contact ID
  - `doctorId` (Text) - Doctor ID
  - `appointmentDate` (DateTime) - Desired date/time
  - `specialty` (Text, optional) - Medical specialty
- **Outputs**:
  - `appointmentId` (Text) - Created appointment record ID
  - `success` (Boolean) - Whether booking succeeded
  - `message` (Text) - Confirmation or error message

### Action 2: Check_Doctor_Availability
- **Type**: Autolaunched Flow
- **API Name**: `Check_Doctor_Availability`
- **Purpose**: Checks if a specific doctor is available
- **Inputs**:
  - `doctorId` (Text) - Doctor ID or name
  - `requestedDate` (DateTime) - Desired date/time
- **Outputs**:
  - `isAvailable` (Boolean) - Doctor availability status
  - `availableSlots` (Text) - Alternative time slots if unavailable
  - `message` (Text) - Availability details

### Action 3: Find_Doctor_Availability
- **Type**: Autolaunched Flow
- **API Name**: `Find_Doctor_Availability`
- **Purpose**: Finds available doctors by specialty and timeframe
- **Inputs**:
  - `specialty` (Text) - Medical specialty (e.g., "Cardiology")
  - `preferredDate` (DateTime, optional) - Desired date range
  - `timePreference` (Text, optional) - Morning/Afternoon/Evening
- **Outputs**:
  - `availableDoctors` (Text) - List of available doctors (JSON or formatted)
  - `count` (Number) - Number of doctors found
  - `message` (Text) - Results summary

## 7. Variables

### Conversation Variables
- **patientContext** (Text) - Patient ID or contact info (inherited from parent)
- **selectedDoctor** (Text) - Doctor chosen for booking
- **selectedDateTime** (DateTime) - Chosen appointment time
- **specialty** (Text) - Medical specialty filter

**Lifecycle**: Variables populated during conversation, used for action inputs, cleared after agent completion

## 8. Subagent Posture

### start_agent (Appointment Management)
- **Posture**: **Agentic** (70% model, 30% deterministic)
- **Reasoning**:
  - Natural language flexibility for understanding patient preferences
  - Semantic interpretation of "next Tuesday," "morning," specialties
  - Conversational error recovery
  - BUT: Deterministic gates for action invocation (must have required data)

**Deterministic Controls**:
- Required field validation before invoking Flows
- Action result interpretation (success/failure branching)
- Error state handling

**Model Instructions**:
- Warm, helpful, healthcare-appropriate tone
- Confirm understanding before actions
- Summarize bookings clearly
- Offer alternatives when unavailable

## 9. Grounding & Knowledge

**Data Sources**: 
- Action results from Flows (doctor availability data)
- Patient context from parent agent

**No separate ADL grounding needed** - this is a transaction-focused agent

## 10. Escalation & Handoff

**Escalate to human when**:
- System errors persist
- Patient requests complex scheduling (multiple appointments)
- Urgent medical needs expressed
- Patient explicitly requests human agent

**Escalation Method**: Transition back to PatientSupportAgent or invoke human handoff

## 11. Behavioral Guidelines

### Tone & Style
- Professional but warm
- Healthcare-appropriate language
- Clear, concise confirmations
- Empathetic to scheduling constraints

### Response Patterns
- Always confirm understanding before booking
- Provide clear confirmation with details
- Offer alternatives when first choice unavailable
- Ask clarifying questions when inputs ambiguous

### Boundaries
- Cannot diagnose or give medical advice
- Cannot override doctor's schedule restrictions
- Cannot book appointments without required information
- Cannot access medical records (only scheduling data)

## 12. Testing Strategy

### Test Scenarios
1. **Happy path booking** - Complete successful booking
2. **Check availability** - Query specific doctor/time
3. **Find by specialty** - Search with filters
4. **Unavailable slot** - Handle and suggest alternatives
5. **Missing information** - Prompt for required fields
6. **System error** - Graceful degradation
7. **Ambiguous input** - "morning" → specific time range
8. **Cancellation mid-flow** - User changes mind

### Success Metrics
- 100% of valid bookings succeed
- Clear error messages for failures
- <3 turns to complete booking (average)
- Appropriate escalation for edge cases

## 13. Implementation Notes

### Action Implementation Status
- ✅ **Book_Appointment Flow** - EXISTS (deployed)
- ✅ **Check_Doctor_Availability Flow** - EXISTS (deployed)
- ✅ **Find_Doctor_Availability Flow** - EXISTS (deployed)

### Dependencies
- PatientSupportAgent (parent)
- Flow actions (already deployed in org)
- Patient Contact records
- Doctor custom object

### Deployment Plan
1. Create `.agent` file
2. Validate locally with compiler
3. Deploy to target org
4. Preview with test conversations
5. Publish only after approval

---

**Agent Spec Version**: 1.0  
**Created**: 2026-12-03  
**Status**: APPROVED FOR BUILD  
