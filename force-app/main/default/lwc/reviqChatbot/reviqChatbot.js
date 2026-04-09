import { LightningElement, api, track } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { wire } from 'lwc';
import processMessage from '@salesforce/apex/RevIQController.processMessage';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

let _msgId = 0;
const nextId = () => String(++_msgId);

export default class ReviqChatbot extends LightningElement {
    @api recordId;
    @api objectApiName;

    @track isOpen = true;
    @track messages = [];
    @track isTyping = false;
    @track isSending = false;
    @track inputText = '';

    @wire(CurrentPageReference)
    pageRef;

    connectedCallback() {
        // Welcome message
        this.addAgentMessage(
            'Hi! I\'m RevIQ, your Revenue Intelligence Copilot. I can help you prep for meetings, ' +
            'review your pipeline, spot at-risk deals, and coach you on objections. What would you like to explore?',
            'TEXT',
            [],
            [],
            []
        );
    }

    get contextType() {
        return this.objectApiName || 'default';
    }

    get panelClass() {
        return 'reviq-panel' + (this.isOpen ? ' reviq-panel--open' : '');
    }

    get toggleIcon() {
        return this.isOpen ? 'utility:chevrondown' : 'utility:chevronup';
    }

    togglePanel() {
        this.isOpen = !this.isOpen;
    }

    handleInputChange(evt) {
        this.inputText = evt.target.value;
    }

    handleKeyDown(evt) {
        if (evt.key === 'Enter' && !evt.shiftKey) {
            evt.preventDefault();
            this.handleSend();
        }
    }

    handleQuickAction(evt) {
        this.inputText = evt.detail.message;
        this.handleSend();
    }

    async handleSend() {
        const text = (this.inputText || '').trim();
        if (!text || this.isSending) return;

        this.isSending = true;
        this.inputText = '';

        // Add user message
        this.messages = [...this.messages, {
            id: nextId(),
            role: 'user',
            text: text,
            timestamp: Date.now(),
            sources: [],
            dealCards: [],
            availableSlots: []
        }];

        this.isTyping = true;
        this.scrollToBottom();

        try {
            const contextId = this.recordId || null;
            const response = await processMessage({
                userMessage: text,
                contextType: this.objectApiName || null,
                contextId: contextId
            });

            this.isTyping = false;
            this.streamAgentMessage(
                response.text,
                response.type,
                response.sources || [],
                response.dealCards || [],
                response.availableSlots || []
            );
        } catch (error) {
            this.isTyping = false;
            this.addAgentMessage(
                'I encountered an error processing your request. Please try again.',
                'TEXT', [], [], []
            );
            this.dispatchEvent(new ShowToastEvent({
                title: 'RevIQ Error',
                message: error.body ? error.body.message : 'Unknown error',
                variant: 'error'
            }));
        } finally {
            this.isSending = false;
        }
    }

    streamAgentMessage(fullText, type, sources, dealCards, availableSlots) {
        const id = nextId();
        // Add empty message first
        this.messages = [...this.messages, {
            id,
            role: 'agent',
            text: '',
            type,
            timestamp: Date.now(),
            sources,
            dealCards: [],        // cards appear after streaming completes
            availableSlots: []
        }];

        // Stream text character by character
        let idx = 0;
        const interval = setInterval(() => {
            idx = Math.min(idx + 3, fullText.length);
            this.messages = this.messages.map(m =>
                m.id === id ? { ...m, text: fullText.substring(0, idx) } : m
            );
            this.scrollToBottom();

            if (idx >= fullText.length) {
                clearInterval(interval);
                // Reveal deal cards after text finishes
                this.messages = this.messages.map(m =>
                    m.id === id ? { ...m, dealCards, availableSlots } : m
                );
                this.scrollToBottom();
            }
        }, 16); // ~60fps
    }

    addAgentMessage(text, type, sources, dealCards, availableSlots) {
        this.messages = [...this.messages, {
            id: nextId(),
            role: 'agent',
            text,
            type,
            timestamp: Date.now(),
            sources: sources || [],
            dealCards: dealCards || [],
            availableSlots: availableSlots || []
        }];
        this.scrollToBottom();
    }

    scrollToBottom() {
        // Use setTimeout to wait for DOM update
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            const container = this.template.querySelector('.reviq-messages');
            if (container) container.scrollTop = container.scrollHeight;
        }, 50);
    }

    handleScheduleMeeting(evt) {
        const slot = evt.detail.slot;
        this.inputText = `Schedule a meeting for the slot: ${slot}`;
        this.handleSend();
    }

    handleDraftEmail(evt) {
        const deal = evt.detail.deal;
        this.inputText = `Draft a rescue email for the deal: ${deal.name}`;
        this.handleSend();
    }
}
