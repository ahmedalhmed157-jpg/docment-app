import '../../../core/localization/app_strings.dart';
import '../document_scan_image_processor.dart';

extension DocumentFilterLabel on DocumentImageFilter {
  String label(AppStrings strings) => switch (this) {
    DocumentImageFilter.original => strings.filterOriginal,
    DocumentImageFilter.grayscale => strings.filterGrayscale,
    DocumentImageFilter.blackWhite => strings.filterBlackWhite,
    DocumentImageFilter.highContrast => strings.filterHighContrast,
    DocumentImageFilter.sharpen => strings.filterSharpen,
  };

  String description(AppStrings strings) => switch (this) {
    DocumentImageFilter.original => strings.filterOriginalHint,
    DocumentImageFilter.grayscale => strings.filterGrayscaleHint,
    DocumentImageFilter.blackWhite => strings.filterBlackWhiteHint,
    DocumentImageFilter.highContrast => strings.filterHighContrastHint,
    DocumentImageFilter.sharpen => strings.filterSharpenHint,
  };
}
