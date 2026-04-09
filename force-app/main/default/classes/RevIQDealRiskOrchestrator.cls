public with sharing class RevIQDealRiskOrchestrator {

    public class RiskAlertResult {
        public List<RevIQPipelineService.DealCardData> atRiskDeals { get; set; }
        public List<RevIQLinkedInService.EmployerCheckResult> championAlerts { get; set; }
        public Boolean slackPosted { get; set; }

        public RiskAlertResult() {
            this.atRiskDeals = new List<RevIQPipelineService.DealCardData>();
            this.championAlerts = new List<RevIQLinkedInService.EmployerCheckResult>();
            this.slackPosted = false;
        }
    }

    public static RiskAlertResult orchestrate(Id userId) {
        RiskAlertResult result = new RiskAlertResult();

        // Get all pipeline deals
        RevIQPipelineService.PipelineResult pipeline = RevIQPipelineService.getPipelineHealth(userId);

        // Filter to RED + AMBER
        for (RevIQPipelineService.DealCardData deal : pipeline.dealCards) {
            if (deal.riskTier == 'RED' || deal.riskTier == 'AMBER') {
                result.atRiskDeals.add(deal);
            }
        }

        // LinkedIn champion check for RED deals
        if (RevIQIntegrationConfig.isAvailable('LinkedIn')) {
            List<Id> redOppIds = new List<Id>();
            for (RevIQPipelineService.DealCardData deal : result.atRiskDeals) {
                if (deal.riskTier == 'RED') {
                    redOppIds.add((Id) deal.opportunityId);
                }
            }

            if (!redOppIds.isEmpty()) {
                List<Id> contactIds = new List<Id>();
                for (OpportunityContactRole ocr : [
                    SELECT ContactId FROM OpportunityContactRole
                    WHERE OpportunityId IN :redOppIds
                ]) {
                    contactIds.add(ocr.ContactId);
                }
                List<Contact> champions = new List<Contact>();
                if (!contactIds.isEmpty()) {
                    champions = [
                        SELECT Id, Name, Email, Title, AccountId, Account.Name
                        FROM Contact
                        WHERE Id IN :contactIds
                          AND (Title LIKE '%VP%' OR Title LIKE '%Director%' OR Title LIKE '%C%O%')
                        LIMIT 20
                    ];
                }
                result.championAlerts = RevIQLinkedInService.checkChampionEmployers(champions);
            }
        }

        // Post CRITICAL alerts to Slack
        if (RevIQIntegrationConfig.isAvailable('Slack') && !result.atRiskDeals.isEmpty()) {
            List<Object> blocks = buildRiskAlertBlocks(result);
            RevIQSlackService.postMessage('deals-at-risk', 'RevIQ Deal Risk Alert', blocks);
            result.slackPosted = true;
        }

        return result;
    }

    private static List<Object> buildRiskAlertBlocks(RiskAlertResult result) {
        List<Object> blocks = new List<Object>();
        blocks.add(new Map<String, Object>{
            'type' => 'header',
            'text' => new Map<String, Object>{'type' => 'plain_text', 'text' => 'RevIQ Deal Risk Alerts'}
        });

        for (RevIQPipelineService.DealCardData deal : result.atRiskDeals) {
            String emoji = deal.riskTier == 'RED' ? ':red_circle: CRITICAL' : ':large_yellow_circle: WARNING';
            blocks.add(new Map<String, Object>{
                'type' => 'section',
                'text' => new Map<String, Object>{
                    'type' => 'mrkdwn',
                    'text' => emoji + ' — *' + deal.name + '*\n' + deal.riskReason
                }
            });
        }

        for (RevIQLinkedInService.EmployerCheckResult ecr : result.championAlerts) {
            if (ecr.hasChangedEmployer) {
                blocks.add(new Map<String, Object>{
                    'type' => 'section',
                    'text' => new Map<String, Object>{
                        'type' => 'mrkdwn',
                        'text' => ':warning: *Champion Alert*: ' + ecr.contactName +
                                  ' has moved from ' + ecr.previousEmployer + ' to ' + ecr.currentEmployer
                    }
                });
            }
        }

        return blocks;
    }
}
