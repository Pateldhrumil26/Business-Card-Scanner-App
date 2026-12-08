import 'dart:js_interop';
import 'dart:js_interop_unsafe';

Future<void> openRazorpayWebCheckout({
  required Map<String, dynamic> options,
  required void Function(String orderId, String paymentId, String signature)
      onSuccess,
  required void Function(String message) onError,
}) async {
  try {
    final razorpayCtor = globalContext['Razorpay'];
    if (razorpayCtor == null || razorpayCtor.isUndefinedOrNull) {
      onError(
        'Razorpay Checkout script is not loaded. Please refresh the page and check your internet connection.',
      );
      return;
    }

    var settled = false;

    final jsOptions = (options.jsify() as JSObject?) ?? JSObject();

    jsOptions['handler'] = ((JSObject response) {
      if (settled) return;
      settled = true;
      final orderId =
          (response['razorpay_order_id'] as JSString?)?.toDart ?? '';
      final paymentId =
          (response['razorpay_payment_id'] as JSString?)?.toDart ?? '';
      final signature =
          (response['razorpay_signature'] as JSString?)?.toDart ?? '';
      onSuccess(orderId, paymentId, signature);
    }).toJS;

    final modalObj = JSObject();
    modalObj['ondismiss'] = (() {
      if (settled) return;
      settled = true;
      onError('Payment cancelled.');
    }).toJS;
    jsOptions['modal'] = modalObj;

    final rzp = (razorpayCtor as JSFunction).callAsConstructor<JSObject>(
      jsOptions,
    );

    rzp.callMethod(
      'on'.toJS,
      'payment.failed'.toJS,
      ((JSObject response) {
        if (settled) return;
        settled = true;
        String message = 'Payment failed. Please try again.';
        final errorObj = response['error'];
        if (errorObj != null && !errorObj.isUndefinedOrNull) {
          final desc =
              ((errorObj as JSObject)['description'] as JSString?)?.toDart;
          if (desc != null && desc.isNotEmpty) {
            message = desc;
          }
        }
        onError(message);
      }).toJS,
    );

    rzp.callMethod('open'.toJS);
  } catch (e) {
    onError('Failed to open Razorpay Checkout: $e');
  }
}
