public with sharing class RevIQPipelineService {

    public class PipelineResult {
        public List<DealCardData> dealCards { get; set; }
        public Integer totalCount { get; set; }
        public Integer redCount { get; set; }
        public Integer amberCount { get; set; }
        public Integer greenCount { get; set; }
        public Decimal totalValue { get; set; }
    }

    public class DealCardData {
        public String opportunityId { get; set; }
        public String name { get; set; }
        public Decimal amount { get; set; }
        public String stage { get; set; }
        public Integer probability { get; set; }
        public Date closeDate { get; set; }
        public Integer riskScore { get; set; }
        public String riskTier { get; set; }
        public String riskReason { get; set; }
        public String nextBestAction { get; set; }
        public String ownerName { get; set; }
    }

    public static PipelineResult getPipelineHealth(Id userId) {
        List<Opportunity> opps = [
            SELECT Id, Name, Amount, StageName, Probability, CloseDate,
                   RevIQ_Risk_Score__c, RevIQ_Risk_Reason__c,
                   RevIQ_Next_Best_Action__c,
                   OwnerId, Owner.Name,
                   LastActivityDate,
                   (SELECT Id FROM Tasks ORDER BY ActivityDate DESC LIMIT 1)
            FROM Opportunity
            WHERE OwnerId = :userId
              AND IsClosed = false
            ORDER BY CloseDate ASC
            LIMIT 50
        ];

        PipelineResult result = new PipelineResult();
        result.dealCards = new List<DealCardData>();
        result.totalCount = opps.size();
        result.redCount = 0;
        result.amberCount = 0;
        result.greenCount = 0;
        result.totalValue = 0;

        for (Opportunity opp : opps) {
            DealCardData card = new DealCardData();
            card.opportunityId = opp.Id;
            card.name = opp.Name;
            card.amount = opp.Amount != null ? opp.Amount : 0;
            card.stage = opp.StageName;
            card.probability = opp.Probability != null ? opp.Probability.intValue() : 0;
            card.closeDate = opp.CloseDate;
            card.ownerName = opp.Owner.Name;

            if (opp.RevIQ_Risk_Score__c != null) {
                card.riskScore = opp.RevIQ_Risk_Score__c.intValue();
                card.riskTier = opp.RevIQ_Risk_Score__c >= 60 ? 'RED' :
                                opp.RevIQ_Risk_Score__c >= 30 ? 'AMBER' : 'GREEN';
                card.riskReason = opp.RevIQ_Risk_Reason__c;
                card.nextBestAction = opp.RevIQ_Next_Best_Action__c;
            } else {
                card.riskScore = 0;
                card.riskTier = 'GREEN';
                card.riskReason = 'Risk score not yet calculated.';
                card.nextBestAction = 'Run risk assessment.';
            }

            if (card.riskTier == 'RED') result.redCount++;
            else if (card.riskTier == 'AMBER') result.amberCount++;
            else result.greenCount++;

            result.totalValue += card.amount;
            result.dealCards.add(card);
        }

        // Sort: RED first, then AMBER, then GREEN
        result.dealCards.sort(new DealCardComparator());
        return result;
    }

    @InvocableMethod(label='Recalculate RevIQ Risk Scores' description='Recalculates risk scores for open opportunities. Called by Flow.')
    public static void recalculateRiskScores(List<Id> userIds) {
        List<Opportunity> toUpdate = new List<Opportunity>();
        List<Opportunity> opps = [
            SELECT Id, StageName, Probability, CloseDate,
                   LastActivityDate, Amount, OwnerId
            FROM Opportunity
            WHERE IsClosed = false
            ORDER BY LastModifiedDate DESC
            LIMIT 200
        ];

        Set<Id> oppIds = new Map<Id, Opportunity>(opps).keySet();
        Set<Id> oppsWithDecisionMaker = new Set<Id>();
        for (OpportunityContactRole ocr : [
            SELECT OpportunityId
            FROM OpportunityContactRole
            WHERE OpportunityId IN :oppIds
              AND (Contact.Title LIKE '%VP%' OR Contact.Title LIKE '%Director%' OR Contact.Title LIKE '%C%O%')
        ]) {
            oppsWithDecisionMaker.add(ocr.OpportunityId);
        }

        Integer teamAvgDays = 21; // default; could be calculated dynamically

        for (Opportunity opp : opps) {
            Integer daysSinceActivity = opp.LastActivityDate != null
                ? Date.today().daysBetween(opp.LastActivityDate) * -1
                : 30;
            daysSinceActivity = Math.abs(daysSinceActivity);

            Integer daysToClose = opp.CloseDate != null
                ? Date.today().daysBetween(opp.CloseDate)
                : 30;

            Boolean hasDecisionMaker = oppsWithDecisionMaker.contains(opp.Id);

            RevIQRiskCalculator.RiskResult rr = RevIQRiskCalculator.calculate(
                daysSinceActivity,
                1.0,   // stageDurationRatio — simplified; full calc needs OpportunityFieldHistory
                0,     // probabilityDropPercent — simplified
                daysToClose,
                opp.Probability != null ? opp.Probability : 50,
                hasDecisionMaker
            );

            Opportunity updated = new Opportunity(Id = opp.Id);
            updated.RevIQ_Risk_Score__c = rr.score;
            updated.RevIQ_Risk_Reason__c = rr.reason;
            updated.RevIQ_Next_Best_Action__c = rr.nextBestAction;
            toUpdate.add(updated);
        }

        if (!toUpdate.isEmpty()) {
            update toUpdate;
        }
    }

    private class DealCardComparator implements Comparator<DealCardData> {
        public Integer compare(DealCardData a, DealCardData b) {
            Integer tierA = a.riskTier == 'RED' ? 0 : a.riskTier == 'AMBER' ? 1 : 2;
            Integer tierB = b.riskTier == 'RED' ? 0 : b.riskTier == 'AMBER' ? 1 : 2;
            if (tierA != tierB) return tierA - tierB;
            return b.riskScore - a.riskScore;
        }
    }
}
