public with sharing class RevIQPipelineHealthOrchestrator {

    public static RevIQPipelineService.PipelineResult orchestrate(Id userId) {
        RevIQPipelineService.PipelineResult pipeline = RevIQPipelineService.getPipelineHealth(userId);

        // Auto-push to Slack if there are RED deals
        if (pipeline.redCount > 0 && RevIQIntegrationConfig.isAvailable('Slack')) {
            List<Object> blocks = RevIQSlackService.buildPipelineSummaryBlocks(pipeline);
            RevIQSlackService.postMessage('pipeline', 'Pipeline Health Alert', blocks);
        }

        return pipeline;
    }

    public static String buildSummaryText(RevIQPipelineService.PipelineResult pipeline) {
        String summary = 'Your pipeline has *' + pipeline.totalCount + ' open deals* worth $' +
                         pipeline.totalValue.longValue() + '.\n\n';
        summary += ':red_circle: RED (intervene): ' + pipeline.redCount + '\n';
        summary += ':large_yellow_circle: AMBER (watch): ' + pipeline.amberCount + '\n';
        summary += ':large_green_circle: GREEN (healthy): ' + pipeline.greenCount + '\n\n';

        if (pipeline.redCount > 0) {
            summary += 'I have pushed a summary to your #pipeline Slack channel.\n';
        }

        return summary;
    }
}
