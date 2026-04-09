public with sharing class RevIQIntegrationConfig {

    private static final Integer CIRCUIT_BREAKER_THRESHOLD = 5;
    private static Map<String, RevIQ_Integration_Config__mdt> configCache;

    public class IntegrationConfig {
        public Boolean isEnabled { get; set; }
        public String namedCredentialName { get; set; }
        public Boolean circuitOpen { get; set; }

        public IntegrationConfig(RevIQ_Integration_Config__mdt record) {
            this.isEnabled = record.Is_Enabled__c;
            this.namedCredentialName = record.Named_Credential_Name__c;
            this.circuitOpen = (record.Circuit_Breaker_Failures__c != null &&
                                record.Circuit_Breaker_Failures__c >= CIRCUIT_BREAKER_THRESHOLD);
        }
    }

    public static Boolean isAvailable(String integrationName) {
        loadCache();
        if (!configCache.containsKey(integrationName)) {
            return false;
        }
        IntegrationConfig cfg = new IntegrationConfig(configCache.get(integrationName));
        return cfg.isEnabled && !cfg.circuitOpen;
    }

    public static String getNamedCredential(String integrationName) {
        loadCache();
        if (!configCache.containsKey(integrationName)) {
            return null;
        }
        return configCache.get(integrationName).Named_Credential_Name__c;
    }

    public static IntegrationConfig getConfig(String integrationName) {
        loadCache();
        if (!configCache.containsKey(integrationName)) {
            return null;
        }
        return new IntegrationConfig(configCache.get(integrationName));
    }

    private static void loadCache() {
        if (configCache != null) return;
        configCache = new Map<String, RevIQ_Integration_Config__mdt>();
        for (RevIQ_Integration_Config__mdt record : [
            SELECT DeveloperName, Is_Enabled__c, Named_Credential_Name__c, Circuit_Breaker_Failures__c
            FROM RevIQ_Integration_Config__mdt
        ]) {
            configCache.put(record.DeveloperName, record);
        }
    }

    // Called by services when a callout fails — logs the failure.
    // Circuit_Breaker_Failures__c is incremented manually by admins via the CMT UI
    // or via a separate scheduled job; CMT records cannot be updated via Apex DML.
    public static void recordFailure(String integrationName) {
        System.debug('RevIQ circuit breaker: failure recorded for ' + integrationName);
        // Evict from cache so next call re-queries the CMT record
        if (configCache != null) {
            configCache.remove(integrationName);
        }
    }
}
