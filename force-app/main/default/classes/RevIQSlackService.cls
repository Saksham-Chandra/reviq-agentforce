public with sharing class RevIQSlackService {

    private static final String INTEGRATION = 'Slack';

    public class SlackMessage {
        public String text { get; set; }
        public String user { get; set; }
        public String timestamp { get; set; }
        public String channel { get; set; }
    }

    public static List<SlackMessage> searchMessages(String query, Integer maxResults) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return new List<SlackMessage>();
        }

        List<SlackMessage> messages = new List<SlackMessage>();
        try {
            String encodedQuery = EncodingUtil.urlEncode(query, 'UTF-8');
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:RevIQ_Slack/search.messages?query=' + encodedQuery + '&count=' + maxResults);
            req.setMethod('GET');
            req.setTimeout(10000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                Map<String, Object> msgs = (Map<String, Object>) body.get('messages');
                if (msgs != null) {
                    List<Object> matchList = (List<Object>) msgs.get('matches');
                    if (matchList != null) {
                        for (Object match : matchList) {
                            Map<String, Object> m = (Map<String, Object>) match;
                            SlackMessage msg = new SlackMessage();
                            msg.text = (String) m.get('text');
                            msg.user = (String) m.get('username');
                            msg.timestamp = (String) m.get('ts');
                            msg.channel = String.valueOf(((Map<String, Object>) m.get('channel')).get('name'));
                            messages.add(msg);
                        }
                    }
                }
            } else {
                RevIQIntegrationConfig.recordFailure(INTEGRATION);
            }
        } catch (Exception e) {
            RevIQIntegrationConfig.recordFailure(INTEGRATION);
            System.debug('RevIQSlackService search error: ' + e.getMessage());
        }

        return messages;
    }

    public static Boolean postMessage(String channel, String text, List<Object> blocks) {
        if (!RevIQIntegrationConfig.isAvailable(INTEGRATION)) {
            return false;
        }

        try {
            Map<String, Object> payload = new Map<String, Object>{
                'channel' => channel,
                'text' => text
            };
            if (blocks != null && !blocks.isEmpty()) {
                payload.put('blocks', blocks);
            }

            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:RevIQ_Slack/chat.postMessage');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(10000);
            req.setBody(JSON.serialize(payload));

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                return (Boolean) body.get('ok');
            } else {
                RevIQIntegrationConfig.recordFailure(INTEGRATION);
            }
        } catch (Exception e) {
            RevIQIntegrationConfig.recordFailure(INTEGRATION);
            System.debug('RevIQSlackService postMessage error: ' + e.getMessage());
        }

        return false;
    }

    public static List<Object> buildPipelineSummaryBlocks(RevIQPipelineService.PipelineResult pipeline) {
        List<Object> blocks = new List<Object>();

        blocks.add(new Map<String, Object>{
            'type' => 'header',
            'text' => new Map<String, Object>{'type' => 'plain_text', 'text' => 'RevIQ Pipeline Summary'}
        });

        String summary = '*Total Deals:* ' + pipeline.totalCount +
                         ' | :red_circle: RED: ' + pipeline.redCount +
                         ' | :large_yellow_circle: AMBER: ' + pipeline.amberCount +
                         ' | :large_green_circle: GREEN: ' + pipeline.greenCount +
                         '\n*Total Pipeline Value:* $' + String.valueOf(pipeline.totalValue.longValue());

        blocks.add(new Map<String, Object>{
            'type' => 'section',
            'text' => new Map<String, Object>{'type' => 'mrkdwn', 'text' => summary}
        });

        for (RevIQPipelineService.DealCardData deal : pipeline.dealCards) {
            if (deal.riskTier == 'RED' || deal.riskTier == 'AMBER') {
                String emoji = deal.riskTier == 'RED' ? ':red_circle:' : ':large_yellow_circle:';
                String dealText = emoji + ' *' + deal.name + '*\n' +
                                  'Stage: ' + deal.stage + ' | Amount: $' + deal.amount.longValue() +
                                  ' | Close: ' + String.valueOf(deal.closeDate) +
                                  '\n_' + deal.riskReason + '_';
                blocks.add(new Map<String, Object>{
                    'type' => 'section',
                    'text' => new Map<String, Object>{'type' => 'mrkdwn', 'text' => dealText}
                });
            }
        }

        return blocks;
    }
}
