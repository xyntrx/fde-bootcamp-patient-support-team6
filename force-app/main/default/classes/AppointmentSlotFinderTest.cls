/**
 * Tests for AppointmentSlotFinder.
 * Events are built in memory because the action never queries or saves them; one test
 * checks that no Event gets inserted. Only the time zone tests insert a record (a User),
 * so no @TestSetup or TestDataFactory is needed.
 * Most tests compare the local wall-clock part of each slot (its first 19 characters),
 * which does not depend on the time zone of the user running the tests. The time zone
 * tests run as users in known zones and check the full string, offset included.
 * Every test pins the current time, so the results do not depend on when they run.
 */
@IsTest
private class AppointmentSlotFinderTest {

    private static final Date MONDAY = Date.newInstance(2027, 1, 4);
    private static final Date TUESDAY = MONDAY.addDays(1);
    private static final Date WEDNESDAY = MONDAY.addDays(2);
    private static final Date FRIDAY = MONDAY.addDays(4);
    private static final Date NEXT_MONDAY = MONDAY.addDays(7);
    /** Friday 1 January 2027 00:00 UTC, which is before MONDAY in every time zone. */
    private static final Datetime FIXED_NOW = Datetime.newInstanceGmt(2027, 1, 1, 0, 0, 0);
    private static final Integer SLOTS_TO_RETURN = 10;
    private static final Integer SEARCH_HORIZON_DAYS = 30;
    private static final Integer SLOT_MINUTES = 30;
    private static final Integer LOCAL_TIME_LENGTH = 19;
    private static final Integer BULK_REQUEST_COUNT = 251;

    // ─── Free calendar ────────────────────────────────────────────────────

    @IsTest
    static void shouldReturnTenSlotsFromNine_WhenNoEvents() {
        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(new List<Event>(), MONDAY));

        Assert.isTrue(response.isSuccess, 'A request with no events should succeed');
        Assert.areEqual(SLOTS_TO_RETURN, response.slotCount, 'Slot Count should report 10 slots');
        Assert.areEqual(slotsFrom(MONDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'Slots should run every 30 minutes from 9:00 on the start date');
        Assert.areEqual(localTime(MONDAY, 9, 30), parseSlots(response)[0].endTime.left(LOCAL_TIME_LENGTH),
            'The first slot should end 30 minutes after it starts');
    }

    @IsTest
    static void shouldReturnUnsavedEventRecords_WhenSlotsAreFound() {
        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(new List<Event>(), MONDAY));

        Assert.areEqual(SLOTS_TO_RETURN, response.availableSlots.size(), 'There should be one Event per slot');
        for (Integer index = 0; index < response.availableSlots.size(); index++) {
            Event availableSlot = response.availableSlots[index];
            Datetime expectedStart = at(MONDAY, 9, 0).addMinutes(index * SLOT_MINUTES);
            Assert.isNull(availableSlot.Id, 'Slot ' + index + ' should be an unsaved Event');
            Assert.areEqual(expectedStart, availableSlot.StartDateTime, 'Slot ' + index + ' has the wrong start');
            Assert.areEqual(expectedStart.addMinutes(SLOT_MINUTES), availableSlot.EndDateTime,
                'Slot ' + index + ' should end 30 minutes after it starts');
            Assert.isFalse(availableSlot.IsAllDayEvent, 'Slot ' + index + ' should not be an all-day event');
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Event], 'The action should not insert any Event records');
    }

    @IsTest
    static void shouldReturnTenSlotsFromNine_WhenEventsListIsNull() {
        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(null, MONDAY));

        Assert.isTrue(response.isSuccess, 'A request with a null events list should succeed');
        Assert.areEqual(slotsFrom(MONDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'A null events list should behave like an empty calendar');
    }

    // ─── Overlaps ─────────────────────────────────────────────────────────

    @IsTest
    static void shouldSkipEverySlotAnEventTouches_WhenEventsOverlap() {
        List<Event> events = new List<Event>{
            timedEvent(MONDAY, 9, 0, 10, 0),
            timedEvent(MONDAY, 9, 30, 10, 15),
            timedEvent(MONDAY, 9, 0, 9, 45),
            timedEvent(MONDAY, 12, 10, 12, 20)
        };
        List<String> expected = slotsFrom(MONDAY, 10, 30, 3);
        expected.addAll(slotsFrom(MONDAY, 12, 30, 7));

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.areEqual(expected, localStarts(response),
            'Overlapping and partial events should block 9:00 to 10:30 and the 12:00 slot');
    }

    @IsTest
    static void shouldKeepAdjacentSlotsFree_WhenEventsAreBackToBack() {
        List<Event> events = new List<Event>{
            timedEvent(MONDAY, 10, 0, 10, 30),
            timedEvent(MONDAY, 10, 30, 11, 0)
        };
        List<String> expected = slotsFrom(MONDAY, 9, 0, 2);
        expected.addAll(slotsFrom(MONDAY, 11, 0, 8));

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.areEqual(expected, localStarts(response),
            'Back-to-back events should block only 10:00 and 10:30; the 9:30 and 11:00 slots stay free');
    }

    @IsTest
    static void shouldIgnoreEvents_WhenOutsideBusinessHours() {
        List<Event> events = new List<Event>{
            timedEvent(MONDAY, 7, 0, 9, 0),
            timedEvent(MONDAY, 17, 0, 19, 0),
            new Event(StartDateTime = at(MONDAY.addDays(-1), 20, 0), EndDateTime = at(MONDAY, 8, 30))
        };

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.areEqual(slotsFrom(MONDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'Events that end by 9:00 or start at 17:00 should not block any slot');
    }

    // ─── All-day events ───────────────────────────────────────────────────

    @IsTest
    static void shouldSkipWholeDay_WhenAllDayEventIsOnStartDate() {
        List<Event> events = new List<Event>{ new Event(IsAllDayEvent = true, ActivityDate = MONDAY) };

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.areEqual(slotsFrom(TUESDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'An all-day event on Monday should move every slot to Tuesday');
    }

    @IsTest
    static void shouldSkipEveryDay_WhenAllDayEventSpansSeveralDays() {
        Time midnight = Time.newInstance(0, 0, 0, 0);
        List<Event> events = new List<Event>{
            new Event(
                IsAllDayEvent = true,
                StartDateTime = Datetime.newInstanceGmt(MONDAY, midnight),
                EndDateTime = Datetime.newInstanceGmt(TUESDAY, midnight)
            )
        };

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.areEqual(slotsFrom(WEDNESDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'An all-day event from Monday through Tuesday should move every slot to Wednesday');
    }

    // ─── Rolling to later days ────────────────────────────────────────────

    @IsTest
    static void shouldRollToNextDay_WhenStartDayIsFullyBooked() {
        List<Event> events = new List<Event>{ timedEvent(MONDAY, 9, 0, 17, 0) };

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.areEqual(slotsFrom(TUESDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'A fully booked Monday should move every slot to Tuesday');
    }

    @IsTest
    static void shouldContinueOnNextDay_WhenStartDayHasFewerThanTenFreeSlots() {
        List<Event> events = new List<Event>{ timedEvent(MONDAY, 9, 0, 15, 0) };
        List<String> expected = slotsFrom(MONDAY, 15, 0, 4);
        expected.addAll(slotsFrom(TUESDAY, 9, 0, 6));

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.areEqual(expected, localStarts(response),
            'The 4 free Monday slots should be followed by 6 Tuesday slots');
    }

    @IsTest
    static void shouldSkipWeekend_WhenFridayIsFullyBooked() {
        List<Event> events = new List<Event>{ timedEvent(FRIDAY, 9, 0, 17, 0) };

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, FRIDAY));

        Assert.areEqual(slotsFrom(NEXT_MONDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'A fully booked Friday should skip Saturday and Sunday and move to Monday');
    }

    @IsTest
    static void shouldReturnFewerThanTen_WhenSearchHorizonRunsOut() {
        Date lastSearchDay = MONDAY.addDays(SEARCH_HORIZON_DAYS - 1);
        List<Event> events = new List<Event>{
            new Event(StartDateTime = at(MONDAY, 0, 0), EndDateTime = at(lastSearchDay, 14, 0))
        };

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.isTrue(response.isSuccess, 'Running out of horizon is not an error');
        Assert.areEqual(6, response.slotCount, 'Only the 6 slots after 14:00 on the last day should be found');
        Assert.areEqual(slotsFrom(lastSearchDay, 14, 0, 6), localStarts(response),
            'The search should stop after the last day of the horizon');
    }

    // ─── Start date and current time ──────────────────────────────────────

    @IsTest
    static void shouldStartAfterCurrentTime_WhenStartDateIsBlank() {
        AppointmentSlotFinder.nowOverride = at(MONDAY, 11, 10);

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(new List<Event>(), null));

        Assert.areEqual(slotsFrom(MONDAY, 11, 30, SLOTS_TO_RETURN), localStarts(response),
            'A blank start date should mean today, skipping slots that already started');
    }

    @IsTest
    static void shouldStartToday_WhenStartDateIsInPast() {
        AppointmentSlotFinder.nowOverride = at(MONDAY, 11, 10);

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(new List<Event>(), MONDAY.addDays(-30)));

        Assert.areEqual(slotsFrom(MONDAY, 11, 30, SLOTS_TO_RETURN), localStarts(response),
            'A past start date should be treated as today');
    }

    // ─── Invalid input ────────────────────────────────────────────────────

    @IsTest
    static void shouldIgnoreEvents_WhenTimesAreMissingOrInvalid() {
        List<Event> events = new List<Event>{
            null,
            new Event(StartDateTime = at(MONDAY, 9, 0)),
            new Event(EndDateTime = at(MONDAY, 10, 0)),
            timedEvent(MONDAY, 11, 0, 10, 0),
            timedEvent(MONDAY, 12, 0, 12, 0),
            new Event(IsAllDayEvent = true)
        };

        AppointmentSlotFinder.Response response = invokeSingle(buildRequest(events, MONDAY));

        Assert.isTrue(response.isSuccess, 'Invalid events should be skipped, not fail the request');
        Assert.areEqual(slotsFrom(MONDAY, 9, 0, SLOTS_TO_RETURN), localStarts(response),
            'Null, half-filled, reversed, zero-length and dateless events should block nothing');
    }

    @IsTest
    static void shouldReturnError_WhenRequestIsNull() {
        List<AppointmentSlotFinder.Response> responses = invoke(new List<AppointmentSlotFinder.Request>{
            null,
            buildRequest(new List<Event>(), MONDAY)
        });

        Assert.areEqual(2, responses.size(), 'There should be one response per request');
        Assert.isFalse(responses[0].isSuccess, 'A null request should fail');
        Assert.areEqual('INVALID_INPUT', responses[0].errorType, 'A null request should report INVALID_INPUT');
        Assert.areEqual('[]', responses[0].slotsJson, 'A failed request should return an empty JSON array');
        Assert.isTrue(responses[0].availableSlots.isEmpty(), 'A failed request should return an empty Event list');
        Assert.areEqual(0, responses[0].slotCount, 'A failed request should report 0 slots');
        Assert.isTrue(responses[1].isSuccess, 'A bad request should not affect the other requests');
    }

    @IsTest
    static void shouldReturnNoResponses_WhenRequestsListIsNull() {
        List<AppointmentSlotFinder.Response> responses = invoke(null);

        Assert.isTrue(responses.isEmpty(), 'A null requests list should return an empty list');
    }

    // ─── Time zones ───────────────────────────────────────────────────────

    @IsTest
    static void shouldFormatPositiveOffset_WhenUserIsInIndia() {
        User kolkataUser = createUser('Asia/Kolkata');
        AppointmentSlotFinder.Response response;

        System.runAs(kolkataUser) {
            response = invokeSingle(buildRequest(new List<Event>(), MONDAY));
        }

        AppointmentSlotFinder.Slot firstSlot = parseSlots(response)[0];
        Assert.areEqual('2027-01-04T09:00:00+05:30', firstSlot.startTime, 'Start should carry the +05:30 offset');
        Assert.areEqual('2027-01-04T09:30:00+05:30', firstSlot.endTime, 'End should carry the +05:30 offset');
    }

    @IsTest
    static void shouldUseUserBusinessHours_WhenUserIsInLosAngeles() {
        User losAngelesUser = createUser('America/Los_Angeles');
        // 17:00 to 17:30 UTC on 4 January 2027 is 9:00 to 9:30 AM Pacific Standard Time.
        List<Event> events = new List<Event>{
            new Event(
                StartDateTime = Datetime.newInstanceGmt(2027, 1, 4, 17, 0, 0),
                EndDateTime = Datetime.newInstanceGmt(2027, 1, 4, 17, 30, 0)
            )
        };
        AppointmentSlotFinder.Response response;

        System.runAs(losAngelesUser) {
            response = invokeSingle(buildRequest(events, MONDAY));
        }

        AppointmentSlotFinder.Slot firstSlot = parseSlots(response)[0];
        Assert.areEqual('2027-01-04T09:30:00-08:00', firstSlot.startTime,
            'The 9:00 Pacific slot should be blocked and the offset should be -08:00');
        Assert.areEqual('2027-01-04T10:00:00-08:00', firstSlot.endTime, 'End should carry the -08:00 offset');
        Assert.areEqual(Datetime.newInstanceGmt(2027, 1, 4, 17, 30, 0), response.availableSlots[0].StartDateTime,
            'The first Event should start at the same instant as the first JSON slot');
    }

    // ─── Bulk ─────────────────────────────────────────────────────────────

    @IsTest
    static void shouldAnswerEveryRequest_WhenFlowSendsManyRequests() {
        List<AppointmentSlotFinder.Request> requests = new List<AppointmentSlotFinder.Request>();
        for (Integer index = 0; index < BULK_REQUEST_COUNT; index++) {
            List<Event> events = isEven(index)
                ? new List<Event>{ timedEvent(MONDAY, 9, 0, 10, 0) }
                : new List<Event>();
            requests.add(buildRequest(events, MONDAY));
        }

        List<AppointmentSlotFinder.Response> responses = invoke(requests);

        Assert.areEqual(BULK_REQUEST_COUNT, responses.size(), 'There should be one response per request');
        for (Integer index = 0; index < responses.size(); index++) {
            Datetime expectedFirstStart = isEven(index) ? at(MONDAY, 10, 0) : at(MONDAY, 9, 0);
            Assert.areEqual(SLOTS_TO_RETURN, responses[index].availableSlots.size(),
                'Request ' + index + ' should get 10 slot Events');
            Assert.areEqual(expectedFirstStart, responses[index].availableSlots[0].StartDateTime,
                'Request ' + index + ' should be answered from its own events only');
        }
    }

    // ─── Helpers ──────────────────────────────────────────────────────────

    private static List<AppointmentSlotFinder.Response> invoke(List<AppointmentSlotFinder.Request> requests) {
        AppointmentSlotFinder.nowOverride = AppointmentSlotFinder.nowOverride ?? FIXED_NOW;
        Test.startTest();
        List<AppointmentSlotFinder.Response> responses = AppointmentSlotFinder.getAvailableSlots(requests);
        Test.stopTest();
        return responses;
    }

    private static AppointmentSlotFinder.Response invokeSingle(AppointmentSlotFinder.Request request) {
        List<AppointmentSlotFinder.Response> responses = invoke(new List<AppointmentSlotFinder.Request>{ request });
        Assert.areEqual(1, responses.size(), 'One request should return one response');
        return responses[0];
    }

    private static AppointmentSlotFinder.Request buildRequest(List<Event> events, Date startDate) {
        AppointmentSlotFinder.Request request = new AppointmentSlotFinder.Request();
        request.events = events;
        request.startDate = startDate;
        return request;
    }

    private static Event timedEvent(Date day, Integer startHour, Integer startMinute, Integer endHour, Integer endMinute) {
        return new Event(StartDateTime = at(day, startHour, startMinute), EndDateTime = at(day, endHour, endMinute));
    }

    /** Local time in the running user's time zone, the same zone the action uses. */
    private static Datetime at(Date day, Integer hour, Integer minute) {
        return Datetime.newInstance(day, Time.newInstance(hour, minute, 0, 0));
    }

    private static List<AppointmentSlotFinder.Slot> parseSlots(AppointmentSlotFinder.Response response) {
        return (List<AppointmentSlotFinder.Slot>) JSON.deserialize(
            response.slotsJson, List<AppointmentSlotFinder.Slot>.class);
    }

    private static List<String> localStarts(AppointmentSlotFinder.Response response) {
        List<String> starts = new List<String>();
        for (AppointmentSlotFinder.Slot slot : parseSlots(response)) {
            starts.add(slot.startTime.left(LOCAL_TIME_LENGTH));
        }
        return starts;
    }

    /** Expected local starts of consecutive 30-minute slots, built without the class under test. */
    private static List<String> slotsFrom(Date day, Integer hour, Integer minute, Integer count) {
        List<String> starts = new List<String>();
        Integer minutesOfDay = hour * 60 + minute;
        for (Integer index = 0; index < count; index++) {
            starts.add(localTime(day, minutesOfDay / 60, Math.mod(minutesOfDay, 60)));
            minutesOfDay += SLOT_MINUTES;
        }
        return starts;
    }

    private static String localTime(Date day, Integer hour, Integer minute) {
        return String.valueOf(day) + 'T' + twoDigits(hour) + ':' + twoDigits(minute) + ':00';
    }

    private static String twoDigits(Integer value) {
        return String.valueOf(value).leftPad(2, '0');
    }

    private static Boolean isEven(Integer value) {
        return Math.mod(value, 2) == 0;
    }

    private static User createUser(String timeZoneSidKey) {
        String uniqueKey = String.valueOf(Math.abs(Crypto.getRandomLong()));
        User testUser = new User(
            Alias = 'slottest',
            Email = 'slot.finder.test@example.com',
            EmailEncodingKey = 'UTF-8',
            FirstName = 'Slot',
            LastName = 'Finder Test',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = UserInfo.getProfileId(),
            TimeZoneSidKey = timeZoneSidKey,
            Username = 'slot.finder.' + uniqueKey + '@example.com'
        );
        insert testUser;
        return testUser;
    }
}