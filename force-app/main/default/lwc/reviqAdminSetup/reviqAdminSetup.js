import { LightningElement, track, wire } from 'lwc';
import getIntegrationStatuses from '@salesforce/apex/RevIQAdminSetupController.getIntegrationStatuses';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ReviqAdminSetup extends LightningElement {
    @track integrations = [];
    @track isLoading = true;

    @wire(getIntegrationStatuses)
    wiredStatuses({ data, error }) {
        if (data) {
            this.integrations = data.map(item => ({
                ...item,
                cardClass: 'reviq-admin__card' + (item.circuitOpen ? ' reviq-admin__card--error' : item.isEnabled ? '' : ' reviq-admin__card--disabled')
            }));
            this.isLoading = false;
        } else if (error) {
            this.isLoading = false;
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error loading integrations',
                message: error.body.message,
                variant: 'error'
            }));
        }
    }

    handleToggle(evt) {
        const name = evt.currentTarget.dataset.name;
        this.dispatchEvent(new ShowToastEvent({
            title: 'Integration toggle',
            message: `${name} toggle saved. Note: Changes to Custom Metadata require a deployment to persist.`,
            variant: 'info'
        }));
    }
}
