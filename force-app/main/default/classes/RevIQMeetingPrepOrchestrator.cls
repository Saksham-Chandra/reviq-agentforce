public with sharing class RevIQMeetingPrepOrchestrator {

    public class MeetingPrepResult {
        public RevIQAccountService.AccountSnapshot accountSnapshot { get; set; }
        public List<RevIQGmailService.EmailThread> emailThreads { get; set; }
        public List<RevIQGeminiNotesService.MeetingNote> geminiNotes { get; set; }
        public List<RevIQSlackService.SlackMessage> slackMessages { get; set; }
        public List<RevIQGoogleCalendarService.TimeSlot> availableSlots { get; set; }
        public List<String> unavailableIntegrations { get; set; }

        public MeetingPrepResult() {
            this.emailThreads = new List<RevIQGmailService.EmailThread>();
            this.geminiNotes = new List<RevIQGeminiNotesService.MeetingNote>();
            this.slackMessages = new List<RevIQSlackService.SlackMessage>();
            this.availableSlots = new List<RevIQGoogleCalendarService.TimeSlot>();
            this.unavailableIntegrations = new List<String>();
        }
    }

    public static MeetingPrepResult orchestrate(Id accountId) {
        MeetingPrepResult result = new MeetingPrepResult();

        // Always available: Salesforce Account 360
        result.accountSnapshot = RevIQAccountService.getAccountSnapshot(accountId);

        Account acct = result.accountSnapshot.account;
        String domain = extractDomain(acct.Website);

        // Gmail: last 5 email threads
        if (RevIQIntegrationConfig.isAvailable('Gmail')) {
            result.emailThreads = RevIQGmailService.getRecentThreads(domain, 5);
        } else {
            result.unavailableIntegrations.add('Gmail');
        }

        // Gemini Notes: last meeting transcript
        if (RevIQIntegrationConfig.isAvailable('GeminiNotes')) {
            result.geminiNotes = RevIQGeminiNotesService.getRecentNotes(acct.Name, 3);
        } else {
            result.unavailableIntegrations.add('Gemini Notes');
        }

        // Slack: internal messages about account
        if (RevIQIntegrationConfig.isAvailable('Slack')) {
            result.slackMessages = RevIQSlackService.searchMessages(acct.Name, 5);
        } else {
            result.unavailableIntegrations.add('Slack');
        }

        // Google Calendar: 3 available slots
        if (RevIQIntegrationConfig.isAvailable('GoogleCalendar')) {
            result.availableSlots = RevIQGoogleCalendarService.getAvailableSlots(7, 60);
        } else {
            result.unavailableIntegrations.add('Google Calendar');
        }

        return result;
    }

    private static String extractDomain(String website) {
        if (String.isBlank(website)) return '';
        String domain = website.replaceAll('https?://', '').replaceAll('www\\.', '');
        Integer slashIdx = domain.indexOf('/');
        if (slashIdx > 0) domain = domain.substring(0, slashIdx);
        return domain;
    }

    public static String buildBriefText(MeetingPrepResult result) {
        String brief = '**Account Snapshot**\n';
        brief += RevIQAccountService.buildSnapshotSummary(result.accountSnapshot) + '\n\n';

        if (!result.emailThreads.isEmpty()) {
            brief += '**Recent Email Threads** [Gmail]\n';
            for (RevIQGmailService.EmailThread thread : result.emailThreads) {
                brief += '- ' + (thread.subject != null ? thread.subject : 'No subject') + '\n';
            }
            brief += '\n';
        }

        if (!result.geminiNotes.isEmpty()) {
            brief += '**Last Meeting Notes** [Gemini Notes]\n';
            RevIQGeminiNotesService.MeetingNote note = result.geminiNotes[0];
            brief += note.aiSummary != null ? note.aiSummary : 'Meeting notes available.' + '\n\n';
        }

        if (!result.slackMessages.isEmpty()) {
            brief += '**Internal Slack Context**\n';
            for (RevIQSlackService.SlackMessage msg : result.slackMessages) {
                brief += '- ' + (msg.user != null ? msg.user : 'Team') + ': ' + msg.text + '\n';
            }
            brief += '\n';
        }

        if (!result.availableSlots.isEmpty()) {
            brief += '**Available Meeting Slots** [Google Calendar]\n';
            for (RevIQGoogleCalendarService.TimeSlot slot : result.availableSlots) {
                brief += '- ' + slot.displayLabel + '\n';
            }
        }

        if (!result.unavailableIntegrations.isEmpty()) {
            brief += '\n_Note: The following integrations are temporarily unavailable: ' +
                     String.join(result.unavailableIntegrations, ', ') + '_';
        }

        return brief;
    }
}
