/// Service the visitor is asking about. Values match the database check on
/// `client_inquiries.service_category`.
enum ServiceCategory {
  customAquascapeBuild('Custom Aquascape Build'),
  paludariumTerrariumBuild('Paludarium/Terrarium Build'),
  maintenanceAmc('Maintenance/AMC'),
  plantsAndSupplies('Plants & Supplies'),
  general('General');

  const ServiceCategory(this.dbValue);

  /// Stored in the database and shown to the visitor.
  final String dbValue;
  String get label => dbValue;
}

/// Preferred callback time. Matches `client_inquiries.preferred_slot`.
enum PreferredSlot {
  morning('Morning 09:00-12:00'),
  afternoon('Afternoon 12:00-17:00'),
  evening('Evening 17:00-20:00');

  const PreferredSlot(this.dbValue);

  final String dbValue;
  String get label => dbValue;
}

/// Where the lead came from. (Older `order` leads came from the cart the site used to have.)
enum InquirySource { inquiry, callback }

/// What the visitor typed into an inquiry or callback form.
class InquiryRequest {
  const InquiryRequest({
    required this.name,
    required this.phone,
    this.email,
    this.serviceCategory = ServiceCategory.general,
    this.message,
    this.preferredSlot,
    this.source = InquirySource.inquiry,
    this.honeypot = '',
  });

  final String name;
  final String phone;
  final String? email;
  final ServiceCategory serviceCategory;
  final String? message;
  final PreferredSlot? preferredSlot;
  final InquirySource source;

  /// Value of the hidden decoy field. People never see it so it stays empty;
  /// simple bots fill every field.
  final String honeypot;
}

/// What happened to a submitted form.
enum SubmitOutcome {
  /// Saved.
  sent,

  /// Looked like a bot (decoy field filled). Nothing was saved, but the caller
  /// should show the normal success screen so bots learn nothing.
  ignoredAsBot,
}

/// The database refused the request because this phone number sent too many
/// recently (limit: 5 per hour).
class TooManyRequestsException implements Exception {
  const TooManyRequestsException();

  String get message =>
      'You have sent several requests recently. Please try again in a little while, '
      'or message us on WhatsApp.';

  @override
  String toString() => message;
}
