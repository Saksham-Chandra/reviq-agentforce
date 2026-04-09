public with sharing class RevIQLinkedInService {

    private static final String INTEGRATION = 'LinkedIn';

    public class EmployerCheckResult {
        public String contactName { get; set; }
        public String currentEmployer { get; set; }
        public String previousEmployer { get; set; }
        public Boolean hasChangedEmployer { get; set; }
        public String linkedInUrl { get; set; }
    }

    public static List<EmployerCheckResult> checkChampionEmployers(List<Contact> contacts) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return new List<EmployerCheckResult>();
        }

        List<EmployerCheckResult> results = new List<EmployerCheckResult>();

        for (Contact contact : contacts) {
            if (String.isBlank(contact.Email)) continue;
            try {
                String encodedEmail = EncodingUtil.urlEncode(contact.Email, 'UTF-8');
                HttpRequest req = new HttpRequest();
                req.setEndpoint('callout:RevIQ_LinkedIn/person?email=' + encodedEmail + '&pretty=true');
                req.setMethod('GET');
                req.setHeader('X-Api-Key', '{!$Credential.RevIQ_LinkedIn.ApiKey}');
                req.setTimeout(10000);

                Http http = new Http();
                HttpResponse res = http.send(req);

                if (res.getStatusCode() == 200) {
                    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                    EmployerCheckResult ecr = new EmployerCheckResult();
                    ecr.contactName = contact.Name;

                    List<Object> experience = (List<Object>) body.get('experience');
                    if (experience != null && !experience.isEmpty()) {
                        Map<String, Object> currentJob = (Map<String, Object>) experience[0];
                        ecr.currentEmployer = (String) ((Map<String, Object>) currentJob.get('company')).get('name');

                        // Compare with Salesforce account name
                        String sfAccountName = contact.Account != null ? contact.Account.Name : '';
                        ecr.hasChangedEmployer = !ecr.currentEmployer.equalsIgnoreCase(sfAccountName);

                        if (experience.size() > 1) {
                            Map<String, Object> prevJob = (Map<String, Object>) experience[1];
                            ecr.previousEmployer = (String) ((Map<String, Object>) prevJob.get('company')).get('name');
                        }
                    }

                    results.add(ecr);
                } else {
                    RevIQIntegrationConfig.recordFailure(INTEGRATION);
                }
            } catch (Exception e) {
                RevIQIntegrationConfig.recordFailure(INTEGRATION);
                System.debug('RevIQLinkedInService error for ' + contact.Name + ': ' + e.getMessage());
            }
        }

        return results;
    }
}
