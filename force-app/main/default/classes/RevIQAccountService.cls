public with sharing class RevIQAccountService {

    public class AccountSnapshot {
        public Account account { get; set; }
        public List<Contact> keyContacts { get; set; }
        public List<Opportunity> openOpportunities { get; set; }
        public List<Case> recentCases { get; set; }
        public List<Task> recentActivity { get; set; }
        public List<Event> upcomingEvents { get; set; }
    }

    public static AccountSnapshot getAccountSnapshot(Id accountId) {
        AccountSnapshot snap = new AccountSnapshot();

        snap.account = [
            SELECT Id, Name, Industry, AnnualRevenue, NumberOfEmployees,
                   BillingCity, BillingCountry, Website, Description,
                   OwnerId, Owner.Name, LastActivityDate
            FROM Account
            WHERE Id = :accountId
            LIMIT 1
        ];

        snap.keyContacts = [
            SELECT Id, Name, Title, Email, Phone, Department
            FROM Contact
            WHERE AccountId = :accountId
              AND (Title LIKE '%VP%' OR Title LIKE '%Director%'
                   OR Title LIKE '%C%O%' OR Title LIKE '%President%'
                   OR Title LIKE '%Head%')
            ORDER BY LastModifiedDate DESC
            LIMIT 10
        ];

        snap.openOpportunities = [
            SELECT Id, Name, Amount, StageName, Probability, CloseDate,
                   RevIQ_Risk_Score__c, RevIQ_Risk_Reason__c, RevIQ_Next_Best_Action__c,
                   OwnerId, Owner.Name
            FROM Opportunity
            WHERE AccountId = :accountId
              AND IsClosed = false
            ORDER BY CloseDate ASC
            LIMIT 5
        ];

        snap.recentCases = [
            SELECT Id, Subject, Status, Priority, CreatedDate, Description
            FROM Case
            WHERE AccountId = :accountId
            ORDER BY CreatedDate DESC
            LIMIT 5
        ];

        snap.recentActivity = [
            SELECT Id, Subject, ActivityDate, Status, Description, OwnerId, Owner.Name
            FROM Task
            WHERE WhatId = :accountId
            ORDER BY ActivityDate DESC
            LIMIT 10
        ];

        snap.upcomingEvents = [
            SELECT Id, Subject, StartDateTime, EndDateTime, Description
            FROM Event
            WHERE WhatId = :accountId
              AND StartDateTime >= :Datetime.now()
            ORDER BY StartDateTime ASC
            LIMIT 5
        ];

        return snap;
    }

    public static String buildSnapshotSummary(AccountSnapshot snap) {
        String summary = 'Account: ' + snap.account.Name;
        summary += '\nIndustry: ' + (snap.account.Industry != null ? snap.account.Industry : 'Unknown');
        summary += '\nOpen Opportunities: ' + snap.openOpportunities.size();
        summary += '\nOpen Cases: ' + snap.recentCases.size();
        summary += '\nKey Contacts: ' + snap.keyContacts.size();
        return summary;
    }
}
