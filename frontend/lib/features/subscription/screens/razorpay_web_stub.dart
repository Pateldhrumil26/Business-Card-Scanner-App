Future<void> openRazorpayWebCheckout({
  required Map<String, dynamic> options,
  required void Function(String orderId, String paymentId, String signature)
      onSuccess,
  required void Function(String message) onError,
}) async {
  onError('Web checkout is only available on Flutter Web.');
}
