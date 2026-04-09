public with sharing class RevIQAdminSetupController {

    @AuraEnabled(cacheable=true)
    public static List<IntegrationStatus> getIntegrationStatuses() {
        List<IntegrationStatus> statuses = new List<IntegrationStatus>();
        List<RevIQ_Integration_Config__mdt> configs = [
            SELECT DeveloperName, Label, Is_Enabled__c, Named_Credential_Name__c, Circuit_Breaker_Failures__c
            FROM RevIQ_Integration_Config__mdt
            ORDER BY Label
        ];
        for (RevIQ_Integration_Config__mdt cfg : configs) {
            statuses.add(new IntegrationStatus(cfg));
        }
        return statuses;
    }

    public class IntegrationStatus {
        @AuraEnabled public String developerName { get; set; }
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public Boolean isEnabled { get; set; }
        @AuraEnabled public String namedCredentialName { get; set; }
        @AuraEnabled public Integer failureCount { get; set; }
        @AuraEnabled public Boolean circuitOpen { get; set; }

        public IntegrationStatus(RevIQ_Integration_Config__mdt cfg) {
            this.developerName = cfg.DeveloperName;
            this.label = cfg.Label;
            this.isEnabled = cfg.Is_Enabled__c;
            this.namedCredentialName = cfg.Named_Credential_Name__c;
            this.failureCount = cfg.Circuit_Breaker_Failures__c != null ? cfg.Circuit_Breaker_Failures__c.intValue() : 0;
            this.circuitOpen = this.failureCount >= 5;
        }
    }
}
