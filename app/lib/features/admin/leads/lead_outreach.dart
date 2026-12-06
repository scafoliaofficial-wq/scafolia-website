import 'lead.dart';

/// Country code added to numbers typed without one (10-digit local numbers).
const defaultCountryCode = '91';

/// Digits for `wa.me`, or null if the phone cannot be a WhatsApp number.
/// A 10-digit number gets [defaultCountryCode]; a leading 0 is dropped first.
String? whatsAppDigits(String phone) {
  var d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('0')) d = d.replaceFirst(RegExp(r'^0+'), '');
  if (d.length == 10) d = '$defaultCountryCode$d';
  if (d.length < 8 || d.length > 15) return null;
  return d;
}

/// First name only, one line, so a stray newline cannot add fake lines.
String _firstName(String name) {
  final clean = name.replaceAll(RegExp(r'[\x00-\x1F\x7F\s]+'), ' ').trim();
  return clean.isEmpty ? 'there' : clean.split(' ').first;
}

/// The message we pre-type for [lead], depending on how far along it is.
String outreachMessage(Lead lead) {
  final hi = 'Hello ${_firstName(lead.name)}, this is ScaFolia.';
  final service = lead.service.trim().replaceAll(RegExp(r'\s+'), ' ');
  switch (lead.status) {
    case LeadStatus.newLead:
      return service.isEmpty
          ? '$hi Thank you for contacting us. How can we help you?'
          : '$hi Thank you for your enquiry about $service. '
                'When would be a good time to talk?';
    case LeadStatus.contacted:
      return '$hi Following up on your enquiry'
          '${service.isEmpty ? '' : ' about $service'}. Do you have any questions?';
    case LeadStatus.quoted:
      return '$hi Just checking if you had a chance to look at our quote'
          '${service.isEmpty ? '' : ' for $service'}. Happy to answer anything.';
    case LeadStatus.completed:
      return '$hi Thank you for choosing us! We would love to hear how everything is going.';
  }
}

/// `https://wa.me/<number>?text=...`, or null when the lead's phone is unusable.
String? outreachUrl(Lead lead) {
  final digits = whatsAppDigits(lead.phone);
  if (digits == null) return null;
  return 'https://wa.me/$digits?text=${Uri.encodeComponent(outreachMessage(lead))}';
}
