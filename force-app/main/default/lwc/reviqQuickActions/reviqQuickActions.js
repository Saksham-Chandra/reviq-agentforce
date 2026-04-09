import { LightningElement, api } from 'lwc';

const ACTION_SETS = {
    Account: [
        { label: 'Prep me for this call', message: 'Prep me for my call with this account' },
        { label: 'Recent emails', message: 'Show me recent email threads with this account' },
        { label: 'Meeting notes', message: 'Show me the last meeting notes for this account' }
    ],
    Opportunity: [
        { label: 'Risk assessment', message: 'What is the risk level of this deal?' },
        { label: 'Coach me', message: 'Coach me on handling objections for this deal' },
        { label: 'Draft rescue email', message: 'Draft a rescue email for this deal' }
    ],
    default: [
        { label: 'Pipeline health', message: 'How is my pipeline looking?' },
        { label: 'At-risk deals', message: 'Show me my at-risk deals' },
        { label: 'Coach me', message: 'How do I handle a pricing objection?' }
    ]
};

export default class ReviqQuickActions extends LightningElement {
    @api contextType = 'default';

    get actions() {
        return ACTION_SETS[this.contextType] || ACTION_SETS.default;
    }

    handleAction(evt) {
        const message = evt.currentTarget.dataset.message;
        this.dispatchEvent(new CustomEvent('quickaction', { detail: { message }, bubbles: true, composed: true }));
    }
}
