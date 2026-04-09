import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class ReviqDealCard extends NavigationMixin(LightningElement) {
    @api deal = {};

    get cardClass() {
        const base = 'reviq-deal-card';
        if (this.deal.riskTier === 'RED') return base + ' reviq-deal-card--red';
        if (this.deal.riskTier === 'AMBER') return base + ' reviq-deal-card--amber';
        return base + ' reviq-deal-card--green';
    }

    get formattedAmount() {
        if (!this.deal.amount) return '$0';
        return '$' + Number(this.deal.amount).toLocaleString('en-US', { maximumFractionDigits: 0 });
    }

    get formattedCloseDate() {
        if (!this.deal.closeDate) return '-';
        const d = new Date(this.deal.closeDate);
        return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
    }

    get probBarStyle() {
        const pct = this.deal.probability || 0;
        let color = '#4CAF50';
        if (this.deal.riskTier === 'RED') color = '#C23934';
        else if (this.deal.riskTier === 'AMBER') color = '#E8A201';
        return `width:${pct}%; background:${color}; height:6px; border-radius:3px; transition: width 0.4s ease;`;
    }

    get showRescueEmail() {
        return this.deal.riskTier === 'RED';
    }

    handleViewDeal() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.deal.opportunityId,
                objectApiName: 'Opportunity',
                actionName: 'view'
            }
        });
    }

    handleDraftEmail() {
        this.dispatchEvent(new CustomEvent('draftemail', { detail: { deal: this.deal }, bubbles: true, composed: true }));
    }
}
