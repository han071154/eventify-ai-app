import '../config/api_config.dart';
import '../models/event_package_model.dart';
import '../models/service_item_model.dart';
import 'api_client.dart';

class AiExtraItemSuggestion {
  final ServiceItemModel item;
  final int quantity;
  final String reason;

  AiExtraItemSuggestion({
    required this.item,
    required this.quantity,
    required this.reason,
  });

  factory AiExtraItemSuggestion.fromJson(Map<String, dynamic> json) {
    return AiExtraItemSuggestion(
      item: ServiceItemModel.fromJson(json['item'] as Map<String, dynamic>),
      quantity: int.tryParse((json['quantity'] ?? 1).toString()) ?? 1,
      reason: (json['reason'] ?? '').toString(),
    );
  }
}

class AiRecommendation {
  final EventPackageModel? package;
  final String reason;
  final List<AiExtraItemSuggestion> extraItems;
  final double estimatedTotal;

  AiRecommendation({
    this.package,
    required this.reason,
    required this.extraItems,
    required this.estimatedTotal,
  });

  factory AiRecommendation.fromJson(Map<String, dynamic> json) {
    final rawPkg = json['package'] as Map<String, dynamic>?;
    final rawExtras = json['extra_items'] as List<dynamic>? ?? [];
    return AiRecommendation(
      package: rawPkg != null ? EventPackageModel.fromJson(rawPkg) : null,
      reason: (json['reason'] ?? '').toString(),
      extraItems: rawExtras
          .map((e) => AiExtraItemSuggestion.fromJson(e as Map<String, dynamic>))
          .toList(),
      estimatedTotal: double.tryParse((json['estimated_total'] ?? 0).toString()) ?? 0,
    );
  }
}

class AiSuggestionResponse {
  final List<AiRecommendation> recommendations;
  final List<String> tips;

  AiSuggestionResponse({
    required this.recommendations,
    required this.tips,
  });

  factory AiSuggestionResponse.fromJson(Map<String, dynamic> json) {
    final rawRecs = json['recommendations'] as List<dynamic>? ?? [];
    final rawTips = json['tips'] as List<dynamic>? ?? [];
    return AiSuggestionResponse(
      recommendations: rawRecs
          .map((e) => AiRecommendation.fromJson(e as Map<String, dynamic>))
          .toList(),
      tips: rawTips.map((e) => e.toString()).toList(),
    );
  }
}

class AiTimelineSlot {
  final String time;
  final String title;
  final String description;

  AiTimelineSlot({
    required this.time,
    required this.title,
    required this.description,
  });

  factory AiTimelineSlot.fromJson(Map<String, dynamic> json) {
    return AiTimelineSlot(
      time: (json['time'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class AiService {
  final _dio = ApiClient.instance.dio;

  Future<AiSuggestionResponse> suggestPackage({
    required String eventType,
    required double budget,
    required int guestCount,
    String? style,
    String? notes,
  }) async {
    final res = await _dio.post(ApiConfig.aiSuggest, data: {
      'eventType': eventType,
      'budget': budget,
      'guestCount': guestCount,
      if (style != null && style.isNotEmpty) 'style': style,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
    return AiSuggestionResponse.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<AiTimelineSlot>> generateTimeline({
    required String eventType,
    required String packageName,
    int guestCount = 50,
    String style = 'Hiện đại',
  }) async {
    final res = await _dio.post(ApiConfig.aiTimeline, data: {
      'eventType': eventType,
      'packageName': packageName,
      'guestCount': guestCount,
      'style': style,
    });
    final raw = res.data['timeline'] as List<dynamic>? ?? [];
    return raw
        .map((e) => AiTimelineSlot.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
