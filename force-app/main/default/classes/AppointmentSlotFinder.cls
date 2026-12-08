/**
 * Invocable action that finds the next free 30-minute appointment slots on a calendar.
 * Callable from Flow and Agentforce. The caller passes the Event records already on the
 * calendar (for example, one provider's events); the action returns the next 10 open slots
 * between 9:00 AM and 5:00 PM that do not overlap any of those events, both as unsaved Event
 * records and as a JSON string.
 *
 * Assumptions:
 * - Events come from the caller and are not queried here. Fields are read only when they
 *   are populated, so records from a Get Records element that skipped some fields are safe.
 *   Every event passed in counts as busy, whatever its ShowAs or owner.
 * - The caller passes every event that could fall in the search window (start date through
 *   30 days later). Events outside that window cannot block anything, and events that were
 *   not passed in are invisible to this action.
 * - Times use the running user's time zone (UserInfo.getTimeZone()). For an Agentforce agent
 *   that is the agent's running user, so set that user's time zone to the clinic's.
 * - Start date is optional and defaults to today. A start date in the past is treated as
 *   today, and on today any slot that starts before the current time is skipped.
 * - Business hours are 9:00 to 17:00. Slots are 30 minutes, start on :00 or :30, and the
 *   last slot is 16:30 to 17:00. Building each day from local wall-clock times handles DST.
 * - A slot is taken if it overlaps an event at all; partial overlap blocks the whole slot.
 *   Intervals are half-open, so an event ending at 10:00 leaves the 10:00 slot free.
 * - All-day events (IsAllDayEvent) block every date from ActivityDate (or the GMT date of
 *   StartDateTime) through the GMT date of EndDateTime, inclusive. Salesforce stores all-day
 *   event times as midnight GMT, so their dates are read in GMT.
 * - Invalid events are skipped: null records, missing StartDateTime or EndDateTime, an end
 *   that is not after the start, and all-day events with no date.
 * - Saturdays and Sundays are skipped. Holidays and BusinessHours records are not checked.
 * - The search covers 30 calendar days from the start date. If the horizon runs out first,
 *   fewer than 10 slots are returned, and Slot Count says how many.
 * - Output is a JSON array such as [{"startTime":"2027-01-04T09:00:00-08:00",
 *   "endTime":"2027-01-04T09:30:00-08:00"}], in ISO 8601 with the user's UTC offset. The keys
 *   are startTime and endTime because "end" is a reserved word in Apex, so a wrapper class
 *   cannot have a field named end for JSON.serialize to emit.
 * - The same slots are also returned as Event records that are never inserted. Only
 *   StartDateTime, EndDateTime and IsAllDayEvent (false) are set. The caller adds Subject,
 *   OwnerId, WhoId and so on before inserting the slot the patient picks.
 * - Each request is handled on its own. A failed request returns isSuccess = false, an empty
 *   Event list, an empty JSON array and the error details instead of failing the whole Flow
 *   batch.
 */
public without sharing class AppointmentSlotFinder {

    private static final Integer SLOTS_TO_RETURN = 5;
    private static final Integer SLOT_MINUTES = 30;
    private static final Integer BUSINESS_START_HOUR = 9;
    private static final Integer BUSINESS_END_HOUR = 17;
    private static final Integer SLOTS_PER_DAY = (BUSINESS_END_HOUR - BUSINESS_START_HOUR) * 60 / SLOT_MINUTES;
    private static final Time BUSINESS_START = Time.newInstance(BUSINESS_START_HOUR, 0, 0, 0);
    private static final Integer MAX_SEARCH_DAYS = 30;
    private static final Date REFERENCE_MONDAY = Date.newInstance(1900, 1, 1);
    private static final Integer SATURDAY_INDEX = 5;
    private static final Integer DAYS_PER_WEEK = 7;
    private static final Integer MILLIS_PER_MINUTE = 60000;
    private static final Integer MINUTES_PER_HOUR = 60;
    private static final String ISO_LOCAL_PATTERN = 'yyyy-MM-dd\'T\'HH:mm:ss';
    private static final String EMPTY_JSON_ARRAY = '[]';
    private static final String ERROR_TYPE_INVALID_INPUT = 'INVALID_INPUT';

    /** Lets tests pin the current time so results do not depend on when they run. */
    @TestVisible
    private static Datetime nowOverride;

    /**
     * Finds the next 10 free 30-minute slots for each request.
     * @param requests One request per Flow interview, each with that calendar's events
     * @return One response per request, in the same order
     * @example
     * AppointmentSlotFinder.Request request = new AppointmentSlotFinder.Request();
     * request.events = [SELECT StartDateTime, EndDateTime, IsAllDayEvent, ActivityDate
     *                   FROM Event WHERE OwnerId = :providerId AND EndDateTime >= TODAY];
     * List<Event> openSlots = AppointmentSlotFinder.getAvailableSlots(
     *     new List<AppointmentSlotFinder.Request>{ request })[0].availableSlots;
     */
    @InvocableMethod(
        label='Get Available Appointment Slots'
        description='Returns the next 10 free 30-minute slots between 9 AM and 5 PM (running user\'s time zone, weekdays only) that do not overlap the given events, as unsaved Event records and as a JSON string.'
        category='Appointments'
    )
    public static List<Response> getAvailableSlots(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null) {
            return responses;
        }
        Datetime now = currentTime();
        TimeZone userTimeZone = UserInfo.getTimeZone();
        for (Request request : requests) {
            responses.add(processRequest(request, now, userTimeZone));
        }
        return responses;
    }

    private static Response processRequest(Request request, Datetime now, TimeZone userTimeZone) {
        if (request == null) {
            return buildFailure('Request is required.', ERROR_TYPE_INVALID_INPUT);
        }
        try {
            List<Event> availableSlots = findSlots(request, now);
            Response response = new Response();
            response.isSuccess = true;
            response.availableSlots = availableSlots;
            response.slotsJson = JSON.serialize(toSlots(availableSlots, userTimeZone));
            response.slotCount = availableSlots.size();
            return response;
        } catch (Exception e) {
            return buildFailure(e.getMessage(), e.getTypeName());
        }
    }

    private static List<Event> findSlots(Request request, Datetime now) {
        Date today = now.date();
        Date firstDay = (request.startDate == null || request.startDate < today) ? today : request.startDate;
        BusyCalendar calendar = new BusyCalendar(request.events);
        List<Event> slots = new List<Event>();

        for (Integer dayOffset = 0; dayOffset < MAX_SEARCH_DAYS && slots.size() < SLOTS_TO_RETURN; dayOffset++) {
            Date day = firstDay.addDays(dayOffset);
            if (isWeekend(day) || calendar.isBlockedAllDay(day)) {
                continue;
            }
            for (Integer slotIndex = 0; slotIndex < SLOTS_PER_DAY && slots.size() < SLOTS_TO_RETURN; slotIndex++) {
                Datetime slotStart = Datetime.newInstance(day, BUSINESS_START.addMinutes(slotIndex * SLOT_MINUTES));
                Datetime slotEnd = slotStart.addMinutes(SLOT_MINUTES);
                if (slotStart >= now && !calendar.overlaps(slotStart, slotEnd)) {
                    slots.add(new Event(StartDateTime = slotStart, EndDateTime = slotEnd, IsAllDayEvent = false));
                }
            }
        }
        return slots;
    }

    private static Datetime currentTime() {
        return nowOverride ?? Datetime.now();
    }

    private static Boolean isWeekend(Date day) {
        return Math.mod(REFERENCE_MONDAY.daysBetween(day), DAYS_PER_WEEK) >= SATURDAY_INDEX;
    }

    private static List<Slot> toSlots(List<Event> availableSlots, TimeZone userTimeZone) {
        List<Slot> slots = new List<Slot>();
        for (Event availableSlot : availableSlots) {
            Slot slot = new Slot();
            slot.startTime = toIso8601(availableSlot.StartDateTime, userTimeZone);
            slot.endTime = toIso8601(availableSlot.EndDateTime, userTimeZone);
            slots.add(slot);
        }
        return slots;
    }

    private static String toIso8601(Datetime value, TimeZone userTimeZone) {
        Integer offsetMinutes = userTimeZone.getOffset(value) / MILLIS_PER_MINUTE;
        String sign = offsetMinutes < 0 ? '-' : '+';
        Integer absoluteMinutes = Math.abs(offsetMinutes);
        return value.format(ISO_LOCAL_PATTERN, userTimeZone.getID())
            + sign
            + twoDigits(absoluteMinutes / MINUTES_PER_HOUR)
            + ':'
            + twoDigits(Math.mod(absoluteMinutes, MINUTES_PER_HOUR));
    }

    private static String twoDigits(Integer value) {
        return String.valueOf(value).leftPad(2, '0');
    }

    private static Response buildFailure(String message, String errorType) {
        Response response = new Response();
        response.isSuccess = false;
        response.availableSlots = new List<Event>();
        response.slotsJson = EMPTY_JSON_ARRAY;
        response.slotCount = 0;
        response.errorMessage = message;
        response.errorType = errorType;
        return response;
    }

    /**
     * Busy time built from one request's events: timed intervals plus all-day date ranges.
     * overlaps() sweeps the intervals in start order, so it must be called with slots in
     * ascending time order. Skipping slots or days between calls is fine.
     */
    private class BusyCalendar {
        private final Map<Long, Long> latestEndByStart = new Map<Long, Long>();
        private final List<DateRange> allDayRanges = new List<DateRange>();
        private final List<Long> sortedStarts;
        private Integer nextStartIndex = 0;
        private Long latestEndSeen;

        public BusyCalendar(List<Event> events) {
            for (Event calendarEvent : events ?? new List<Event>()) {
                addEvent(calendarEvent);
            }
            sortedStarts = new List<Long>(latestEndByStart.keySet());
            sortedStarts.sort();
        }

        public Boolean isBlockedAllDay(Date day) {
            for (DateRange range : allDayRanges) {
                if (range.contains(day)) {
                    return true;
                }
            }
            return false;
        }

        public Boolean overlaps(Datetime slotStart, Datetime slotEnd) {
            Long slotEndMillis = slotEnd.getTime();
            while (nextStartIndex < sortedStarts.size() && sortedStarts[nextStartIndex] < slotEndMillis) {
                Long intervalEnd = latestEndByStart.get(sortedStarts[nextStartIndex]);
                if (latestEndSeen == null || intervalEnd > latestEndSeen) {
                    latestEndSeen = intervalEnd;
                }
                nextStartIndex++;
            }
            return latestEndSeen != null && latestEndSeen > slotStart.getTime();
        }

        private void addEvent(Event calendarEvent) {
            if (calendarEvent == null) {
                return;
            }
            Datetime startTime = (Datetime) readField(calendarEvent, Event.StartDateTime);
            Datetime endTime = (Datetime) readField(calendarEvent, Event.EndDateTime);
            Boolean isAllDay = (Boolean) readField(calendarEvent, Event.IsAllDayEvent);
            if (isAllDay == true) {
                addAllDayRange((Date) readField(calendarEvent, Event.ActivityDate), startTime, endTime);
            } else if (startTime != null && endTime != null && endTime > startTime) {
                addInterval(startTime.getTime(), endTime.getTime());
            }
        }

        private void addAllDayRange(Date activityDate, Datetime startTime, Datetime endTime) {
            Date firstDay = activityDate ?? startTime?.dateGmt();
            if (firstDay == null) {
                return;
            }
            Date lastDay = endTime?.dateGmt();
            allDayRanges.add(new DateRange(firstDay, (lastDay == null || lastDay < firstDay) ? firstDay : lastDay));
        }

        private void addInterval(Long startMillis, Long endMillis) {
            Long existingEnd = latestEndByStart.get(startMillis);
            if (existingEnd == null || endMillis > existingEnd) {
                latestEndByStart.put(startMillis, endMillis);
            }
        }

        private Object readField(Event calendarEvent, Schema.SObjectField field) {
            return calendarEvent.isSet(field) ? calendarEvent.get(field) : null;
        }
    }

    /** Inclusive range of calendar dates. */
    private class DateRange {
        private final Date firstDay;
        private final Date lastDay;

        public DateRange(Date firstDay, Date lastDay) {
            this.firstDay = firstDay;
            this.lastDay = lastDay;
        }

        public Boolean contains(Date day) {
            return day >= firstDay && day <= lastDay;
        }
    }

    /**
     * One free slot, serialized into the response JSON.
     */
    public class Slot {
        /** Slot start, ISO 8601 with the running user's UTC offset. */
        public String startTime;
        /** Slot end, ISO 8601 with the running user's UTC offset. */
        public String endTime;
    }

    /**
     * Input from the calling Flow or agent.
     */
    public class Request {
        @InvocableVariable(
            label='Existing Events'
            description='Events already on the calendar. All of them count as busy. Include every event from the start date through 30 days later.'
            required=false
        )
        public List<Event> events;

        @InvocableVariable(
            label='Start Date'
            description='First day to search. Defaults to today in the running user\'s time zone; past dates are treated as today.'
            required=false
        )
        public Date startDate;
    }

    /**
     * Output returned to the calling Flow or agent.
     */
    public class Response {
        @InvocableVariable(label='Success' description='True when the slots were calculated.')
        public Boolean isSuccess;

        @InvocableVariable(
            label='Available Slots'
            description='Free slots as Event records that are not inserted. Only StartDateTime, EndDateTime and IsAllDayEvent are set; add Subject, OwnerId and WhoId before inserting the chosen one.'
        )
        public List<Event> availableSlots;

        @InvocableVariable(
            label='Available Slots JSON'
            description='JSON array of free slots, e.g. [{"startTime":"2027-01-04T09:00:00-08:00","endTime":"2027-01-04T09:30:00-08:00"}]. ISO 8601 in the running user\'s time zone.'
        )
        public String slotsJson;

        @InvocableVariable(
            label='Slot Count'
            description='Number of slots returned. Fewer than 10 means the 30-day search horizon was reached.'
        )
        public Integer slotCount;

        @InvocableVariable(label='Error Message' description='Error details when Success is false.')
        public String errorMessage;

        @InvocableVariable(label='Error Type' description='Error type when Success is false.')
        public String errorType;
    }
}