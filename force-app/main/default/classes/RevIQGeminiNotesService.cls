public with sharing class RevIQGeminiNotesService {

    private static final String INTEGRATION = 'GeminiNotes';

    public class MeetingNote {
        public String meetingTitle { get; set; }
        public Datetime meetingDate { get; set; }
        public String aiSummary { get; set; }
        public List<String> actionItems { get; set; }
        public String transcriptExcerpt { get; set; }

        public MeetingNote() {
            this.actionItems = new List<String>();
        }
    }

    public static List<MeetingNote> getRecentNotes(String accountName, Integer maxNotes) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return new List<MeetingNote>();
        }

        List<MeetingNote> notes = new List<MeetingNote>();
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:RevIQ_GeminiNotes/v2/conferenceRecords?filter=space.name="' +
                            EncodingUtil.urlEncode(accountName, 'UTF-8') + '"&pageSize=' + maxNotes);
            req.setMethod('GET');
            req.setTimeout(10000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                List<Object> records = (List<Object>) body.get('conferenceRecords');
                if (records != null) {
                    for (Object rec : records) {
                        Map<String, Object> recMap = (Map<String, Object>) rec;
                        MeetingNote note = new MeetingNote();
                        note.meetingTitle = (String) recMap.get('name');
                        // Parse startTime into Datetime
                        String startTimeStr = (String) recMap.get('startTime');
                        if (startTimeStr != null) {
                            try { note.meetingDate = (Datetime) JSON.deserialize('"' + startTimeStr + '"', Datetime.class); }
                            catch (Exception ex) { note.meetingDate = null; }
                        }
                        // Extract AI summary if present in the record
                        Map<String, Object> summaryMap = (Map<String, Object>) recMap.get('summary');
                        if (summaryMap != null) {
                            note.aiSummary = (String) summaryMap.get('text');
                        }
                        // Extract action items if present
                        List<Object> rawActions = (List<Object>) recMap.get('actionItems');
                        if (rawActions != null) {
                            for (Object action : rawActions) {
                                Map<String, Object> actionMap = (Map<String, Object>) action;
                                String actionText = (String) actionMap.get('text');
                                if (actionText != null) note.actionItems.add(actionText);
                            }
                        }
                        notes.add(note);
                    }
                }
            } else {
                RevIQIntegrationConfig.recordFailure(INTEGRATION);
            }
        } catch (Exception e) {
            RevIQIntegrationConfig.recordFailure(INTEGRATION);
            System.debug('RevIQGeminiNotesService error: ' + e.getMessage());
        }

        return notes;
    }

    public static String getTranscriptCoachingExcerpt(String meetingId, String topic) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return null;
        }

        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:RevIQ_GeminiNotes/v2/conferenceRecords/' + meetingId + '/transcripts');
            req.setMethod('GET');
            req.setTimeout(10000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                // Parse transcript entries and concatenate relevant excerpts
                Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                List<Object> entries = (List<Object>) body.get('transcripts');
                if (entries == null) entries = (List<Object>) body.get('entries');
                if (entries != null) {
                    List<String> lines = new List<String>();
                    for (Object entry : entries) {
                        Map<String, Object> entryMap = (Map<String, Object>) entry;
                        String speaker = (String) entryMap.get('participantName');
                        String text = (String) entryMap.get('text');
                        if (text != null) {
                            lines.add((speaker != null ? speaker + ': ' : '') + text);
                        }
                    }
                    return String.join(lines, '\n');
                }
                return res.getBody();
            } else {
                RevIQIntegrationConfig.recordFailure(INTEGRATION);
            }
        } catch (Exception e) {
            RevIQIntegrationConfig.recordFailure(INTEGRATION);
        }

        return null;
    }
}
