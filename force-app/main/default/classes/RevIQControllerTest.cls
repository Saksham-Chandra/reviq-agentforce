@isTest
private class RevIQControllerTest {

    @TestSetup
    static void makeData() {
        Account acct = new Account(Name = 'Test Corp', Website = 'https://testcorp.com');
        insert acct;

        Contact con = new Contact(
            FirstName = 'Jane',
            LastName = 'VP Test',
            Email = 'jane@testcorp.com',
            Title = 'VP Engineering',
            AccountId = acct.Id
        );
        insert con;

        Opportunity opp = new Opportunity(
            Name = 'Test Deal',
            AccountId = acct.Id,
            StageName = 'Proposal/Price Quote',
            CloseDate = Date.today().addDays(30),
            Amount = 75000,
            Probability = 60
        );
        insert opp;
    }

    @isTest
    static void testRiskCalculator_RedScenario() {
        RevIQRiskCalculator.RiskResult result = RevIQRiskCalculator.calculate(
            15,    // 15 days no activity
            2.5,   // 2.5x stage duration
            25,    // 25% probability drop
            5,     // 5 days to close
            35,    // 35% win probability
            false  // no decision maker
        );

        System.assert(result.score >= 60, 'Expected RED score, got: ' + result.score);
        System.assertEquals('RED', result.tier);
        System.assertNotEquals(null, result.nextBestAction);
    }

    @isTest
    static void testRiskCalculator_GreenScenario() {
        RevIQRiskCalculator.RiskResult result = RevIQRiskCalculator.calculate(
            1,    // 1 day since activity
            0.8,  // under team average
            0,    // no probability drop
            45,   // 45 days to close
            80,   // 80% win probability
            true  // has decision maker
        );

        System.assert(result.score < 30, 'Expected GREEN score, got: ' + result.score);
        System.assertEquals('GREEN', result.tier);
    }

    @isTest
    static void testPipelineService() {
        Test.startTest();
        RevIQPipelineService.PipelineResult result = RevIQPipelineService.getPipelineHealth(UserInfo.getUserId());
        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assertNotEquals(null, result.dealCards);
    }

    @isTest
    static void testAccountService() {
        Account acct = [SELECT Id FROM Account WHERE Name = 'Test Corp' LIMIT 1];
        Test.startTest();
        RevIQAccountService.AccountSnapshot snap = RevIQAccountService.getAccountSnapshot(acct.Id);
        Test.stopTest();

        System.assertNotEquals(null, snap);
        System.assertEquals('Test Corp', snap.account.Name);
    }

    @isTest
    static void testControllerMeetingPrepNoContext() {
        Test.startTest();
        RevIQController.AgentResponse resp = RevIQController.processMessage('Prep me for my call', 'Account', null);
        Test.stopTest();

        System.assertNotEquals(null, resp);
        System.assertNotEquals(null, resp.text);
    }

    @isTest
    static void testControllerPipelineIntent() {
        Test.startTest();
        RevIQController.AgentResponse resp = RevIQController.processMessage('How is Q2 looking?', null, null);
        Test.stopTest();

        System.assertNotEquals(null, resp);
        System.assertEquals('PIPELINE', resp.type);
    }

    @isTest
    static void testControllerDealRisk() {
        Test.startTest();
        RevIQController.AgentResponse resp = RevIQController.processMessage('Show me at-risk deals', null, null);
        Test.stopTest();

        System.assertNotEquals(null, resp);
        System.assertEquals('DEAL_RISK', resp.type);
    }

    @isTest
    static void testControllerCoaching() {
        Test.startTest();
        RevIQController.AgentResponse resp = RevIQController.processMessage('How do I handle a pricing objection?', null, null);
        Test.stopTest();

        System.assertNotEquals(null, resp);
        System.assertEquals('COACHING', resp.type);
    }

    @isTest
    static void testControllerUnknownIntent() {
        Test.startTest();
        RevIQController.AgentResponse resp = RevIQController.processMessage('Hello there', null, null);
        Test.stopTest();

        System.assertNotEquals(null, resp);
        System.assertEquals('TEXT', resp.type);
    }

    @isTest
    static void testInvocableRiskRecalc() {
        Test.startTest();
        RevIQPipelineService.recalculateRiskScores(new List<Id>{ UserInfo.getUserId() });
        Test.stopTest();
        // No exception = pass
        System.assert(true);
    }
}
