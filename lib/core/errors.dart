sealed class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

class RequestTimeout extends AppException {
  const RequestTimeout(super.message);
}

class AuthRequired extends AppException {
  const AuthRequired(super.message);
}

class HttpFailure extends AppException {
  const HttpFailure(super.message, this.status);
  final int status;
}

class ParseFailure extends AppException {
  const ParseFailure(super.message);
}

class UnsupportedSource extends AppException {
  const UnsupportedSource(super.message);
}
