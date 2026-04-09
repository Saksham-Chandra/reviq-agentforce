public with sharing class RevIQRiskCalculator {

    public class RiskResult {
        public Integer score { get; set; }
        public String tier { get; set; } // GREEN, AMBER, RED
        public String reason { get; set; }
        public String nextBestAction { get; set; }

        public RiskResult(Integer score, String tier, String reason, String nextBestAction) {
            this.score = score;
            this.tier = tier;
            this.reason = reason;
            this.nextBestAction = nextBestAction;
        }
    }

    public static RiskResult calculate(
        Integer daysSinceLastActivity,
        Decimal stageDurationRatio,     // actual days / team average days in stage
        Decimal probabilityDropPercent, // e.g. 15 means dropped 15%
        Integer daysToCloseDate,
        Decimal winProbability,
        Boolean hasDecisionMakerContact
    ) {
        Integer score = 0;
        List<String> reasons = new List<String>();

        // Signal 1: Days since last activity (max 35 pts)
        if (daysSinceLastActivity >= 11) {
            score += 35;
            reasons.add('No activity for ' + daysSinceLastActivity + ' days');
        } else if (daysSinceLastActivity >= 6) {
            score += 22;
            reasons.add('Activity gap of ' + daysSinceLastActivity + ' days');
        } else if (daysSinceLastActivity >= 3) {
            score += 10;
            reasons.add('Light activity (' + daysSinceLastActivity + ' days since last touch)');
        }

        // Signal 2: Stage duration vs team average (max 25 pts)
        if (stageDurationRatio >= 2.0) {
            score += 25;
            reasons.add('Deal is 2x longer in stage than team average');
        } else if (stageDurationRatio >= 1.5) {
            score += 16;
            reasons.add('Deal is 1.5x longer in stage than team average');
        }

        // Signal 3: Win probability drop in last 14 days (max 20 pts)
        if (probabilityDropPercent >= 20) {
            score += 20;
            reasons.add('Probability dropped ' + probabilityDropPercent.intValue() + '% in 14 days');
        } else if (probabilityDropPercent >= 10) {
            score += 7;
            reasons.add('Probability slipping (-' + probabilityDropPercent.intValue() + '%)');
        }

        // Signal 4: Close date proximity with low probability (max 10 pts)
        if (daysToCloseDate < 7 && winProbability < 50) {
            score += 10;
            reasons.add('Closing in ' + daysToCloseDate + ' days with only ' + winProbability.intValue() + '% probability');
        }

        // Signal 5: No decision-maker contact (max 10 pts)
        if (!hasDecisionMakerContact) {
            score += 10;
            reasons.add('No VP/Director/C-level contact mapped to this deal');
        }

        // Cap at 100
        score = Math.min(score, 100);

        String tier;
        String nextBestAction;
        if (score >= 60) {
            tier = 'RED';
            nextBestAction = buildRedAction(reasons);
        } else if (score >= 30) {
            tier = 'AMBER';
            nextBestAction = buildAmberAction(reasons);
        } else {
            tier = 'GREEN';
            nextBestAction = 'Continue current engagement cadence. Deal is tracking well.';
        }

        String reason = reasons.isEmpty() ? 'No significant risk signals detected.' : String.join(reasons, ' | ');
        return new RiskResult(score, tier, reason, nextBestAction);
    }

    private static String buildRedAction(List<String> reasons) {
        if (reasons.size() > 0 && reasons[0].containsIgnoreCase('activity')) {
            return 'URGENT: Re-engage immediately. Call or email within 24 hours. Consider executive sponsor involvement.';
        }
        if (reasons.size() > 0 && reasons[0].containsIgnoreCase('probability')) {
            return 'URGENT: Schedule a discovery refresh call. Understand what changed. Escalate to manager.';
        }
        return 'URGENT: Review deal with manager. Create a rescue plan within 48 hours.';
    }

    private static String buildAmberAction(List<String> reasons) {
        if (reasons.size() > 0 && reasons[0].containsIgnoreCase('decision')) {
            return 'Map decision makers. Request intro to economic buyer via champion.';
        }
        return 'Increase engagement cadence. Send a value-add touchpoint this week.';
    }
}
