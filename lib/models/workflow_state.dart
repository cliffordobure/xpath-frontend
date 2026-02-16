enum WorkflowState {
  orderCreated,
  financialHold,
  financiallyCleared,
  sampleInTransit,
  received,
  accessioned,
  grossed,
  processing,
  embedded,
  sectioned,
  stained,
  scanned,
  underReview,
  reported,
  released,
  archived,
  disposed,
}

extension WorkflowStateExtension on WorkflowState {
  String get value {
    switch (this) {
      case WorkflowState.orderCreated:
        return 'order_created';
      case WorkflowState.financialHold:
        return 'financial_hold';
      case WorkflowState.financiallyCleared:
        return 'financially_cleared';
      case WorkflowState.sampleInTransit:
        return 'sample_in_transit';
      case WorkflowState.received:
        return 'received';
      case WorkflowState.accessioned:
        return 'accessioned';
      case WorkflowState.grossed:
        return 'grossed';
      case WorkflowState.processing:
        return 'processing';
      case WorkflowState.embedded:
        return 'embedded';
      case WorkflowState.sectioned:
        return 'sectioned';
      case WorkflowState.stained:
        return 'stained';
      case WorkflowState.scanned:
        return 'scanned';
      case WorkflowState.underReview:
        return 'under_review';
      case WorkflowState.reported:
        return 'reported';
      case WorkflowState.released:
        return 'released';
      case WorkflowState.archived:
        return 'archived';
      case WorkflowState.disposed:
        return 'disposed';
    }
  }

  String get displayName {
    switch (this) {
      case WorkflowState.orderCreated:
        return 'Order Created';
      case WorkflowState.financialHold:
        return 'Financial Hold';
      case WorkflowState.financiallyCleared:
        return 'Financially Cleared';
      case WorkflowState.sampleInTransit:
        return 'Sample In Transit';
      case WorkflowState.received:
        return 'Received';
      case WorkflowState.accessioned:
        return 'Accessioned';
      case WorkflowState.grossed:
        return 'Grossed';
      case WorkflowState.processing:
        return 'Processing';
      case WorkflowState.embedded:
        return 'Embedded';
      case WorkflowState.sectioned:
        return 'Sectioned';
      case WorkflowState.stained:
        return 'Stained';
      case WorkflowState.scanned:
        return 'Scanned';
      case WorkflowState.underReview:
        return 'Under Review';
      case WorkflowState.reported:
        return 'Reported';
      case WorkflowState.released:
        return 'Released';
      case WorkflowState.archived:
        return 'Archived';
      case WorkflowState.disposed:
        return 'Disposed';
    }
  }

  static WorkflowState fromString(String value) {
    return WorkflowState.values.firstWhere(
      (state) => state.value == value,
      orElse: () => WorkflowState.orderCreated,
    );
  }
}

class WorkflowStateMachine {
  static final Map<WorkflowState, List<WorkflowState>> _transitions = {
    WorkflowState.orderCreated: [WorkflowState.financialHold],
    WorkflowState.financialHold: [WorkflowState.financiallyCleared],
    WorkflowState.financiallyCleared: [WorkflowState.sampleInTransit],
    WorkflowState.sampleInTransit: [WorkflowState.received],
    WorkflowState.received: [WorkflowState.accessioned],
    WorkflowState.accessioned: [WorkflowState.grossed],
    WorkflowState.grossed: [WorkflowState.processing],
    WorkflowState.processing: [WorkflowState.embedded],
    WorkflowState.embedded: [WorkflowState.sectioned],
    WorkflowState.sectioned: [WorkflowState.stained],
    WorkflowState.stained: [WorkflowState.scanned],
    WorkflowState.scanned: [WorkflowState.underReview],
    WorkflowState.underReview: [WorkflowState.reported],
    WorkflowState.reported: [WorkflowState.released],
    WorkflowState.released: [WorkflowState.archived],
    WorkflowState.archived: [WorkflowState.disposed],
    WorkflowState.disposed: [],
  };

  static bool canTransition(WorkflowState from, WorkflowState to) {
    final allowed = _transitions[from] ?? [];
    return allowed.contains(to);
  }

  static List<WorkflowState> getAllowedTransitions(WorkflowState from) {
    return _transitions[from] ?? [];
  }

  static bool validateTransition(WorkflowState from, WorkflowState to) {
    if (from == to) return false;
    return canTransition(from, to);
  }
}

