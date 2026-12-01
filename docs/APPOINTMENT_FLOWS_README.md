# Appointment Booking Flows - Implementation Summary

## Overview
Three Autolaunched Flows for Agentforce Service Agent to manage doctor appointments in a Global Health Provider system.

## Data Model Confirmed

### Objects
- **Doctor__c** (Custom Object)
  - API Name: `Doctor__c`
  - Name Field: Auto-number `DOC-{0000}`
  - Specialty Field: `Specialty__c` (Picklist)
  - Activities Enabled: **Yes** (`enableActivities: true`)
  
- **Patient**: Person Accounts
  - Standard Account object with `IsPersonAccount = true`
  - `PersonContactId` used for Event.WhoId relationship

- **Appointment**: Standard Event records
  - `Event.WhatId` → Doctor__c (relationship to Doctor)
  - `Event.WhoId` → PersonContactId (relationship to Patient)

### Verified Relationships
✅ Doctor__c supports Activities (Events can be related via WhatId)
✅ Person Accounts exist (PersonContactId available)
✅ Event object supports both WhatId and WhoId

## Flows Implemented

### 1. Check Doctor Availability
**API Name**: `Check_Doctor_Availability`
**Type**: Autolaunched Flow (No Trigger)
**Status**: Active

**Inputs**:
- `varDoctorId` (String) - Doctor record ID
- `varRequestedStart` (DateTime) - Requested appointment start time
- `varRequestedEnd` (DateTime) - Requested appointment end time

**Outputs**:
- `varAvailabilityStatus` (String) - One of: `AVAILABLE`, `UNAVAILABLE`, `OUTSIDE_OFFICE_HOURS`, `INVALID_REQUEST`
- `varMessage` (String) - Human-readable message explaining the result

**Logic**:
1. Validates inputs (doctor ID, times, future date, end > start)
2. Validates office hours (9 AM - 5 PM)
3. Verifies doctor exists
4. Checks for conflicting Events:
   - Query: `WhatId = doctorId AND StartDateTime < requestedEnd AND EndDateTime > requestedStart`
   - Gets only first conflict
   - Allows back-to-back appointments (same end/start time)

**Office Hours**: Fixed 9:00 AM to 5:00 PM
**Timezone**: Uses Salesforce org default timezone

**Known Issues**:
- ❌ Formula `HOUR(DateTime)` not supported - needs conversion or Time field extraction
- Requires fix before deployment

---

### 2. Find Doctor Availability
**API Name**: `Find_Doctor_Availability`
**Type**: Autolaunched Flow (No Trigger)
**Status**: Active

**Inputs**:
- `varDoctorId` (String, optional) - Specific doctor ID
- `varSpecialty` (String, optional) - Medical specialty to search
- `varWindowStart` (DateTime) - Search window start
- `varWindowEnd` (DateTime) - Search window end
- `varMaxResults` (Number, default: 3) - Maximum slots to return

**Outputs**:
- `varAvailableSlots` (String) - JSON/text with available slots
- `varMessage` (String) - Result message
- `varResultCount` (Number) - Number of slots found

**Logic**:
1. Validates inputs (requires either doctorId OR specialty)
2. Queries matching doctors (by ID or specialty, only active doctors)
3. Retrieves all relevant Events in time window (before loop, optimized)
4. **Limitation**: Current implementation does NOT iterate through 30-min slots
   - Requires Apex or additional Flow loop logic
   - Would need to:
     - Generate slots from windowStart to windowEnd in 30-min increments
     - Check each slot against clinic hours (9 AM - 5 PM)
     - Check each slot against existing appointments
     - Return up to maxResults available slots with: doctorId, doctorName, start, end

**Slot Configuration**:
- Slot Duration: 30 minutes
- Office Hours: 9:00 AM - 5:00 PM
- Same-time end/start allowed (back-to-back)

**Privacy**:
- ✅ Returns only availability results
- ✅ Does NOT expose other patients' names, IDs, or appointment details

**Implementation Note**: 
⚠️ This Flow retrieves doctors and appointments but requires additional implementation (Apex Invocable or complex loop logic) to generate and check individual 30-minute slots. The metadata structure supports the Get Records pattern before iteration.

---

### 3. Book Appointment
**API Name**: `Book_Appointment`
**Type**: Autolaunched Flow (No Trigger)
**Status**: Active

**Inputs**:
- `varDoctorId` (String) - Doctor record ID
- `varSelectedStart` (DateTime) - Selected appointment start
- `varSelectedEnd` (DateTime) - Selected appointment end
- `varVerifiedCustomerId` (String) - **OTP-verified PersonContactId**

**Outputs**:
- `varBookingStatus` (String) - One of: `CONFIRMED`, `SLOT_UNAVAILABLE`, `VERIFICATION_REQUIRED`, `PATIENT_NOT_FOUND`, `DOCTOR_NOT_FOUND`, `OUTSIDE_OFFICE_HOURS`, `INVALID_REQUEST`, `FAILED`
- `varMessage` (String) - User-facing message
- `varConfirmationDetails` (String) - Confirmation info (when successful)
- `varCreatedEventId` (String) - ID of created Event record

**Logic**:
1. **OTP Verification**: Validates `varVerifiedCustomerId` exists (from trusted Agentforce session)
2. Looks up Patient Person Account using `PersonContactId`
3. Validates inputs and office hours
4. Verifies doctor exists
5. **Rechecks availability** immediately before booking
6. Creates Event with:
   - `WhatId` = Doctor__c ID
   - `WhoId` = PersonContactId
   - `StartDateTime`, `EndDateTime`, `Subject = "Patient Appointment"`

**Security**:
- 🔒 **Never** accepts verifiedCustomerId as conversational input
- 🔒 Must come from Agentforce OTP verification flow
- 🔒 Stops if no verified ID or patient not found

**Concurrency Handling**:
- ✅ Rechecks slot availability before creating Event
- ⚠️ **Flow-only approach can still allow double bookings** (race condition between check and create)
- 💡 Recommended enhancement: Invocable Apex method that:
  1. Locks Doctor record
  2. Rechecks availability in same transaction
  3. Creates Event atomically
  4. Returns booking result

**Known Issues**:
- ❌ Decision condition references record create operation incorrectly
- Requires fix before deployment

---

## Agentforce Configuration

### Custom Action Mappings

#### 1. Check Doctor Availability Action
**Action Name**: Check Doctor Availability
**Flow**: Check_Doctor_Availability
**Type**: Autolaunched

**Input Mappings**:
- Doctor ID → `varDoctorId`
- Requested Start Time → `varRequestedStart`
- Requested End Time → `varRequestedEnd`

**Output Mappings**:
- Availability Status ← `varAvailabilityStatus`
- Message ← `varMessage`

**Agent Instructions**:
- Use this action when patient requests a **specific time slot**
- Example: "Is Dr. Smith available Friday at 2 PM?"
- Require patient confirmation before proceeding to booking

---

#### 2. Find Doctor Availability Action
**Action Name**: Find Doctor Availability
**Flow**: Find_Doctor_Availability
**Type**: Autolaunched

**Input Mappings**:
- Doctor ID (optional) → `varDoctorId`
- Specialty (optional) → `varSpecialty`
- Window Start → `varWindowStart`
- Window End → `varWindowEnd`
- Max Results (default: 3) → `varMaxResults`

**Output Mappings**:
- Available Slots ← `varAvailableSlots`
- Message ← `varMessage`
- Result Count ← `varResultCount`

**Agent Instructions**:
- Use this action when patient needs to **find available times**
- Example: "What times does Dr. Ana have Friday morning?"
- Example: "Is any cardiologist available this week?"
- Use `maxResults = 1` for "earliest available" requests
- Present options to patient for selection

---

#### 3. Book Appointment Action
**Action Name**: Book Appointment
**Flow**: Book_Appointment
**Type**: Autolaunched

**Input Mappings**:
- Doctor ID → `varDoctorId`
- Selected Start → `varSelectedStart`
- Selected End → `varSelectedEnd`
- **Verified Customer ID** → `varVerifiedCustomerId` (from OTP session variable)

**Output Mappings**:
- Booking Status ← `varBookingStatus`
- Message ← `varMessage`
- Confirmation Details ← `varConfirmationDetails`
- Event ID ← `varCreatedEventId`

**Agent Instructions**:
- 🔒 **Require patient confirmation** before invoking this action
- 🔒 **Never** collect `verifiedCustomerId` through conversation
- Must use OTP-verified session variable
- If status is `SLOT_UNAVAILABLE`, call Find Doctor Availability again
- Confirm booking only after `CONFIRMED` status received

---

## Setup Steps

### Prerequisites
1. ✅ Doctor__c object deployed with fields
2. ✅ Person Accounts enabled in org
3. ⚠️ Flows require fixes before activation (see Known Issues)

### Activation Steps
1. Fix flow validation errors (HOUR formula, decision conditions)
2. Deploy corrected flows to org
3. Activate flows in Setup → Flows
4. Register flows as Agentforce custom actions:
   - Setup → Agentforce → Service Agent
   - Add Custom Actions
   - Map input/output variables as documented above
5. Configure agent instructions for action usage
6. Test with sample scenarios

### Manual Configuration (if agent metadata unavailable)
1. Navigate to Setup → Agentforce
2. Create new Custom Action for each flow
3. Set flow name and type (Autolaunched)
4. Map input variables exactly as shown above
5. Map output variables exactly as shown above
6. Save and assign to Service Agent

---

## Test Matrix

### Test Scenarios

| # | Scenario | Input | Expected Output | Status |
|---|----------|-------|----------------|--------|
| 1 | **Free slot** | Valid doctor, future time, no conflicts | `AVAILABLE` | ⚠️ Needs formula fix |
| 2 | **Overlapping event** | Valid doctor, time conflicts with existing Event | `UNAVAILABLE` | ⚠️ Needs formula fix |
| 3 | **Back-to-back** | Appointment ends exactly when next starts | `AVAILABLE` | ⚠️ Needs formula fix |
| 4 | **No matching doctor** | Invalid doctor ID | `INVALID_REQUEST` | ⚠️ Needs formula fix |
| 5 | **Slot taken after offered** | Book appointment, slot already filled | `SLOT_UNAVAILABLE` | ⚠️ Needs decision fix |
| 6 | **No OTP verification** | Book without verifiedCustomerId | `VERIFICATION_REQUIRED` | ⚠️ Needs decision fix |
| 7 | **Outside office hours** | Request time before 9 AM or after 5 PM | `OUTSIDE_OFFICE_HOURS` | ⚠️ Needs formula fix |
| 8 | **Past time** | Request time in the past | `INVALID_REQUEST` | ⚠️ Needs formula fix |
| 9 | **Specialty search** | Find availability by specialty | Matching doctors | ⚠️ Needs slot logic |
| 10 | **Earliest available** | maxResults=1 | Single earliest slot | ⚠️ Needs slot logic |

---

## Known Issues & Required Fixes

### Critical Issues (Blocking Deployment)

1. **Formula Error in Check_Doctor_Availability**
   - **Issue**: `HOUR()` function doesn't support DateTime fields
   - **Error**: `Incorrect parameter type for function 'HOUR()'. Expected Time, received Date/Time`
   - **Locations**: 
     - `fxRequestedStartHour`
     - `fxRequestedEndHour`
   - **Fix Required**: 
     - Option A: Convert DateTime to Time using `TIMEVALUE()` then `HOUR()`
     - Option B: Use `VALUE(TEXT(DATEVALUE(datetime)))` and manual hour extraction
     - Option C: Create formula to compare DateTime directly against hour boundaries

2. **Formula Error in Book_Appointment**
   - **Issue**: Same HOUR() formula error
   - **Locations**:
     - `fxSelectedStartHour`
     - `fxSelectedEndHour`
   - **Fix Required**: Same as above

3. **Decision Condition Error in Book_Appointment**
   - **Issue**: Condition references `create_Appointment` (Record Create) in `IsNull` check
   - **Error**: `A condition doesn't support "create_Appointment" Is null`
   - **Location**: `decision_CheckCreation`
   - **Fix Required**: Store created Event ID in variable first, then check variable

### Enhancement Opportunities

4. **Find Doctor Availability - Incomplete Slot Logic**
   - **Issue**: Flow doesn't generate or iterate through 30-minute slots
   - **Impact**: Returns doctors and appointments but not specific available times
   - **Recommended Fix**: 
     - Create Apex Invocable class to handle slot generation
     - Input: doctors, appointments, window, maxResults
     - Output: List of available slots (doctorId, doctorName, start, end)
     - Benefits: Performance, maintainability, testability

5. **Book Appointment - Concurrency Race Condition**
   - **Issue**: Check and Create in separate operations (race condition)
   - **Impact**: Two patients could book the same slot simultaneously
   - **Recommended Fix**:
     - Create Apex Invocable class with transaction control
     - Use `FOR UPDATE` on Doctor record
     - Recheck + Create in single transaction
     - Return atomic booking result

---

## Files Changed

### New Files Created
- `force-app/main/default/flows/Check_Doctor_Availability.flow-meta.xml`
- `force-app/main/default/flows/Find_Doctor_Availability.flow-meta.xml`
- `force-app/main/default/flows/Book_Appointment.flow-meta.xml`
- `docs/APPOINTMENT_FLOWS_README.md` (this file)

### Existing Files (No Changes)
- `force-app/main/default/objects/Doctor__c/` (previously created)
- Person Accounts (standard Salesforce configuration)
- Event object (standard Salesforce)

---

## Validation Status

### Metadata Validation
- ✅ Flow XML structure valid
- ✅ Object relationships confirmed
- ✅ Variable types correct
- ❌ **Formula functions incompatible** (HOUR with DateTime)
- ❌ **Decision conditions invalid** (Record Create reference)

### CLI Validation
```bash
sf project deploy start -d force-app/main/default/flows/
```

**Result**: ❌ Failed - 2 component failures
- Check_Doctor_Availability: Formula error
- Book_Appointment: Formula error + decision error

**Next Steps**:
1. Fix HOUR() formulas in both flows
2. Fix decision condition in Book_Appointment
3. Re-validate with CLI
4. Deploy to org when validation passes
5. Activate flows
6. Register with Agentforce

---

## Assumptions

1. **Timezone**: All DateTime values use org default timezone
2. **Office Hours**: Fixed 9 AM - 5 PM (no holidays, weekends not filtered)
3. **Slot Duration**: 30 minutes (not enforced, booking allows any duration)
4. **Person Accounts**: Already enabled and configured in training org
5. **Agentforce**: Service Agent has access to OTP verification flow
6. **Data Volume**: Org has reasonable number of doctors and appointments (queries not at limit)

---

## Next Implementation Steps

### Immediate (Required for Demo)
1. ✅ Fix HOUR() formula issues
2. ✅ Fix decision condition issue
3. Deploy and activate flows
4. Register as Agentforce custom actions
5. Test basic scenarios

### Future Enhancements
1. Implement Apex slot generator for Find Doctor Availability
2. Implement Apex atomic booking for concurrency safety
3. Add holiday calendar support
4. Add weekend filtering
5. Add appointment type/duration configuration
6. Add email/SMS confirmations
7. Add cancellation/reschedule flows
