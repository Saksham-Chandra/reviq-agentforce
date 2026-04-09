public with sharing class RevIQGoogleCalendarService {

    private static final String INTEGRATION = 'GoogleCalendar';

    public class TimeSlot {
        public Datetime startTime { get; set; }
        public Datetime endTime { get; set; }
        public String displayLabel { get; set; }
    }

    public class MeetingResult {
        public String eventId { get; set; }
        public String meetLink { get; set; }
        public String htmlLink { get; set; }
    }

    public static List<TimeSlot> getAvailableSlots(Integer daysAhead, Integer durationMinutes) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return new List<TimeSlot>();
        }

        List<TimeSlot> slots = new List<TimeSlot>();
        Datetime now = Datetime.now();

        // Suggest 3 slots: tomorrow 10am, tomorrow 2pm, day-after-tomorrow 11am
        for (Integer i = 0; i < 3; i++) {
            TimeSlot slot = new TimeSlot();
            if (i == 0) {
                slot.startTime = Datetime.newInstance(now.date().addDays(1), Time.newInstance(10, 0, 0, 0));
            } else if (i == 1) {
                slot.startTime = Datetime.newInstance(now.date().addDays(1), Time.newInstance(14, 0, 0, 0));
            } else {
                slot.startTime = Datetime.newInstance(now.date().addDays(2), Time.newInstance(11, 0, 0, 0));
            }
            slot.endTime = slot.startTime.addMinutes(durationMinutes);
            slot.displayLabel = slot.startTime.format('EEE MMM d, h:mm a') + ' - ' + slot.endTime.format('h:mm a z');
            slots.add(slot);
        }

        return slots;
    }

    public static MeetingResult createMeetingWithLink(String title, Datetime startTime, Datetime endTime, List<String> attendeeEmails) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return null;
        }

        MeetingResult result = new MeetingResult();
        try {
            Map<String, Object> event = new Map<String, Object>{
                'summary' => title,
                'start' => new Map<String, Object>{'dateTime' => startTime.format('yyyy-MM-dd\'T\'HH:mm:ss'), 'timeZone' => 'UTC'},
                'end' => new Map<String, Object>{'dateTime' => endTime.format('yyyy-MM-dd\'T\'HH:mm:ss'), 'timeZone' => 'UTC'},
                'conferenceData' => new Map<String, Object>{
                    'createRequest' => new Map<String, Object>{
                        'requestId' => String.valueOf(Crypto.getRandomLong()),
                        'conferenceSolutionKey' => new Map<String, Object>{'type' => 'hangoutsMeet'}
                    }
                }
            };

            List<Map<String, Object>> attendees = new List<Map<String, Object>>();
            for (String email : attendeeEmails) {
                attendees.add(new Map<String, Object>{'email' => email});
            }
            event.put('attendees', attendees);

            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:RevIQ_GoogleCalendar/calendars/primary/events?conferenceDataVersion=1');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(15000);
            req.setBody(JSON.serialize(event));

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                result.eventId = (String) responseMap.get('id');
                result.htmlLink = (String) responseMap.get('htmlLink');
                Map<String, Object> confData = (Map<String, Object>) responseMap.get('conferenceData');
                if (confData != null) {
                    result.meetLink = (String) confData.get('hangoutLink');
                }
            } else {
                RevIQIntegrationConfig.recordFailure(INTEGRATION);
            }
        } catch (Exception e) {
            RevIQIntegrationConfig.recordFailure(INTEGRATION);
            System.debug('RevIQGoogleCalendarService error: ' + e.getMessage());
        }

        return result;
    }
}
