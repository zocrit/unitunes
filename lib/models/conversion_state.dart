import 'history_entry.dart';

sealed class ConversionState {
  const ConversionState();
}

class Idle extends ConversionState {
  const Idle();
}

class Converting extends ConversionState {
  final String? imageUrl;
  final String? sourceId;
  const Converting({this.imageUrl, this.sourceId});
}

class Converted extends ConversionState {
  final HistoryEntry entry;
  const Converted({required this.entry});
}

class ConversionError extends ConversionState {
  final String message;
  final String? imageUrl;
  const ConversionError({required this.message, this.imageUrl});
}
