class Payment {
  const Payment({
    required this.id,
    required this.orderId,
    required this.provider,
    required this.status,
    required this.amount,
    this.paymentUrl,
    this.paidAt,
    this.failedAt,
    this.expiresAt,
  });

  final String id, orderId, provider, status;
  final int amount;
  final String? paymentUrl;
  final DateTime? paidAt, failedAt, expiresAt;

  bool get isTerminal =>
      const {'paid', 'failed', 'cancelled', 'expired'}.contains(status);

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
    id: json['id'].toString(),
    orderId: json['order_id'].toString(),
    provider: json['provider'].toString(),
    status: json['status'].toString(),
    amount: (json['amount'] as num).toInt(),
    paymentUrl: json['payment_url']?.toString(),
    paidAt: DateTime.tryParse(json['paid_at']?.toString() ?? ''),
    failedAt: DateTime.tryParse(json['failed_at']?.toString() ?? ''),
    expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? ''),
  );
}
