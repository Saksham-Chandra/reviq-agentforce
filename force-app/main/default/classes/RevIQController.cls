public with sharing class RevIQController {

    @AuraEnabled
    public static AgentResponse processMessage(String userMessage, String contextType, String contextId) {
        AgentResponse response = new AgentResponse();
        response.sources = new List<String>();

        String lowerMsg = userMessage.toLowerCase();

        try {
            if (lowerMsg.contains('prep') || lowerMsg.contains('meeting') || lowerMsg.contains('call')) {
                response = handleMeetingPrep(contextId);
            } else if (lowerMsg.contains('pipeline') || lowerMsg.contains('q1') || lowerMsg.contains('q2') ||
                       lowerMsg.contains('q3') || lowerMsg.contains('q4') || lowerMsg.contains('quarter')) {
                response = handlePipelineHealth();
            } else if (lowerMsg.contains('risk') || lowerMsg.contains('at-risk') || lowerMsg.contains('stall')) {
                response = handleDealRisk();
            } else if (lowerMsg.contains('coach') || lowerMsg.contains('objection') || lowerMsg.contains('handle')) {
                response = handleRepCoaching(userMessage, contextId);
            } else {
                response.text = 'I can help you with:\n' +
                                '- **Meeting Prep** ("Prep me for my Acme call")\n' +
                                '- **Pipeline Health** ("How is Q2 looking?")\n' +
                                '- **Deal Risk Alerts** ("Show me at-risk deals")\n' +
                                '- **Rep Coaching** ("How do I handle a pricing objection?")\n\n' +
                                'What would you like to explore?';
                response.type = 'TEXT';
            }
        } catch (Exception e) {
            response.text = 'I encountered an error: ' + e.getMessage() + '. Please try again.';
            response.type = 'TEXT';
            System.debug('RevIQController error: ' + e.getStackTraceString());
        }

        return response;
    }

    private static AgentResponse handleMeetingPrep(String accountId) {
        AgentResponse response = new AgentResponse();

        if (String.isBlank(accountId)) {
            response.text = 'Please open an Account record and try again, or tell me which account to prep for.';
            response.type = 'TEXT';
            return response;
        }

        RevIQMeetingPrepOrchestrator.MeetingPrepResult prep =
            RevIQMeetingPrepOrchestrator.orchestrate((Id) accountId);

        response.text = RevIQMeetingPrepOrchestrator.buildBriefText(prep);
        response.type = 'MEETING_PREP';
        response.sources.add('Salesforce');
        if (!prep.emailThreads.isEmpty()) response.sources.add('Gmail');
        if (!prep.geminiNotes.isEmpty()) response.sources.add('Gemini Notes');
        if (!prep.slackMessages.isEmpty()) response.sources.add('Slack');
        if (!prep.availableSlots.isEmpty()) response.sources.add('Google Calendar');
        response.availableSlots = prep.availableSlots;

        return response;
    }

    private static AgentResponse handlePipelineHealth() {
        AgentResponse response = new AgentResponse();

        RevIQPipelineService.PipelineResult pipeline =
            RevIQPipelineHealthOrchestrator.orchestrate(UserInfo.getUserId());

        response.text = RevIQPipelineHealthOrchestrator.buildSummaryText(pipeline);
        response.type = 'PIPELINE';
        response.dealCards = pipeline.dealCards;
        response.sources.add('Salesforce');
        if (RevIQIntegrationConfig.isAvailable('Slack')) response.sources.add('Slack');

        return response;
    }

    private static AgentResponse handleDealRisk() {
        AgentResponse response = new AgentResponse();

        RevIQDealRiskOrchestrator.RiskAlertResult riskResult =
            RevIQDealRiskOrchestrator.orchestrate(UserInfo.getUserId());

        response.text = 'Found *' + riskResult.atRiskDeals.size() + ' deals* needing attention.';
        if (!riskResult.championAlerts.isEmpty()) {
            Integer changed = 0;
            for (RevIQLinkedInService.EmployerCheckResult ecr : riskResult.championAlerts) {
                if (ecr.hasChangedEmployer) changed++;
            }
            if (changed > 0) {
                response.text += ' :warning: *' + changed + ' champion(s) have changed employer* — this is a critical risk signal!';
            }
        }
        if (riskResult.slackPosted) {
            response.text += '\nA full alert has been posted to #deals-at-risk in Slack.';
        }

        response.type = 'DEAL_RISK';
        response.dealCards = riskResult.atRiskDeals;
        response.sources.add('Salesforce');
        if (RevIQIntegrationConfig.isAvailable('LinkedIn')) response.sources.add('LinkedIn/PDL');
        if (RevIQIntegrationConfig.isAvailable('Slack')) response.sources.add('Slack');

        return response;
    }

    private static AgentResponse handleRepCoaching(String userMessage, String opportunityId) {
        AgentResponse response = new AgentResponse();

        String topic = 'Pricing Objection'; // default; could be extracted via NLP
        if (userMessage.containsIgnoreCase('champion')) topic = 'Champion Change';
        else if (userMessage.containsIgnoreCase('competi')) topic = 'Competition';
        else if (userMessage.containsIgnoreCase('procurement')) topic = 'Procurement';
        else if (userMessage.containsIgnoreCase('technical')) topic = 'Technical';

        Id oppId = String.isNotBlank(opportunityId) ? (Id) opportunityId : null;

        RevIQRepCoachingOrchestrator.CoachingResult coaching =
            RevIQRepCoachingOrchestrator.orchestrate(topic, oppId, UserInfo.getUserId());

        response.text = coaching.coachingScript;
        response.type = 'COACHING';
        response.sources.add('Salesforce');
        if (String.isNotBlank(coaching.transcriptExcerpt)) response.sources.add('Gemini Notes');
        if (coaching.slackPosted) response.sources.add('Slack');

        return response;
    }

    public class AgentResponse {
        @AuraEnabled public String text { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public List<String> sources { get; set; }
        @AuraEnabled public List<RevIQPipelineService.DealCardData> dealCards { get; set; }
        @AuraEnabled public List<RevIQGoogleCalendarService.TimeSlot> availableSlots { get; set; }
    }
}
