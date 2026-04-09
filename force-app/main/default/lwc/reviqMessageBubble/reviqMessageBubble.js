import { LightningElement, api } from 'lwc';

export default class ReviqMessageBubble extends LightningElement {
    @api message = {};

    get isAgent() {
        return this.message.role === 'agent';
    }

    get bubbleWrapClass() {
        return 'reviq-bubble-wrap' + (this.isAgent ? ' reviq-bubble-wrap--agent' : ' reviq-bubble-wrap--user');
    }

    get bubbleClass() {
        return 'reviq-bubble' + (this.isAgent ? ' reviq-bubble--agent' : ' reviq-bubble--user');
    }

    get hasSources() {
        return this.message.sources && this.message.sources.length > 0;
    }

    get hasDealCards() {
        return this.message.dealCards && this.message.dealCards.length > 0;
    }

    get hasSlots() {
        return this.message.availableSlots && this.message.availableSlots.length > 0;
    }

    get formattedTime() {
        if (!this.message.timestamp) return '';
        return new Date(this.message.timestamp).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });
    }

    handleSchedule(evt) {
        const slot = evt.currentTarget.dataset.slot;
        this.dispatchEvent(new CustomEvent('schedulemeeting', { detail: { slot }, bubbles: true, composed: true }));
    }
}
