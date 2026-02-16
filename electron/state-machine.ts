// Workflow State Machine - Enforces strict state transitions

export type WorkflowState =
  | 'order_created'
  | 'financial_hold'
  | 'financially_cleared'
  | 'sample_in_transit'
  | 'received'
  | 'accessioned'
  | 'grossed'
  | 'processing'
  | 'embedded'
  | 'sectioned'
  | 'stained'
  | 'scanned'
  | 'under_review'
  | 'reported'
  | 'released'
  | 'archived'
  | 'disposed';

export const STATE_TRANSITIONS: Record<WorkflowState, WorkflowState[]> = {
  order_created: ['financial_hold'],
  financial_hold: ['financially_cleared'],
  financially_cleared: ['sample_in_transit'],
  sample_in_transit: ['received'],
  received: ['accessioned'],
  accessioned: ['grossed'],
  grossed: ['processing'],
  processing: ['embedded'],
  embedded: ['sectioned'],
  sectioned: ['stained'],
  stained: ['scanned'],
  scanned: ['under_review'],
  under_review: ['reported'],
  reported: ['released'],
  released: ['archived'],
  archived: ['disposed'],
  disposed: [], // Terminal state
};

export class WorkflowStateMachine {
  static canTransition(from: WorkflowState, to: WorkflowState): boolean {
    const allowedTransitions = STATE_TRANSITIONS[from] || [];
    return allowedTransitions.includes(to);
  }

  static getAllowedTransitions(from: WorkflowState): WorkflowState[] {
    return STATE_TRANSITIONS[from] || [];
  }

  static validateTransition(from: WorkflowState, to: WorkflowState): {
    valid: boolean;
    message?: string;
  } {
    if (from === to) {
      return { valid: false, message: 'Cannot transition to the same state' };
    }

    if (!this.canTransition(from, to)) {
      const allowed = this.getAllowedTransitions(from);
      return {
        valid: false,
        message: `Invalid transition from ${from} to ${to}. Allowed transitions: ${allowed.join(', ')}`,
      };
    }

    return { valid: true };
  }

  static getStateDisplayName(state: WorkflowState): string {
    const names: Record<WorkflowState, string> = {
      order_created: 'Order Created',
      financial_hold: 'Financial Hold',
      financially_cleared: 'Financially Cleared',
      sample_in_transit: 'Sample In Transit',
      received: 'Received',
      accessioned: 'Accessioned',
      grossed: 'Grossed',
      processing: 'Processing',
      embedded: 'Embedded',
      sectioned: 'Sectioned',
      stained: 'Stained',
      scanned: 'Scanned',
      under_review: 'Under Review',
      reported: 'Reported',
      released: 'Released',
      archived: 'Archived',
      disposed: 'Disposed',
    };
    return names[state] || state;
  }

  static getStateColor(state: WorkflowState): string {
    const colors: Record<WorkflowState, string> = {
      order_created: '#9e9e9e',
      financial_hold: '#f44336',
      financially_cleared: '#4caf50',
      sample_in_transit: '#2196f3',
      received: '#ff9800',
      accessioned: '#00bcd4',
      grossed: '#9c27b0',
      processing: '#673ab7',
      embedded: '#3f51b5',
      sectioned: '#009688',
      stained: '#8bc34a',
      scanned: '#cddc39',
      under_review: '#ffc107',
      reported: '#ff9800',
      released: '#4caf50',
      archived: '#607d8b',
      disposed: '#424242',
    };
    return colors[state] || '#000000';
  }
}

