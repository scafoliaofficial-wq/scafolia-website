import '../../core/text/site_text.dart';

/// Service the visitor is asking about. Values match the database check on
/// `client_inquiries.service_category`.
enum ServiceCategory {
  customAquascapeBuild('Custom Aquascape Build', 'service.custom_build'),
  paludariumTerrariumBuild('Paludarium/Terrarium Build', 'service.paludarium'),
  maintenanceAmc('Maintenance/AMC', 'service.maintenance'),
  plantsAndSupplies('Plants & Supplies', 'service.supplies'),
  general('General', 'service.general');

  const ServiceCategory(this.dbValue, this._text);

  /// Stored in the database. Fixed: the database accepts only these values.
  final String dbValue;
  final String _text;

  /// Shown to the visitor.
  String get label => tx(_text);
}

/// Preferred callback time. Matches `client_inquiries.preferred_slot`.
enum PreferredSlot {
  morning('Morning 09:00-12:00', 'callback.morning'),
  afternoon('Afternoon 12:00-17:00', 'callback.afternoon'),
  evening('Evening 17:00-20:00', 'callback.evening');

  const PreferredSlot(this.dbValue, this._text);

  final String dbValue;
  final String _text;
  String get label => tx(_text);
}

/// Where the lead came from. (Older `order` leads came from the cart the site used to have.)
/// `visitor` is the form that opens by itself after a while, `campaign` the one
/// on a campaign's page.
enum InquirySource { inquiry, callback, visitor, campaign }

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
    this.campaignId,
    this.honeypot = '',
  });

  final String name;
  final String phone;
  final String? email;
  final ServiceCategory serviceCategory;
  final String? message;
  final PreferredSlot? preferredSlot;
  final InquirySource source;

  /// The campaign whose page the form was on.
  final String? campaignId;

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

  String get message => tx('form.too_many');

  @override
  String toString() => message;
}
