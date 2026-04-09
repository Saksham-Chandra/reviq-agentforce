# RevIQ — Product Requirements Document

**Version:** 1.0  
**Date:** 2026-04-09  
**Author:** Forsys Inc.  
**Status:** In Development  

---

## 1. Executive Summary

RevIQ is a custom AI sales copilot built on Salesforce Agentforce. It gives B2B sales reps a single AI assistant—embedded directly in Salesforce—that aggregates intelligence from six live data sources and delivers it through a richly formatted chat interface. It is a bundleable, sellable Agentforce accelerator designed to be deployed within any Salesforce Sales Cloud org in under one hour.

---

## 2. Problem Statement

B2B sales reps spend 30–40% of their time context-switching between tools (CRM, email, Slack, calendar, LinkedIn) before a meeting, during a pipeline review, or when handling a coaching moment. This fragmentation causes:

- **Missed signals** — at-risk deals go unnoticed because risk data lives across three systems
- **Poor meeting prep** — reps walk into calls without knowing the latest email thread or meeting notes
- **Delayed coaching** — managers have no lightweight, in-context way to coach reps on live deals
- **Champion blind spots** — when a deal champion changes jobs, no alert fires

RevIQ solves all four by pulling every relevant signal into a single AI-powered response inside Salesforce.

---

## 3. Goals and Success Metrics

| Goal | Metric | Target |
|---|---|---|
| Reduce pre-meeting prep time | Minutes spent per meeting prep | ≤ 3 min (from ~20 min) |
| Increase pipeline review accuracy | % of at-risk deals caught before slip | > 80% |
| Improve rep win rate (YoY) | Closed-won rate | +5–10 pp over 6 months |
| Champion job-change detection | Time-to-alert after job change | < 24 hours |
| Agentforce accelerator sales | # of partner deployments | 10+ in Year 1 |

---

## 4. Scope

### 4.1 In Scope
- Custom LWC chatbot embedded in Salesforce (`reviqChatbot`)
- 4 Agentforce agent topics (Meeting Prep, Pipeline Health, Deal Risk, Rep Coaching)
- 10 callable agent functions backed by Apex
- 5 third-party integrations via Named Credentials (Gmail, Google Calendar, Gemini Notes, Slack, LinkedIn/PDL)
- Risk scoring engine (`RevIQRiskCalculator`) with 5 signals
- Admin setup panel for toggling integrations
- Custom object for coaching session logging (`RevIQ_Coaching_Log__c`)
- Automated risk score recalculation via Flow + `@InvocableMethod`

### 4.2 Out of Scope (v1)
- Native mobile (Salesforce Mobile App)
- Multi-language support
- Custom LLM fine-tuning
- Data Cloud (Data360) integration (future roadmap)
- Automated LinkedIn OAuth (manual PDL API key for v1)

---

## 5. User Personas

### Primary: Account Executive (AE)
- Uses RevIQ daily for meeting prep and pipeline reviews
- Needs quick, sourced answers — no generic AI fluff
- Accesses via Opportunity/Account record page sidebar

### Secondary: Sales Manager
- Uses Deal Risk Alerts and Coaching topics
- Receives Slack summaries of RED deals automatically
- Reviews coaching logs in `RevIQ_Coaching_Log__c`

### Tertiary: Salesforce Admin
- Deploys and configures RevIQ via `reviqAdminSetup` LWC
- Toggles integrations on/off per environment
- Manages Named Credential OAuth flows

---

## 6. Agent Topics — Detailed Requirements

### 6.1 Meeting Prep

**Trigger phrases:** "prep me for", "prepare for", "brief me on", "what should I know about"

**Inputs collected in parallel:**
| Source | Data Pulled | Apex Class |
|---|---|---|
| Salesforce | Account 360 (contacts, opps, cases, activity) | `RevIQAccountService` |
| Gmail | Last 5 email threads with the account domain | `RevIQGmailService` |
| Gemini Notes | AI meeting transcript from last Google Meet | `RevIQGeminiNotesService` |
| Slack | Internal messages mentioning account name | `RevIQSlackService` |
| Google Calendar | Rep's next 3 available 60-min slots | `RevIQGoogleCalendarService` |

**Output format:**
1. Account Snapshot (3–5 bullets, sourced)
2. Likely Objections (based on email + notes history)
3. Talking Points (3 evidence-backed starters)
4. Key Contacts (who should be in the room)
5. Recommended Next Step (1 CTA + meeting slot offer)

**LLM Prompt Template:** `RevIQ_MeetingPrep_Prompt` (flex, 5 inputs)

---

### 6.2 Pipeline Health

**Trigger phrases:** "pipeline", "forecast", "Q1/Q2/Q3/Q4", "how is my quarter", "how is Q[n]"

**Processing:**
1. Query all open opps for current user (SOQL, `RevIQPipelineService`)
2. Apply risk scores from `RevIQ_Risk_Score__c` field (calculated by Flow)
3. Sort: RED → AMBER → GREEN
4. Post Slack summary to `#pipeline` channel (optional)

**Output format:**
- Overall health verdict (one sentence + emoji)
- RED deal cards with risk reason + next action
- AMBER watch list
- GREEN deals closest to close
- Top 3 weekly focus actions

**Deal card data class:** `RevIQPipelineService.DealCardData`

---

### 6.3 Deal Risk Alerts

**Trigger phrases:** "at-risk", "stalled", "no activity", "what is slipping", "slipping deals"

**Processing:**
1. Get pipeline (reuses `getPipelineHealth`)
2. Filter to RED + AMBER deals
3. For each RED deal: query `OpportunityContactRole` → fetch champion contacts
4. Check champion contacts against LinkedIn/PDL for employer changes (`RevIQLinkedInService`)
5. Post CRITICAL alerts to `#deals-at-risk` Slack channel

**Champion alert logic:** If `currentEmployer ≠ previousEmployer` for a VP/Director/C-level contact → flag as CRITICAL

**LLM Prompt Template:** `RevIQ_DealRisk_Prompt` (flex, 2 inputs)

---

### 6.4 Rep Coaching

**Trigger phrases:** "how do I", "how to handle", "coach me", "objection", "what should I say"

**Processing:**
1. Pull latest Gemini Notes transcript for current account
2. Search Salesforce Knowledge for relevant playbook article (dynamic SOQL — degrades gracefully if Knowledge not enabled)
3. Build coaching script grounded in transcript
4. Log session to `RevIQ_Coaching_Log__c`
5. Post summary to rep's Slack DM

**Output format:**
1. What Happened (specific transcript moment)
2. What Worked (positive reinforcement)
3. What to Improve (non-judgmental feedback)
4. Ready-to-Use Reframe (word-for-word script)
5. Action Items (3 concrete steps)

**LLM Prompt Template:** `RevIQ_RepCoaching_Prompt` (flex, 3 inputs)

---

## 7. Risk Scoring Algorithm

Implemented in `RevIQRiskCalculator.cls`. Score: 0–100. Higher = more risk.

| Signal | Max Points | Scoring Logic |
|---|---|---|
| Days since last activity | 35 | 0–2d=0, 3–5d=10, 6–10d=22, 11+d=35 |
| Stage duration vs team avg | 25 | ≤avg=0, 1–1.5x=8, 1.5–2x=16, 2x+=25 |
| Win probability drop (14d) | 20 | Stable=0, -1–10%=7, -11–20%=14, -20%+=20 |
| Close date proximity | 10 | >30d=0, 15–30d=4, <7d+prob<50%=10 |
| No decision-maker contact | 10 | VP/Director/C-level present=0, missing=10 |

**Risk Tiers:**
- 🟢 GREEN: 0–29
- 🟡 AMBER: 30–59
- 🔴 RED: 60–100

**Recalculation trigger:** `RevIQ_Risk_Score_Update` Flow → `RevIQPipelineService.recalculateRiskScores()` `@InvocableMethod`

---

## 8. Integration Architecture

All third-party integrations use **OAuth 2.0 via Salesforce Named Credentials**. Each integration can be independently enabled/disabled via `RevIQ_Integration_Config__mdt`.

| Integration | Named Credential | Auth Provider | Primary Use |
|---|---|---|---|
| Gmail | `RevIQ_Gmail` | `RevIQ_Google` | Email thread history, draft creation |
| Google Calendar | `RevIQ_GoogleCalendar` | `RevIQ_Google` | Free/busy check, event + Meet link creation |
| Gemini Notes | `RevIQ_GeminiNotes` | `RevIQ_Google` | Meeting transcript retrieval |
| Slack | `RevIQ_Slack` | Custom OAuth | Search + Block Kit message posting |
| LinkedIn / PDL | `RevIQ_LinkedIn` | API Key | Champion employer change detection |

**Circuit Breaker:** `RevIQIntegrationConfig` tracks failures per integration. If a service fails, it is gracefully excluded from the response. Counter is reset manually via Custom Metadata UI.

**Callout pattern:** All callouts use `callout:RevIQ_<ServiceName>/...` endpoint prefix.

---

## 9. LWC Component Architecture

```
reviqChatbot (Smart Container)
├── reviqMessageBubble (per message)
│   └── reviqDealCard (for pipeline responses)
│       └── reviqRiskBadge (RED/AMBER/GREEN)
├── reviqQuickActions (suggestion chips)
├── reviqTypingIndicator (3-dot animation)
└── reviqAdminSetup (admin config panel)
```

**Key patterns:**
- All Apex calls are **imperative** (no `@wire`) — messages are user-initiated
- Immutable array updates for LWC reactivity: `this.messages = this.messages.map(...)`
- Streaming text simulation: `setInterval` at ~60fps, 3 chars/tick
- Child → parent communication via custom events only (`quickactionselect`, `inlineaction`)
- `@api recordId` auto-injected on record pages (Opportunity, Account)

**Deployment targets:**
- `lightning__RecordPage` (Opportunity, Account)
- `lightning__AppPage`
- `lightning__HomePage`
- `lightning__UtilityBar`

---

## 10. Data Model

### Custom Fields on Opportunity
| Field | API Name | Type | Description |
|---|---|---|---|
| Risk Score | `RevIQ_Risk_Score__c` | Number(3,0) | 0–100 risk score |
| Risk Reason | `RevIQ_Risk_Reason__c` | LongTextArea(1000) | Human-readable explanation |
| Last Insight | `RevIQ_Last_Insight__c` | LongTextArea(2000) | Last AI-generated insight |
| Next Best Action | `RevIQ_Next_Best_Action__c` | Text(255) | Suggested next action |

### RevIQ_Coaching_Log__c
| Field | Type | Description |
|---|---|---|
| Rep__c | Lookup(User) | The sales rep being coached |
| Opportunity__c | Lookup(Opportunity) | Related deal context |
| Topic__c | Picklist | Coaching topic category |
| Coaching_Notes__c | LongTextArea | Full coaching script |
| Session_Date__c | DateTime | When the session occurred |
| Slack_Posted__c | Checkbox | Whether DM was sent |

### RevIQ_Integration_Config__mdt
| Field | Type | Description |
|---|---|---|
| Is_Enabled__c | Checkbox | Toggle integration on/off |
| Named_Credential_Name__c | Text | Which named credential to use |
| Circuit_Breaker_Failures__c | Number | Failure count (manual reset) |

---

## 11. Security Model

- All Apex classes use `with sharing` — respects record-level access
- OAuth tokens stored in Salesforce Named Credentials — never in Apex or custom fields
- No secrets in code — all config via Custom Metadata
- `RevIQController` is the only `@AuraEnabled` entry point — no orchestrators exposed to LWC directly
- Admin setup LWC (`reviqAdminSetup`) requires `RevIQ_Admin` custom permission (to be added in v1.1)

---

## 12. Deployment Requirements

### Salesforce Org Requirements
- Salesforce Sales Cloud (Enterprise or Unlimited)
- Agentforce add-on enabled
- Einstein AI features enabled
- Named Credentials feature enabled
- (Optional) Salesforce Knowledge for coaching playbooks

### Deployment Order
```
1. Objects & Custom Fields
2. Custom Metadata Type + Records
3. Named Credentials (then configure OAuth manually in Setup UI)
4. Apex Classes
5. GenAiPromptTemplates
6. GenAiFunctions
7. GenAiPlugins
8. GenAiPlannerBundle
9. LWC Components
10. Flow (last — depends on @InvocableMethod)
```

### Post-Deployment Checklist
- [ ] Activate `RevIQ_Agent` in Setup → Einstein → Agents
- [ ] Add `reviqChatbot` to Opportunity/Account record page via App Builder
- [ ] Configure OAuth on each Named Credential (Setup → Named Credentials)
- [ ] Create CMT records for each enabled integration
- [ ] Test each topic via the chatbot with a real Opportunity record

---

## 13. Known Limitations (v1)

| Limitation | Impact | Planned Fix |
|---|---|---|
| Circuit breaker counter is manual | Ops overhead | Scheduled job to check & reset (v1.1) |
| Salesforce Knowledge required for coaching playbooks | Degrades gracefully if missing | Static playbook fallback (v1.1) |
| GenAiPromptTemplate max 5 inputs | Meeting Prep uses only 5 data sources in prompt | Concatenated context field (v1.1) |
| LinkedIn/PDL API key (not OAuth) | Manual credential management | Full OAuth via Named Credential (v1.2) |
| No test coverage for callout mocking | Apex tests need HttpCalloutMock | Full mock suite (v1.1) |

---

## 14. Roadmap

### v1.1 (Next Sprint)
- Full Apex test suite with callout mocks
- `RevIQ_Admin` custom permission for admin LWC
- Scheduled Apex job to auto-reset circuit breaker counters
- Static coaching playbook fallback when Knowledge not enabled

### v1.2
- LinkedIn OAuth via Named Credential (replace API key)
- Data Cloud (Data360) integration for unified customer profile
- Mobile-optimised LWC layout
- Multi-language prompt templates

### v2.0
- Custom model fine-tuning on win/loss data
- Proactive push alerts (scheduled Apex → Slack) without rep prompt
- Deal timeline visualisation in `reviqDealCard`
- RevIQ Analytics dashboard (CRM Analytics)
