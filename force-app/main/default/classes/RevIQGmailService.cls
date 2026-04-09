public with sharing class RevIQGmailService {

    private static final String INTEGRATION = 'Gmail';

    public class EmailThread {
        public String subject { get; set; }
        public String snippet { get; set; }
        public String sender { get; set; }
        public String sentDate { get; set; }
        public List<String> unansweredQuestions { get; set; }

        public EmailThread() {
            this.unansweredQuestions = new List<String>();
        }
    }

    public static List<EmailThread> getRecentThreads(String accountDomain, Integer maxThreads) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return new List<EmailThread>();
        }

        List<EmailThread> threads = new List<EmailThread>();
        try {
            String query = EncodingUtil.urlEncode('from:' + accountDomain + ' OR to:' + accountDomain, 'UTF-8');
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:RevIQ_Gmail/gmail/v1/users/me/messages?q=' + query + '&maxResults=' + maxThreads);
            req.setMethod('GET');
            req.setTimeout(10000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                List<Object> messages = (List<Object>) body.get('messages');
                if (messages != null) {
                    for (Object msg : messages) {
                        Map<String, Object> msgMap = (Map<String, Object>) msg;
                        EmailThread thread = new EmailThread();
                        thread.subject = (String) msgMap.get('subject');
                        thread.snippet = (String) msgMap.get('snippet');
                        threads.add(thread);
                    }
                }
            } else {
                RevIQIntegrationConfig.recordFailure(INTEGRATION);
            }
        } catch (Exception e) {
            RevIQIntegrationConfig.recordFailure(INTEGRATION);
            System.debug('RevIQGmailService error: ' + e.getMessage());
        }

        return threads;
    }

    public static String draftEmail(String toAddress, String subject, String body) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return null;
        }

        try {
            String rawEmail = 'To: ' + toAddress + '\nSubject: ' + subject + '\n\n' + body;
            String encodedEmail = EncodingUtil.base64Encode(Blob.valueOf(rawEmail));

            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:RevIQ_Gmail/gmail/v1/users/me/drafts');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(10000);
            req.setBody('{"message":{"raw":"' + encodedEmail + '"}}');

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                return (String) responseMap.get('id');
            }
        } catch (Exception e) {
            RevIQIntegrationConfig.recordFailure(INTEGRATION);
            System.debug('RevIQGmailService draftEmail error: ' + e.getMessage());
        }

        return null;
    }
}
