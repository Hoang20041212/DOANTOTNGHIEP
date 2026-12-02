import 'package:url_launcher/url_launcher.dart';

abstract interface class PaymentUrlLauncher {
  Future<bool> open(String url);
}

class ExternalPaymentUrlLauncher implements PaymentUrlLauncher {
  const ExternalPaymentUrlLauncher();

  @override
  Future<bool> open(String url) => launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
    webOnlyWindowName: '_blank',
  );
}
