abstract class Failure implements Exception {
  final String message;

  const Failure(this.message);
}

/// The camera or photo library could not be opened.
class ImagePickingFailure extends Failure {
  const ImagePickingFailure([
    super.message = 'Could not open the camera or photo library. Check the app permissions and try again.',
  ]);
}

/// Text could not be read from an image.
class OcrProcessingFailure extends Failure {
  const OcrProcessingFailure([
    super.message = 'Could not read the text from this image. Make sure the photo is clear and well lit, then try again.',
  ]);
}

/// The local document store could not be read or persisted safely.
class DocumentStorageFailure extends Failure {
  const DocumentStorageFailure([
    super.message =
        'Saved documents could not be read or written. Please try again.',
  ]);
}

/// The OCR service is missing required configuration on the server or client.
class OcrConfigurationFailure extends Failure {
  const OcrConfigurationFailure([
    super.message = 'OCR is not configured. Set GEMINI_PROXY_URL (recommended) or GEMINI_API_KEY.',
  ]);
}

/// The OCR service rejected a request because of quota or rate limits.
class OcrRateLimitFailure extends Failure {
  const OcrRateLimitFailure([
    super.message =
        'The text recognition service is busy. Please try again later.',
  ]);
}

/// A transport problem prevented an OCR request from completing.
class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message =
        'No internet connection. Please check your connection and try again.',
  ]);
}
