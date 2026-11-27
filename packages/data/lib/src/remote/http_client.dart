import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// The smallest thing the data layer needs from the network: GET a URL, get a status and text.
abstract interface class HttpClient {
  /// Completing [cancel] aborts the request with [RequestCancelledException].
  Future<HttpResponse> get(Uri url, {Future<void>? cancel});
}

/// A status code and the body, decoded as UTF-8.
final class HttpResponse {
  const HttpResponse(this.statusCode, this.body, {this.retryAfter});

  final int statusCode;
  final String body;

  /// The `Retry-After` header, if the server sent one (with 429 "Too Many Requests").
  final String? retryAfter;

  @override
  bool operator ==(Object other) =>
      other is HttpResponse &&
      other.statusCode == statusCode &&
      other.body == body &&
      other.retryAfter == retryAfter;

  @override
  int get hashCode => Object.hash(statusCode, body, retryAfter);

  @override
  String toString() => 'HttpResponse($statusCode, ${body.length} characters)';
}

/// The request took longer than the contract allows (API_CONTRACT §4).
final class RequestTimeoutException implements Exception {
  const RequestTimeoutException(this.url);

  final Uri url;

  @override
  String toString() => 'RequestTimeoutException: $url';
}

/// The caller cancelled the request (a newer one replaced it, or the screen went away).
final class RequestCancelledException implements Exception {
  const RequestCancelledException(this.url);

  final Uri url;

  @override
  String toString() => 'RequestCancelledException: $url';
}

/// The server answered with a status outside 200–299.
final class HttpStatusException implements Exception {
  const HttpStatusException(this.statusCode);

  final int statusCode;

  @override
  bool operator ==(Object other) => other is HttpStatusException && other.statusCode == statusCode;

  @override
  int get hashCode => statusCode.hashCode;

  @override
  String toString() => 'HttpStatusException: HTTP $statusCode';
}

/// The real client, on `package:http` (ADR-0007), with the rules of API_CONTRACT §4: a
/// 15-second timeout and a User-Agent without personal data.
///
/// The timeout and the caller's [HttpClient.get] `cancel` both use `package:http`'s
/// abortable requests, so an abandoned request really stops instead of finishing unseen.
final class PackageHttpClient implements HttpClient {
  PackageHttpClient(this._inner, {required this._userAgent, this.timeout = defaultTimeout});

  static const defaultTimeout = Duration(seconds: 15);

  final http.Client _inner;
  final String _userAgent;
  final Duration timeout;

  @override
  Future<HttpResponse> get(Uri url, {Future<void>? cancel}) async {
    var timedOut = false;
    final abort = Completer<void>();
    final timer = Timer(timeout, () {
      timedOut = true;
      if (!abort.isCompleted) abort.complete();
    });
    unawaited(
      cancel?.whenComplete(() {
        if (!abort.isCompleted) abort.complete();
      }),
    );
    final request = http.AbortableRequest('GET', url, abortTrigger: abort.future)
      ..headers['User-Agent'] = _userAgent;
    try {
      final response = await _inner.send(request);
      // JSON is UTF-8 (RFC 8259). Decode it explicitly: http.Response would fall back to
      // Latin-1 when the Content-Type has no charset, and break "İstanbul" and "اسطنبول".
      final body = utf8.decode(await response.stream.toBytes());
      // package:http gives header names in lower case.
      return HttpResponse(response.statusCode, body, retryAfter: response.headers['retry-after']);
    } on http.RequestAbortedException {
      if (timedOut) throw RequestTimeoutException(url);
      throw RequestCancelledException(url);
    } finally {
      timer.cancel();
    }
  }
}

/// Retries network errors, timeouts, HTTP 5xx and HTTP 429 with exponential back-off:
/// [baseDelay], then twice that (1 s, 2 s). For 429 "Too Many Requests" it waits the server's
/// `Retry-After` instead, when given and at most 10 s (ADR-0019). Every other HTTP 4xx is **not**
/// retried (our request is wrong), and neither is a cancellation (the user left).
final class RetryingHttpClient implements HttpClient {
  RetryingHttpClient(
    this._inner, {
    this.maxRetries = 2,
    this.baseDelay = const Duration(seconds: 1),
    Future<void> Function(Duration)? sleep,
  }) : _sleep = sleep ?? Future<void>.delayed;

  final HttpClient _inner;
  final int maxRetries;
  final Duration baseDelay;
  final Future<void> Function(Duration) _sleep;

  @override
  Future<HttpResponse> get(Uri url, {Future<void>? cancel}) async {
    for (var attempt = 0; ; attempt++) {
      final lastAttempt = attempt >= maxRetries;
      final backOff = baseDelay * (1 << attempt);
      var wait = backOff;
      try {
        final response = await _inner.get(url, cancel: cancel);
        final delay = retryDelay(response, backOff);
        if (delay == null || lastAttempt) return response;
        wait = delay;
      } on RequestCancelledException {
        rethrow;
      } on RequestTimeoutException {
        if (lastAttempt) rethrow;
      } on http.ClientException {
        if (lastAttempt) rethrow;
      }
      await _sleep(wait);
    }
  }

  /// The longest `Retry-After` the app waits for: longer, and the user hears "try later" now.
  static const maxRetryAfter = Duration(seconds: 10);

  /// How long to wait before retrying [response], or null when it must not be retried:
  /// HTTP 5xx → [backOff]; HTTP 429 → `Retry-After` seconds if given and at most 10 s (longer:
  /// null), or [backOff] without the header or with a date; anything else → null.
  static Duration? retryDelay(HttpResponse response, Duration backOff) {
    if (response.statusCode >= 500) return backOff;
    if (response.statusCode != 429) return null;
    final header = response.retryAfter?.trim() ?? '';
    if (!RegExp(r'^[0-9]+$').hasMatch(header)) return backOff;
    final seconds = int.tryParse(header);
    if (seconds == null) return null; // too large to be a short wait
    final wait = Duration(seconds: seconds);
    return wait <= maxRetryAfter ? wait : null;
  }
}
