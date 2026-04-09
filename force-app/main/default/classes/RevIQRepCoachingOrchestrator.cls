public with sharing class RevIQRepCoachingOrchestrator {

    public class CoachingResult {
        public String transcriptExcerpt { get; set; }
        public String playbook { get; set; }
        public List<String> actionItems { get; set; }
        public String coachingScript { get; set; }
        public Boolean slackPosted { get; set; }

        public CoachingResult() {
            this.actionItems = new List<String>();
            this.slackPosted = false;
        }
    }

    public static CoachingResult orchestrate(String topic, Id opportunityId, Id userId) {
        CoachingResult result = new CoachingResult();

        // Gemini Notes: find relevant transcript excerpt
        if (RevIQIntegrationConfig.isAvailable('GeminiNotes') && opportunityId != null) {
            List<Opportunity> opps = [SELECT AccountId, Account.Name FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
            if (!opps.isEmpty()) {
                List<RevIQGeminiNotesService.MeetingNote> notes = RevIQGeminiNotesService.getRecentNotes(opps[0].Account.Name, 1);
                if (!notes.isEmpty()) {
                    result.transcriptExcerpt = notes[0].transcriptExcerpt;
                }
            }
        }

        // Salesforce Knowledge: search for playbook (dynamic SOQL — Knowledge may not be enabled)
        try {
            List<SObject> articles = Database.query(
                'SELECT Id, Title, Summary FROM KnowledgeArticleVersion ' +
                'WHERE PublishStatus = \'Online\' AND Language = \'en_US\' ' +
                'AND Title LIKE \'%' + String.escapeSingleQuotes(topic) + '%\' ' +
                'LIMIT 3'
            );
            if (!articles.isEmpty()) {
                result.playbook = (String) articles[0].get('Summary');
            }
        } catch (Exception e) {
            System.debug('RevIQ: Knowledge not available or query failed — ' + e.getMessage());
        }

        // Build coaching script
        result.coachingScript = buildCoachingScript(topic, result.transcriptExcerpt, result.playbook);
        result.actionItems = buildActionItems(topic);

        // Log coaching session
        RevIQ_Coaching_Log__c log = new RevIQ_Coaching_Log__c(
            Rep__c = userId,
            Opportunity__c = opportunityId,
            Topic__c = topic,
            Coaching_Notes__c = result.coachingScript,
            Session_Date__c = Datetime.now()
        );
        insert log;

        // Post to Slack DM
        if (RevIQIntegrationConfig.isAvailable('Slack')) {
            String slackText = 'RevIQ Coaching Session: *' + topic + '*\n' + result.coachingScript;
            RevIQSlackService.postMessage('@' + UserInfo.getUserName(), slackText, null);
            log.Slack_Posted__c = true;
            update log;
            result.slackPosted = true;
        }

        return result;
    }

    private static String buildCoachingScript(String topic, String transcriptExcerpt, String playbook) {
        String script = 'Here is your coaching for handling *' + topic + '*:\n\n';
        if (String.isNotBlank(transcriptExcerpt)) {
            script += '**From your last call:**\n' + transcriptExcerpt + '\n\n';
        }
        if (String.isNotBlank(playbook)) {
            script += '**Recommended Approach (Sales Playbook):**\n' + playbook + '\n\n';
        }
        script += '**Ready-to-use reframe:**\n"I understand cost is a key factor. Let me show you the ROI our customers typically see in the first 90 days..."';
        return script;
    }

    private static List<String> buildActionItems(String topic) {
        List<String> items = new List<String>{
            'Send a value-add follow-up email within 24 hours',
            'Share a relevant customer case study',
            'Schedule a ROI review call with the economic buyer'
        };
        return items;
    }
}
