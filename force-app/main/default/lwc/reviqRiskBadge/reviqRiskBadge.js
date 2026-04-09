import { LightningElement, api } from 'lwc';

export default class ReviqRiskBadge extends LightningElement {
    @api tier = 'GREEN';

    get badgeClass() {
        const base = 'reviq-badge';
        if (this.tier === 'RED') return base + ' reviq-badge--red';
        if (this.tier === 'AMBER') return base + ' reviq-badge--amber';
        return base + ' reviq-badge--green';
    }
}
